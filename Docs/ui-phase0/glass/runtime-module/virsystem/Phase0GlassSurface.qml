import QtQuick
import QtQuick.Effects

// 阶段 0 玻璃原型：真实 ShaderEffectSource + MultiEffect 模糊。
// 仅用于标题栏/Dialog；数据区不得使用。
Item {
    id: root

    property Item sourceItem: null
    property bool blurEnabled: true
    property bool live: false
    property real blurMax: 32
    property real tintOpacity: 0.30
    property color tintColor: Theme.darkMode ? "#101820" : "#ffffff"
    property real cornerRadius: Theme.radius
    property int refreshCount: 0
    readonly property bool effectActive: effectLoader.active
    signal refreshRequested()

    // 目标区域在 sourceItem 局部坐标中的矩形。
    readonly property rect targetRect: {
        if (!sourceItem)
            return Qt.rect(0, 0, 0, 0)
        var p1 = mapToItem(sourceItem, 0, 0)
        var p2 = mapToItem(sourceItem, width, height)
        return Qt.rect(Math.min(p1.x, p2.x), Math.min(p1.y, p2.y),
                       Math.abs(p2.x - p1.x), Math.abs(p2.y - p1.y))
    }

    // 映射到 sourceItem 的局部坐标，并留出模糊边缘 overscan。
    // 顶部/侧边遇到窗口边界时钳制到 sourceItem 内，避免采样透明区域。
    readonly property rect blurSourceRect: {
        if (!sourceItem || !targetRect.width || !targetRect.height)
            return Qt.rect(0, 0, 0, 0)

        // 目标必须与背板有有效交集，否则不创建捕获。
        var tx1 = Math.max(0, targetRect.x)
        var ty1 = Math.max(0, targetRect.y)
        var tx2 = Math.min(sourceItem.width, targetRect.x + targetRect.width)
        var ty2 = Math.min(sourceItem.height, targetRect.y + targetRect.height)
        if (tx2 <= tx1 || ty2 <= ty1)
            return Qt.rect(0, 0, 0, 0)

        var margin = Math.max(16, Math.min(48, blurMax))
        var left = Math.max(0, tx1 - margin)
        var top = Math.max(0, ty1 - margin)
        var right = Math.min(sourceItem.width, tx2 + margin)
        var bottom = Math.min(sourceItem.height, ty2 + margin)
        if (right <= left || bottom <= top)
            return Qt.rect(0, 0, 0, 0)
        return Qt.rect(left, top, right - left, bottom - top)
    }

    readonly property bool captureValid: blurSourceRect.width > 0 && blurSourceRect.height > 0
    readonly property real sourceOffsetX: captureValid ? targetRect.x - blurSourceRect.x : 0
    readonly property real sourceOffsetY: captureValid ? targetRect.y - blurSourceRect.y : 0

    clip: true

    // 纯色回退始终存在；Loader 关闭时不创建任何效果对象。
    Rectangle {
        anchors.fill: parent
        radius: root.cornerRadius
        color: root.tintColor
        opacity: effectLoader.active ? root.tintOpacity : 0.92
        border.color: Theme.line
        border.width: 1
    }

    Loader {
        id: effectLoader
        anchors.fill: parent
        active: Theme.glassEnabled && root.blurEnabled && root.sourceItem !== null && root.captureValid
        sourceComponent: glassComponent
    }

    // tint 必须叠在模糊结果之上，否则 MultiEffect 会覆盖掉纯色层。
    Rectangle {
        anchors.fill: parent
        radius: root.cornerRadius
        color: root.tintColor
        opacity: root.tintOpacity
        visible: effectLoader.active
    }

    // 高光/边框只覆盖目标区域，不覆盖 overscan。
    Rectangle {
        anchors.fill: parent
        radius: root.cornerRadius
        visible: effectLoader.active
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#55ffffff" }
            GradientStop { position: 1.0; color: "#00ffffff" }
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: root.cornerRadius
        color: "transparent"
        visible: effectLoader.active
        border.color: Theme.darkMode ? "#55ffffff" : "#66ffffff"
        border.width: 1
    }

    Component {
        id: glassComponent
        Item {
            id: glassItem
            anchors.fill: parent

            property alias shader: shaderSource

            Connections {
                target: root
                function onRefreshRequested() { shaderSource.scheduleUpdate() }
            }

            Component.onCompleted: shaderSource.scheduleUpdate()

            // 按扩展采样区的真实尺寸绘制，再用 root.clip + 偏移把目标区域对齐；
            // 不能用 anchors.fill 把 88px 采样压进 56px 标题栏。
            ShaderEffectSource {
                id: shaderSource
                x: -root.sourceOffsetX
                y: -root.sourceOffsetY
                width: root.blurSourceRect.width
                height: root.blurSourceRect.height
                sourceItem: root.sourceItem
                sourceRect: root.blurSourceRect
                live: root.live
                recursive: false
                hideSource: false
                smooth: true
            }

            MultiEffect {
                x: -root.sourceOffsetX
                y: -root.sourceOffsetY
                width: root.blurSourceRect.width
                height: root.blurSourceRect.height
                source: shaderSource
                blurEnabled: true
                blurMax: root.blurMax
                blur: 1.0
                autoPaddingEnabled: false
                saturation: 0.0
                brightness: 0.0
            }
        }
    }

    // 静态背板：首次显示、尺寸、主题/背板变化时刷新。
    function refresh() {
        ++refreshCount
        refreshRequested()
    }

    onWidthChanged: refresh()
    onHeightChanged: refresh()
    onSourceItemChanged: refresh()
    onBlurSourceRectChanged: refresh()
    Connections {
        target: Theme
        function onDarkModeChanged() { root.refresh() }
    }

    Connections {
        target: root.sourceItem
        function onWidthChanged() { root.refresh() }
        function onHeightChanged() { root.refresh() }
    }

    Component.onCompleted: refresh()
}
