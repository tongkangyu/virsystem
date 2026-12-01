pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.FluentWinUI3
import QtQuick.Window

Item {
    id: titleBar

    property Window window
    property Item backdrop
    property string title: ""
    property string glyph: ""
    property string detail: ""
    property string glassLogName: "window"
    property real cornerRadius: Theme.radius
    signal closeRequested()

    readonly property bool effectActive: titleGlass.effectActive
    readonly property bool effectLoaded: titleGlass.effectLoaded
    readonly property string fallbackReason: titleGlass.fallbackReason
    readonly property int refreshCount: titleGlass.refreshCount
    readonly property rect sourceRect: titleGlass.sourceRect
    readonly property rect targetRect: titleGlass.targetRect

    implicitHeight: 52

    GlassSurface {
        id: titleGlass
        anchors.fill: parent
        sourceItem: titleBar.backdrop
        glassEnabled: Theme.glassEnabled && titleBar.window && titleBar.window.visible
        solidColor: Theme.headerSurface
        tintColor: Theme.darkMode ? Theme.headerSurface : "#ffffff"
        tintOpacity: Theme.darkMode ? 0.06 : 0.10
        saturation: Theme.darkMode ? -0.25 : -0.10
        cornerRadius: titleBar.cornerRadius
        roundTopOnly: true
        borderWidth: 0
        onEffectActiveChanged: Qt.callLater(function() {
            console.log("WINDOW_GLASS " + titleBar.glassLogName
                        + " active=" + titleGlass.effectActive
                        + " loaded=" + titleGlass.effectLoaded
                        + " reason=" + titleGlass.fallbackReason
                        + " refresh=" + titleGlass.refreshCount)
        })
    }

    MouseArea {
        anchors.fill: parent
        anchors.rightMargin: 132
        z: 1
        onPressed: if (titleBar.window) titleBar.window.startSystemMove()
        onDoubleClicked: if (titleBar.window) {
            if (titleBar.window.visibility === Window.Maximized)
                titleBar.window.showNormal()
            else
                titleBar.window.showMaximized()
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 16
        anchors.rightMargin: 8
        spacing: 9
        z: 2

        Text {
            visible: titleBar.glyph.length > 0
            text: titleBar.glyph
            font.family: "Segoe Fluent Icons"
            font.pixelSize: 16
            color: Theme.accent
        }
        Label {
            text: titleBar.title
            color: Theme.ink
            font.family: Theme.fontFamily
            font.bold: true
            font.pixelSize: Theme.fontWindowTitle
        }
        Label {
            visible: titleBar.detail.length > 0
            text: titleBar.detail
            color: Theme.muted
            font.pixelSize: Theme.fontCaption
        }
        Item { Layout.fillWidth: true }
        ToolButton {
            id: minimizeButton
            text: "\uE921"
            font.family: "Segoe Fluent Icons"
            font.pixelSize: 10
            Accessible.name: qsTr("最小化")
            Layout.preferredWidth: 40
            Layout.preferredHeight: 40
            onClicked: if (titleBar.window) titleBar.window.showMinimized()
            scale: minimizeButton.down ? 0.97 : minimizeButton.hovered ? 1.02 : 1
            Behavior on scale {
                NumberAnimation { duration: Theme.reduceMotion ? 0 : Theme.durationFast; easing.type: Theme.easeStandard }
            }
            background: Rectangle {
                radius: Theme.radiusSmall
                color: minimizeButton.hovered ? (Theme.darkMode ? "#1affffff" : "#0b000000") : "transparent"
                border.width: minimizeButton.visualFocus ? 2 : 0
                border.color: Theme.focusRing
                Behavior on color {
                    ColorAnimation { duration: Theme.reduceMotion ? 0 : Theme.durationFast }
                }
            }
            contentItem: Text {
                text: minimizeButton.text
                color: Theme.ink
                font: minimizeButton.font
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }
        ToolButton {
            id: maximizeButton
            text: titleBar.window && titleBar.window.visibility === Window.Maximized ? "\uE923" : "\uE922"
            font.family: "Segoe Fluent Icons"
            font.pixelSize: 10
            Accessible.name: titleBar.window && titleBar.window.visibility === Window.Maximized
                             ? qsTr("还原") : qsTr("最大化")
            Layout.preferredWidth: 40
            Layout.preferredHeight: 40
            onClicked: if (titleBar.window) {
                if (titleBar.window.visibility === Window.Maximized)
                    titleBar.window.showNormal()
                else
                    titleBar.window.showMaximized()
            }
            scale: maximizeButton.down ? 0.97 : maximizeButton.hovered ? 1.02 : 1
            Behavior on scale {
                NumberAnimation { duration: Theme.reduceMotion ? 0 : Theme.durationFast; easing.type: Theme.easeStandard }
            }
            background: Rectangle {
                radius: Theme.radiusSmall
                color: maximizeButton.hovered ? (Theme.darkMode ? "#1affffff" : "#0b000000") : "transparent"
                border.width: maximizeButton.visualFocus ? 2 : 0
                border.color: Theme.focusRing
                Behavior on color {
                    ColorAnimation { duration: Theme.reduceMotion ? 0 : Theme.durationFast }
                }
            }
            contentItem: Text {
                text: maximizeButton.text
                color: Theme.ink
                font: maximizeButton.font
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }
        ToolButton {
            id: closeButton
            objectName: "closeWindow"
            text: "\uE8BB"
            font.family: "Segoe Fluent Icons"
            font.pixelSize: 10
            Accessible.name: qsTr("关闭")
            Layout.preferredWidth: 40
            Layout.preferredHeight: 40
            onClicked: titleBar.closeRequested()
            scale: closeButton.down ? 0.97 : closeButton.hovered ? 1.02 : 1
            Behavior on scale {
                NumberAnimation { duration: Theme.reduceMotion ? 0 : Theme.durationFast; easing.type: Theme.easeStandard }
            }
            background: Rectangle {
                radius: Theme.radiusSmall
                color: closeButton.hovered ? "#c42b1c" : "transparent"
                border.width: closeButton.visualFocus ? 2 : 0
                border.color: closeButton.hovered ? Theme.focusRingOnDanger : Theme.focusRing
                Behavior on color {
                    ColorAnimation { duration: Theme.reduceMotion ? 0 : Theme.durationFast }
                }
            }
            contentItem: Text {
                text: closeButton.text
                color: closeButton.hovered ? "white" : Theme.ink
                font: closeButton.font
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }
    }

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 1
        color: Theme.darkMode ? "#28ffffff" : "#b8ffffff"
    }

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 1
        color: Theme.line
    }

    function refresh() { titleGlass.refresh() }
}
