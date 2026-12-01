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

    // 映射到 sourceItem 的局部坐标，并留出模糊边缘 overscan。
    // 顶部/侧边遇到窗口边界时钳制到 sourceItem 内，避免采样透明区域。
    readonly property rect blurSourceRect: {
        if (!sourceItem)
            return Qt.rect(0, 0, width, height)
        // QML Item 没有 mapRectToItem；用 mapToItem 映射两个角点后构造矩形。
        var p1 = mapToItem(sourceItem, 0, 0)
        var p2 = mapToItem(sourceItem, width, height)
        var bx = Math.min(p1.x, p2.x)
        var by = Math.min(p1.y, p2.y)
        var bw = Math.abs(p2.x - p1.x)
        var bh = Math.abs(p2.y - p1.y)
        var margin = Math.max(16, Math.min(48, blurMax))
        var left = Math.max(0, bx - margin)
        var top = Math.max(0, by - margin)
        var right = Math.min(sourceItem.width, bx + bw + margin)
        var bottom = Math.min(sourceItem.height, by + bh + margin)
        return Qt.rect(left, top, Math.max(1, right - left), Math.max(1, bottom - top))
    }

    clip: true

    // 纯色回退始终存在；Loader 关闭时不创建任何效果对象。
    Rectangle {
        anchors.fill: parent
        radius: root.cornerRadius
        color: root.tintColor
        opacity: root.tintOpacity
        border.color: Theme.line
        border.width: 1
    }

    Loader {
        id: effectLoader
        anchors.fill: parent
        active: Theme.glassEnabled && root.blurEnabled && root.sourceItem !== null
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

            ShaderEffectSource {
                id: shaderSource
                anchors.fill: parent
                sourceItem: root.sourceItem
                sourceRect: root.blurSourceRect
                live: root.live
                recursive: false
                hideSource: false
                smooth: true
            }

            MultiEffect {
                anchors.fill: parent
                source: shaderSource
                blurEnabled: true
                blurMax: root.blurMax
                blur: 1.0
                autoPaddingEnabled: false
                saturation: 0.0
                brightness: 0.0
            }

            // 顶部高光，增强玻璃层次；纯视觉，不接收鼠标。
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                height: parent.height * 0.45
                radius: root.cornerRadius
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#55ffffff" }
                    GradientStop { position: 1.0; color: "#00ffffff" }
                }
            }

            Rectangle {
                anchors.fill: parent
                radius: root.cornerRadius
                color: "transparent"
                border.color: Theme.darkMode ? "#55ffffff" : "#66ffffff"
                border.width: 1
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

    Component.onCompleted: refresh()
}
