import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.FluentWinUI3
import virsystem

// U0.3 刷新验证：首显、主题变化、窗口尺寸变化、Dialog 打开后的 sourceRect。
ApplicationWindow {
    id: win
    width: 800
    height: 520
    visible: true
    title: "Phase0 Glass Refresh Probe"
    background: Phase0Backdrop { id: backdrop; anchors.fill: parent }

    header: ToolBar {
        height: 56
        background: Phase0GlassSurface {
            id: headerGlass
            anchors.fill: parent
            sourceItem: backdrop
            tintColor: "#0d1720"
            tintOpacity: 0.0
            cornerRadius: 0
        }
        Label {
            anchors.centerIn: parent
            text: "Refresh Probe"
            color: "white"
            font.bold: true
            z: 2
        }
    }

    Item {
        anchors.fill: parent
        ColumnLayout {
            anchors.centerIn: parent
            Label { text: "Theme / resize / dialog refresh"; color: Theme.ink; font.pixelSize: 20; font.bold: true }
        }

        // 非零目标完全移出背板：用于验证空交集返回 0×0、Loader 停用。
        Phase0GlassSurface {
            id: outsideGlass
            x: -1200
            y: 0
            width: 200
            height: 56
            sourceItem: backdrop
        }
    }

    Dialog {
        id: dlg
        title: "Refresh Dialog"
        modal: true
        width: 420
        height: 260
        standardButtons: Dialog.Close
        onOpened: Qt.callLater(dialogGlass.refresh)
        background: Rectangle { color: Theme.panel; radius: 8; border.color: Theme.line }
        contentItem: Item {
            Phase0GlassSurface {
                id: dialogGlass
                anchors.fill: parent
                sourceItem: backdrop
                blurEnabled: true
                live: false
                cornerRadius: 8
            }
            Label {
                anchors.centerIn: parent
                text: "Dialog glass"
                color: Theme.ink
                font.bold: true
            }
        }
    }

    function save(item, name) {
        item.grabToImage(function(result) {
            var ok = result.saveToFile("C:/Users/19370/Desktop/cache/virsystem/Docs/ui-phase0/glass/" + name)
            console.log("REFRESH_GRAB " + name + " ok=" + ok)
        })
    }

    Timer {
        interval: 700
        running: true
        onTriggered: {
            console.log("REFRESH_OUTSIDE_SOURCE=" + outsideGlass.blurSourceRect)
            console.log("REFRESH_OUTSIDE_VALID=" + outsideGlass.captureValid)
            console.log("REFRESH_OUTSIDE_ACTIVE=" + outsideGlass.effectActive)
        }
    }

    Timer {
        interval: 500
        running: true
        onTriggered: {
            console.log("REFRESH_HEADER_TARGET=" + headerGlass.targetRect)
            console.log("REFRESH_HEADER_SOURCE=" + headerGlass.blurSourceRect)
            console.log("REFRESH_HEADER_VALID=" + headerGlass.captureValid)
            save(headerGlass, "refresh-before.png")
        }
    }

    Timer {
        interval: 800
        running: true
        onTriggered: {
            Theme.darkMode = true
            console.log("REFRESH_THEME_DARK")
        }
    }

    Timer {
        interval: 1200
        running: true
        onTriggered: {
            console.log("REFRESH_HEADER_COUNT_THEME=" + headerGlass.refreshCount)
            save(headerGlass, "refresh-after-theme.png")
        }
    }

    Timer {
        interval: 1400
        running: true
        onTriggered: {
            win.height = 620
            console.log("REFRESH_HEIGHT_ONLY")
        }
    }

    Timer {
        interval: 1800
        running: true
        onTriggered: {
            console.log("REFRESH_HEADER_COUNT_HEIGHT=" + headerGlass.refreshCount)
            save(headerGlass, "refresh-after-height.png")
        }
    }

    Timer {
        interval: 2000
        running: true
        onTriggered: {
            win.width = 900
            console.log("REFRESH_WIDTH_ONLY")
        }
    }

    Timer {
        interval: 2400
        running: true
        onTriggered: {
            console.log("REFRESH_HEADER_COUNT_WIDTH=" + headerGlass.refreshCount)
            save(headerGlass, "refresh-after-width.png")
        }
    }

    Timer {
        interval: 2800
        running: true
        onTriggered: {
            dlg.open()
            console.log("REFRESH_DIALOG_OPEN")
        }
    }

    Timer {
        interval: 3100
        running: true
        onTriggered: {
            console.log("REFRESH_DIALOG_TARGET=" + dialogGlass.targetRect)
            console.log("REFRESH_DIALOG_SOURCE=" + dialogGlass.blurSourceRect)
            console.log("REFRESH_DIALOG_VALID=" + dialogGlass.captureValid)
            console.log("REFRESH_DIALOG_COUNT_1=" + dialogGlass.refreshCount)
            save(dialogGlass, "refresh-dialog.png")
        }
    }

    Timer {
        interval: 3400
        running: true
        onTriggered: {
            dlg.close()
            Theme.darkMode = false
            console.log("REFRESH_DIALOG_CLOSED")
        }
    }

    Timer {
        interval: 3700
        running: true
        onTriggered: {
            dlg.open()
            console.log("REFRESH_DIALOG_REOPEN")
        }
    }

    Timer {
        interval: 4000
        running: true
        onTriggered: {
            console.log("REFRESH_DIALOG_COUNT_2=" + dialogGlass.refreshCount)
            save(dialogGlass, "refresh-dialog-reopen.png")
        }
    }

    Timer {
        interval: 4300
        running: true
        onTriggered: {
            dlg.close()
            Qt.quit()
        }
    }

    Component.onCompleted: console.log("REFRESH_PROBE_LOADED")
}
