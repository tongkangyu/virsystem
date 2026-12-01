import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.FluentWinUI3
import virsystem

// 阶段 0 动效探针：只验证 SpringAnimation 参数、Behavior.enabled 和减少动效。
// 不实现阶段 4 的完整动效系统。
ApplicationWindow {
    id: win
    width: 560
    height: 420
    visible: true
    title: "Phase0 Spring Probe"

    palette.window: Theme.canvas
    palette.windowText: Theme.ink
    palette.base: Theme.panel
    palette.text: Theme.ink
    palette.buttonText: Theme.ink

    property bool expanded: false

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 24
        spacing: 12

        Label { text: "SpringAnimation / Behavior.enabled probe"; color: Theme.ink; font.pixelSize: 18; font.bold: true }
        Label { text: "spring: 3.0, damping: 0.30, epsilon: 0.001"; color: Theme.muted }

        Rectangle {
            id: panel
            Layout.fillWidth: true
            Layout.preferredHeight: 150
            radius: 12
            color: Theme.panel
            border.color: Theme.accent
            border.width: 2
            scale: win.expanded ? 1.0 : 0.92
            opacity: win.expanded ? 1.0 : 0.45

            Behavior on scale {
                enabled: !Theme.reduceMotion
                SpringAnimation {
                    spring: 3.0
                    damping: 0.30
                    epsilon: 0.001
                }
            }

            Behavior on opacity {
                enabled: !Theme.reduceMotion
                NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
            }

            Label {
                anchors.centerIn: parent
                text: win.expanded ? "expanded" : "collapsed"
                color: Theme.ink
                font.pixelSize: 20
                font.bold: true
            }
        }

        Label { text: "reduceMotion=" + Theme.reduceMotion; color: Theme.muted }
    }

    Timer {
        interval: 500
        running: true
        onTriggered: {
            win.expanded = true
            console.log("SPRING_EXPAND_REQUESTED")
        }
    }

    Timer {
        interval: 620
        running: true
        onTriggered: console.log("SPRING_SCALE_MID=" + panel.scale.toFixed(3))
    }

    Timer {
        interval: 1400
        running: true
        onTriggered: {
            console.log("SPRING_SCALE_AFTER_EXPAND=" + panel.scale.toFixed(3))
            Theme.reduceMotion = true
            win.expanded = false
            console.log("REDUCE_MOTION_IMMEDIATE_SCALE=" + panel.scale.toFixed(3))
        }
    }

    Timer {
        interval: 1600
        running: true
        onTriggered: {
            console.log("REDUCE_MOTION_AFTER_TOGGLE_SCALE=" + panel.scale.toFixed(3))
            win.expanded = true
            console.log("REDUCE_MOTION_EXPAND_SCALE=" + panel.scale.toFixed(3))
        }
    }

    Timer {
        interval: 1800
        running: true
        onTriggered: {
            Theme.reduceMotion = false
            win.expanded = true
            console.log("MOTION_RESTORED")
        }
    }

    Timer {
        interval: 2800
        running: true
        onTriggered: {
            panel.grabToImage(function(result) {
                var ok = result.saveToFile("C:/Users/19370/Desktop/cache/virsystem/Docs/ui-phase0/spring/panel.png")
                console.log("SPRING_GRAB ok=" + ok)
            })
        }
    }

    Timer {
        interval: 3200
        running: true
        onTriggered: {
            console.log("SPRING_PROBE_DONE")
            Qt.quit()
        }
    }

    Component.onCompleted: console.log("SPRING_PROBE_LOADED")
}
