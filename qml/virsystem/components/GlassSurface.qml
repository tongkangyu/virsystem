pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Window
import QtQuick.Effects

// 阶段 1 正式玻璃层：只采样应用内静态背板，不捕获窗口内容或桌面。
// sourceItem 必填；targetRect 是玻璃目标，sourceRect 是留边并钳制后的实际采样矩形。
Item {
    id: glass

    property Item sourceItem: null
    property bool glassEnabled: true
    property bool blurEnabled: true
    property real blurRadius: Theme.blurMargin
    property real saturation: Theme.darkMode ? -0.35 : -0.15
    property color solidColor: Theme.canvas
    property color tintColor: Theme.darkMode ? Theme.canvas : "#ffffff"
    property real tintOpacity: 0.45
    property real cornerRadius: Theme.radius
    property bool roundTopOnly: false
    property color borderColor: Theme.line
    property real borderWidth: 1
    property bool highlightEnabled: true

    // 静态背板采样：不随帧刷新，不递归捕获。
    readonly property bool live: false
    readonly property bool recursive: false

    property int geometryEpoch: 0
    property int refreshCounter: 0
    readonly property int refreshCount: refreshCounter
    readonly property bool effectActive: effectLoader.active
    readonly property bool effectLoaded: effectLoader.item !== null

    property bool geometryLocked: false
    property rect lockedTarget: Qt.rect(0, 0, 0, 0)
    property rect lockedSource: Qt.rect(0, 0, 0, 0)

    readonly property bool sameWindow: sourceItem !== null
                                           && Window.window !== null
                                           && sourceItem.Window.window === Window.window

    // 带符号四点校验：只接受同窗、无旋转、无镜像、无缩放的平移映射。
    function computeTargetRect() {
        if (!sourceItem || !sameWindow || width <= 0 || height <= 0)
            return Qt.rect(0, 0, 0, 0)

        var p1 = mapToItem(sourceItem, 0, 0)
        var p2 = mapToItem(sourceItem, width, 0)
        var p3 = mapToItem(sourceItem, 0, height)
        var p4 = mapToItem(sourceItem, width, height)
        var tol = 0.01
        if (Math.abs((p2.x - p1.x) - width) > tol || Math.abs(p2.y - p1.y) > tol
                || Math.abs(p3.x - p1.x) > tol || Math.abs((p3.y - p1.y) - height) > tol
                || Math.abs((p4.x - p1.x) - width) > tol
                || Math.abs((p4.y - p1.y) - height) > tol)
            return Qt.rect(0, 0, 0, 0)

        return Qt.rect(p1.x, p1.y, width, height)
    }

    readonly property rect targetRect: {
        var _ = geometryEpoch + x + y + width + height
                             + (parent ? parent.x + parent.y : 0)
        return geometryLocked ? lockedTarget : computeTargetRect()
    }

    // 先检查未扩边目标与背板的正面积交集，再扩展模糊留边并裁剪。
    function computeSourceRect() {
        if (!sourceItem || targetRect.width <= 0 || targetRect.height <= 0)
            return Qt.rect(0, 0, 0, 0)

        var tx1 = Math.max(0, targetRect.x)
        var ty1 = Math.max(0, targetRect.y)
        var tx2 = Math.min(sourceItem.width, targetRect.x + targetRect.width)
        var ty2 = Math.min(sourceItem.height, targetRect.y + targetRect.height)
        if (tx2 <= tx1 || ty2 <= ty1)
            return Qt.rect(0, 0, 0, 0)

        var margin = Math.max(0, blurRadius)
        var left = Math.max(0, tx1 - margin)
        var top = Math.max(0, ty1 - margin)
        var right = Math.min(sourceItem.width, tx2 + margin)
        var bottom = Math.min(sourceItem.height, ty2 + margin)
        if (right <= left || bottom <= top)
            return Qt.rect(0, 0, 0, 0)
        return Qt.rect(left, top, right - left, bottom - top)
    }

    readonly property rect sourceRect: {
        var _ = geometryEpoch + targetRect.width + targetRect.height
        return geometryLocked ? lockedSource : computeSourceRect()
    }
    readonly property rect captureRect: sourceRect
    readonly property bool captureValid: sourceRect.width > 0 && sourceRect.height > 0

    // sourceOffset 用于日志；draw 用于把扩展采样区按真实尺寸绘回目标。
    readonly property real sourceOffsetX: captureValid ? targetRect.x - sourceRect.x : 0
    readonly property real sourceOffsetY: captureValid ? targetRect.y - sourceRect.y : 0
    readonly property real drawX: captureValid ? sourceRect.x - targetRect.x : 0
    readonly property real drawY: captureValid ? sourceRect.y - targetRect.y : 0

    readonly property string fallbackReason: {
        if (!glassEnabled)
            return "disabled"
        if (!sourceItem)
            return "no-source"
        if (!sameWindow)
            return "different-window"
        if (width <= 0 || height <= 0)
            return "zero-size"
        if (targetRect.width <= 0 || targetRect.height <= 0)
            return "transform"
        if (!captureValid)
            return "no-intersection"
        return ""
    }

    signal refreshRequested()

    clip: true

    function refresh() {
        ++refreshCounter
        refreshRequested()
    }

    function invalidateGeometry() {
        ++geometryEpoch
        refresh()
    }

    function lockGeometry() {
        if (!captureValid)
            return false
        lockedTarget = targetRect
        lockedSource = sourceRect
        geometryLocked = true
        return true
    }

    function clearGeometryLock() {
        geometryLocked = false
        lockedTarget = Qt.rect(0, 0, 0, 0)
        lockedSource = Qt.rect(0, 0, 0, 0)
    }

    // 纯色回退始终存在；目标形状由 per-corner 圆角决定。
    Rectangle {
        anchors.fill: parent
        topLeftRadius: glass.cornerRadius
        topRightRadius: glass.cornerRadius
        bottomLeftRadius: glass.roundTopOnly ? 0 : glass.cornerRadius
        bottomRightRadius: glass.roundTopOnly ? 0 : glass.cornerRadius
        color: glass.solidColor
        border.color: glass.borderColor
        border.width: glass.borderWidth
    }

    // 目标形状遮罩：矩形 clip 只负责目标边界，圆角由 mask 负责。
    Rectangle {
        id: mask
        anchors.fill: parent
        visible: false
        layer.enabled: true
        topLeftRadius: glass.cornerRadius
        topRightRadius: glass.cornerRadius
        bottomLeftRadius: glass.roundTopOnly ? 0 : glass.cornerRadius
        bottomRightRadius: glass.roundTopOnly ? 0 : glass.cornerRadius
        color: "#ffffff"
    }

    Loader {
        id: effectLoader
        anchors.fill: parent
        active: glass.glassEnabled && glass.captureValid
                && glass.width > 0 && glass.height > 0
        sourceComponent: Item {
            Item {
                id: effectClip
                anchors.fill: parent
                layer.enabled: true
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: mask
                }

                // 偏移与 overscan 只在遮罩内层处理；部分越界时未命中区露出回退色。
                Item {
                    x: glass.drawX
                    y: glass.drawY
                    width: glass.sourceRect.width
                    height: glass.sourceRect.height

                    Connections {
                        target: glass
                        function onRefreshRequested() { capture.scheduleUpdate() }
                    }

                    ShaderEffectSource {
                        id: capture
                        width: glass.sourceRect.width
                        height: glass.sourceRect.height
                        sourceItem: glass.sourceItem
                        sourceRect: glass.sourceRect
                        visible: false
                        live: glass.live
                        recursive: glass.recursive
                        smooth: true
                        Component.onCompleted: scheduleUpdate()
                    }

                    MultiEffect {
                        width: capture.width
                        height: capture.height
                        source: capture
                        blurEnabled: glass.blurEnabled
                        blurMax: glass.blurRadius
                        blur: 1.0
                        autoPaddingEnabled: false
                        saturation: glass.saturation
                    }

                    Rectangle {
                        anchors.fill: parent
                        color: glass.tintColor
                        opacity: glass.tintOpacity
                    }
                }
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        visible: glass.highlightEnabled && effectLoader.active
        topLeftRadius: glass.cornerRadius
        topRightRadius: glass.cornerRadius
        bottomLeftRadius: glass.roundTopOnly ? 0 : glass.cornerRadius
        bottomRightRadius: glass.roundTopOnly ? 0 : glass.cornerRadius
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#22ffffff" }
            GradientStop { position: 1.0; color: "#00ffffff" }
        }
    }

    onWidthChanged: invalidateGeometry()
    onHeightChanged: invalidateGeometry()
    onXChanged: invalidateGeometry()
    onYChanged: invalidateGeometry()
    onParentChanged: invalidateGeometry()
    onSourceItemChanged: invalidateGeometry()
    onSourceRectChanged: refresh()
    Component.onCompleted: {
        invalidateGeometry()
        refresh()
    }

    Connections {
        target: glass.sourceItem
        function onWidthChanged() { glass.invalidateGeometry() }
        function onHeightChanged() { glass.invalidateGeometry() }
    }

    Connections {
        target: Theme
        function onDarkModeChanged() { glass.refresh() }
    }
}
