pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.FluentWinUI3

// 语义状态徽标。正文始终使用 Theme.ink，状态色只用于圆点和边框，避免低对比。
Rectangle {
    id: badge

    property string text: ""
    property string tone: "neutral"

    readonly property color toneColor: {
        switch (tone) {
        case "success": return Theme.success
        case "warning": return Theme.warning
        case "danger": return Theme.danger
        case "info": return Theme.info
        default: return Theme.muted
        }
    }

    implicitHeight: 24
    implicitWidth: row.implicitWidth + Theme.spacing16
    radius: height / 2
    color: Qt.rgba(toneColor.r, toneColor.g, toneColor.b, 0.12)
    border.color: Qt.rgba(toneColor.r, toneColor.g, toneColor.b, 0.42)
    border.width: 1

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: Theme.spacing8

        Rectangle {
            width: 6
            height: 6
            radius: 3
            color: badge.toneColor
        }
        Label {
            text: badge.text
            color: Theme.ink
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontCaption
            elide: Text.ElideRight
        }
    }

    Accessible.role: Accessible.StaticText
    Accessible.name: text
}
