import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.FluentWinUI3
import virsystem

// 阶段 0 玻璃探针：验证 ApplicationWindow header + 无边框子窗口标题栏 + Dialog。
ApplicationWindow {
    id: win
    width: 960
    height: 620
    visible: true
    title: "Phase0 Glass Probe"
    color: "transparent"

    palette.window: Theme.canvas
    palette.windowText: Theme.ink
    palette.base: Theme.panel
    palette.text: Theme.ink
    palette.buttonText: Theme.ink
    palette.highlight: Theme.accent

    // 背板必须覆盖 ApplicationWindow 的 header，不能只覆盖 contentItem。
    background: Phase0Backdrop {
        id: backdrop
        anchors.fill: parent
    }

    header: ToolBar {
        id: headerBar
        height: 56
        palette.windowText: "white"
        palette.text: "white"
        palette.buttonText: "white"
        background: Phase0GlassSurface {
            id: headerGlass
            anchors.fill: parent
            sourceItem: backdrop
            blurEnabled: true
            live: false
            cornerRadius: 0
            tintColor: "#0d1720"
            tintOpacity: 0.72
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 18
            anchors.rightMargin: 18
            Label {
                text: "Phase 0 / Glass Probe"
                color: "white"
                font.pixelSize: 18
                font.bold: true
            }
            Item { Layout.fillWidth: true }
            Button { text: "Fluent Button"; onClicked: console.log("FLUENT_BUTTON_CLICKED") }
            Switch { checked: true; text: "Glass" }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 24
        spacing: 16

        Label {
            text: "QML WindowBackdrop + ShaderEffectSource + MultiEffect"
            color: Theme.ink
            font.pixelSize: 22
            font.bold: true
        }
        Label {
            text: "Title bar glass samples the dedicated backdrop item; sourceRect is clamped with overscan."
            color: Theme.muted
            font.pixelSize: 14
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 10
            color: Theme.panel
            border.color: Theme.line
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 20
                spacing: 10
                Label { text: "Data surface stays opaque"; color: Theme.ink; font.bold: true }
                Label { text: "Process / disk / log tables must not use glass or animation."; color: Theme.muted }
                Button { text: "Open child window"; onClicked: child.show() }
            }
        }
    }

    // 无边框子窗口：标题栏使用真实背板模糊，视觉层不拦截拖动/关闭。
    Window {
        id: child
        width: 460
        height: 260
        visible: false
        color: "transparent"
        flags: Qt.FramelessWindowHint | Qt.Window | Qt.WindowStaysOnTopHint
        title: "Phase0 Child"
        onActiveChanged: console.log("CHILD_ACTIVE=" + active)

        Item {
            anchors.fill: parent

            Phase0Backdrop {
                id: childBackdrop
                anchors.fill: parent
            }

            Rectangle {
                anchors.fill: parent
                color: "transparent"
                border.color: Theme.line
                border.width: 1
                radius: 8
            }

            Item {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                height: 48

                Phase0GlassSurface {
                    id: childGlass
                    anchors.fill: parent
                    sourceItem: childBackdrop
                    blurEnabled: true
                    live: false
                    cornerRadius: 8
                    enabled: false
                }

                MouseArea {
                    anchors.fill: parent
                    z: 50
                    acceptedButtons: Qt.LeftButton
                    hoverEnabled: true
                    onEntered: console.log("CHILD_TITLE_HOVER")
                    onPressed: function(mouse) {
                        console.log("CHILD_DRAG_PRESSED x=" + mouse.x + " y=" + mouse.y)
                        child.startSystemMove()
                    }
                }

                Label {
                    anchors.left: parent.left
                    anchors.leftMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Frameless child"
                    color: Theme.ink
                    font.bold: true
                    z: 100
                }

                ToolButton {
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    width: 36
                    height: 32
                    text: "×"
                    z: 100
                    background: Rectangle {
                        radius: 4
                        color: parent.down ? "#56616a" : "#33404a"
                    }
                    onClicked: {
                        console.log("CHILD_CLOSED")
                        child.close()
                    }
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.topMargin: 64
                anchors.margins: 20
                spacing: 8
                Label { text: "Child window title bar is glass"; color: Theme.ink; font.bold: true }
                Label { text: "Drag the title bar and close with the × button."; color: Theme.muted }
            }
        }
    }

    Dialog {
        id: glassDialog
        title: "新建文件"
        modal: true
        width: 420
        height: 380
        standardButtons: Dialog.Ok | Dialog.Cancel
        onOpened: Qt.callLater(dialogGlass.refresh)
        background: Rectangle {
            color: Theme.panel
            radius: 8
            border.color: Theme.line
            border.width: 1
        }
        contentItem: Item {
            Phase0GlassSurface {
                id: dialogGlass
                anchors.fill: parent
                sourceItem: backdrop
                blurEnabled: true
                live: false
                cornerRadius: 8
            }
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 6
                Label { text: "名称"; color: Theme.muted }
                TextField { Layout.fillWidth: true; placeholderText: "new.t" }
                Label { text: "内容"; color: Theme.muted }
                TextArea { Layout.fillWidth: true; Layout.preferredHeight: 56; placeholderText: "文件内容" }
            }
        }
        onAccepted: console.log("DIALOG_ACCEPTED")
        onRejected: console.log("DIALOG_REJECTED")
    }

    Timer {
        interval: 600
        running: true
        onTriggered: {
            child.show()
            child.requestActivate()
            child.raise()
            console.log("CHILD_OPENED")
        }
    }

    Timer {
        interval: 2500
        running: true
        onTriggered: {
            child.requestActivate()
            child.raise()
            console.log("CHILD_REACTIVATE")
        }
    }

    Timer {
        interval: 4500
        running: true
        onTriggered: glassDialog.open()
    }

    Timer {
        interval: 5600
        running: true
        onTriggered: {
            console.log("DIALOG_ACCEPT_PATH")
            glassDialog.accept()
        }
    }

    Timer {
        interval: 6000
        running: true
        onTriggered: {
            glassDialog.open()
        }
    }

    Timer {
        interval: 7000
        running: true
        onTriggered: {
            console.log("DIALOG_REJECT_PATH")
            glassDialog.reject()
        }
    }

    function saveGrab(item, path) {
        item.grabToImage(function(result) {
            var ok = result.saveToFile(path)
            console.log("GRAB " + path + " ok=" + ok)
        })
    }

    Timer {
        interval: 400
        running: true
        onTriggered: {
            console.log("HEADER_RECT=" + headerGlass.blurSourceRect)
            console.log("HEADER_TARGET=" + headerGlass.targetRect)
            console.log("HEADER_OFFSET=" + headerGlass.sourceOffsetX + "," + headerGlass.sourceOffsetY)
            console.log("HEADER_VALID=" + headerGlass.captureValid)
            console.log("CHILD_RECT=" + childGlass.blurSourceRect)
            console.log("HEADER_REFRESH_COUNT=" + headerGlass.refreshCount)
        }
    }

    Timer {
        interval: 7600
        running: true
        onTriggered: {
            console.log("GLASS_OFF_EFFECT_ACTIVE=" + headerGlass.effectActive)
        }
    }

    Timer {
        interval: 8200
        running: true
        onTriggered: {
            console.log("GLASS_ON_EFFECT_ACTIVE=" + headerGlass.effectActive)
        }
    }

    Timer {
        interval: 1000
        running: true
        onTriggered: {
            saveGrab(child.contentItem, "C:/Users/19370/Desktop/cache/virsystem/Docs/ui-phase0/glass/child-glass.png")
            console.log("CHILD_RECT_AFTER_SHOW=" + childGlass.blurSourceRect)
            console.log("CHILD_TARGET=" + childGlass.targetRect)
            console.log("CHILD_OFFSET=" + childGlass.sourceOffsetX + "," + childGlass.sourceOffsetY)
            console.log("CHILD_VALID=" + childGlass.captureValid)
            console.log("CHILD_REFRESH_COUNT=" + childGlass.refreshCount)
        }
    }

    Timer {
        interval: 4800
        running: true
        onTriggered: {
            saveGrab(glassDialog.contentItem, "C:/Users/19370/Desktop/cache/virsystem/Docs/ui-phase0/glass/dialog-glass.png")
        }
    }

    Timer {
        interval: 1400
        running: true
        onTriggered: {
            saveGrab(headerBar, "C:/Users/19370/Desktop/cache/virsystem/Docs/ui-phase0/glass/header-glass.png")
        }
    }

    Timer {
        interval: 7400
        running: true
        onTriggered: {
            Theme.glassEnabled = false
            console.log("GLASS_DISABLED")
        }
    }

    Timer {
        interval: 7700
        running: true
        onTriggered: {
            saveGrab(headerBar, "C:/Users/19370/Desktop/cache/virsystem/Docs/ui-phase0/glass/header-fallback.png")
        }
    }

    Timer {
        interval: 8000
        running: true
        onTriggered: {
            Theme.glassEnabled = true
            console.log("GLASS_ENABLED")
        }
    }

    Timer {
        interval: 8300
        running: true
        onTriggered: {
            saveGrab(headerBar, "C:/Users/19370/Desktop/cache/virsystem/Docs/ui-phase0/glass/header-glass-2.png")
        }
    }

    Timer {
        interval: 9000
        running: true
        onTriggered: {
            child.close()
            console.log("CHILD_CLOSED")
            Qt.quit()
        }
    }

    Component.onCompleted: console.log("GLASS_PROBE_LOADED")
}
