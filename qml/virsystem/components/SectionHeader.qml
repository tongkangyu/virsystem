import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.FluentWinUI3

// 共享分组标题：标题、说明和右侧尾部文字。
Item {
    id: root

    property string title: ""
    property string detail: ""
    property string trailing: ""
    property color trailingColor: Theme.accent
    property int titlePixelSize: Theme.fontHeading

    implicitHeight: 28
    implicitWidth: row.implicitWidth

    RowLayout {
        id: row
        anchors.fill: parent
        spacing: Theme.spacing8

        Label {
            text: root.title
            color: Theme.ink
            font.family: Theme.fontFamily
            font.pixelSize: root.titlePixelSize
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        Label {
            text: root.detail
            visible: text.length > 0
            color: Theme.muted
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontCaption
            elide: Text.ElideRight
        }
        Item { Layout.fillWidth: true }
        Label {
            text: root.trailing
            visible: text.length > 0
            color: root.trailingColor
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontCaption
            font.weight: Font.DemiBold
        }
    }

    Accessible.role: Accessible.Heading
    Accessible.name: title
}
