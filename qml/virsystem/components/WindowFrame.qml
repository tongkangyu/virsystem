pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects

// Rounded content mask for frameless application windows.
Item {
    id: frame

    default property alias contentData: content.data
    property real cornerRadius: Theme.radius
    property color surfaceColor: Theme.canvas
    property color borderColor: Theme.line
    property bool rounded: true
    property real revealProgress: 1

    opacity: revealProgress
    scale: 0.965 + revealProgress * 0.035

    function playReveal() {
        revealAnimation.stop()
        revealProgress = 0
        if (Theme.reduceMotion)
            revealProgress = 1
        else
            revealAnimation.start()
    }

    Rectangle {
        id: cornerMask
        anchors.fill: parent
        visible: false
        layer.enabled: true
        radius: frame.rounded ? frame.cornerRadius : 0
        color: "white"
    }

    Item {
        id: clippedSurface
        anchors.fill: parent
        layer.enabled: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: cornerMask
        }

        Rectangle {
            anchors.fill: parent
            color: frame.surfaceColor
        }

        Item {
            id: content
            anchors.fill: parent
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: frame.rounded ? frame.cornerRadius : 0
        color: "transparent"
        border.color: frame.borderColor
        border.width: 1
    }

    NumberAnimation {
        id: revealAnimation
        target: frame
        property: "revealProgress"
        to: 1
        duration: Theme.durationPanel
        easing.type: Theme.easeBack
    }

    Connections {
        target: Theme
        function onReduceMotionChanged() {
            if (Theme.reduceMotion) {
                revealAnimation.stop()
                frame.revealProgress = 1
            }
        }
    }
}
