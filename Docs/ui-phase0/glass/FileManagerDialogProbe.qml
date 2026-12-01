import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.FluentWinUI3
import virsystem

// U0.3：文件管理器“新建文件”Dialog 的玻璃原型。
// 不修改实际 FileManagerWindow.qml；阶段 3 再做真实接入。
ApplicationWindow {
    id: win
    width: 760
    height: 520
    visible: true
    title: "Phase0 FileManager Dialog Probe"
    background: Phase0Backdrop { id: backdrop; anchors.fill: parent }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 24
        Label { text: "FileManager-style Dialog / Glass"; color: Theme.ink; font.pixelSize: 20; font.bold: true }
        Label { text: "Same content structure as the create-file dialog; no production QML changed."; color: Theme.muted }
        Item { Layout.fillHeight: true }
    }

    Dialog {
        id: createDialog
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
                TextField {
                    id: nameField
                    Layout.fillWidth: true
                    placeholderText: "new.t"
                    onTextChanged: console.log("FM_DIALOG_TEXT=" + text)
                    onActiveFocusChanged: console.log("FM_DIALOG_NAME_FOCUS=" + activeFocus)
                }
                Label { text: "内容"; color: Theme.muted }
                TextArea {
                    id: contentField
                    Layout.fillWidth: true
                    Layout.preferredHeight: 56
                    placeholderText: "文件内容"
                    onTextChanged: console.log("FM_DIALOG_CONTENT=" + text)
                }
            }
        }
        onAccepted: console.log("FM_DIALOG_ACCEPTED")
        onRejected: console.log("FM_DIALOG_REJECTED")
    }

    Timer {
        interval: 400
        running: true
        onTriggered: createDialog.open()
    }

    Timer {
        interval: 900
        running: true
        onTriggered: {
            createDialog.contentItem.grabToImage(function(result) {
                var ok = result.saveToFile("C:/Users/19370/Desktop/cache/virsystem/Docs/ui-phase0/glass/file-manager-dialog.png")
                console.log("FM_DIALOG_GRAB ok=" + ok)
            })
        }
    }

    Timer {
        interval: 6500
        running: true
        onTriggered: Qt.quit()
    }
}
