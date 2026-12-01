pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects

// The capture stays in source coordinates, including the blur's extra pixels.
Item {
    id: glass

    required property Item backdrop
    property bool glassEnabled: true
    property color solidColor: "#f3f3f3"
    property real tintOpacity: 0.56
    property int blurRadius: 32
    property real cornerRadius: 8
    property point sourceOrigin: Qt.point(0, 0)
    signal refreshRequested()

    readonly property rect captureRect: {
        const left = Math.max(0, sourceOrigin.x - blurRadius)
        const top = Math.max(0, sourceOrigin.y - blurRadius)
        const right = Math.min(backdrop.width, sourceOrigin.x + width + blurRadius)
        const bottom = Math.min(backdrop.height, sourceOrigin.y + height + blurRadius)
        return Qt.rect(left, top, Math.max(0, right - left), Math.max(0, bottom - top))
    }

    Rectangle {
        anchors.fill: parent
        radius: glass.cornerRadius
        color: glass.solidColor
    }

    Loader {
        anchors.fill: parent
        active: glass.glassEnabled && glass.captureRect.width > 0 && glass.captureRect.height > 0
        sourceComponent: Item {
            Rectangle {
                id: mask
                anchors.fill: parent
                radius: glass.cornerRadius
                visible: false
                layer.enabled: true
            }

            Connections {
                target: glass
                function onRefreshRequested() { capture.scheduleUpdate() }
            }

            ShaderEffectSource {
                id: capture
                width: glass.captureRect.width
                height: glass.captureRect.height
                sourceItem: glass.backdrop
                sourceRect: glass.captureRect
                visible: false
                live: false
                recursive: false
                smooth: true
                Component.onCompleted: scheduleUpdate()
            }

            Item {
                anchors.fill: parent
                clip: true
                layer.enabled: true
                layer.effect: MultiEffect { maskEnabled: true; maskSource: mask }

                MultiEffect {
                    x: glass.captureRect.x - glass.sourceOrigin.x
                    y: glass.captureRect.y - glass.sourceOrigin.y
                    width: capture.width
                    height: capture.height
                    source: capture
                    blurEnabled: true
                    blurMax: glass.blurRadius
                    blur: 1
                    autoPaddingEnabled: false
                    saturation: -0.15
                }
                Rectangle {
                    anchors.fill: parent
                    color: "white"
                    opacity: glass.tintOpacity
                }
            }
        }
    }

    onCaptureRectChanged: refreshRequested()
}
