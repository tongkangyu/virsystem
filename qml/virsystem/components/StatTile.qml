import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.FluentWinUI3

// 概览统计卡：统一左侧强调条，避免每张卡使用不同装饰色。
AppCard {
    id: tile

    property string label: ""
    property string value: ""
    property color accentColor: Theme.accent
    property bool compact: false

    implicitHeight: compact ? 64 : 84
    padding: 0
    clip: true

    Rectangle {
        width: compact ? 3 : 4
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        color: tile.accentColor
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: compact ? Theme.spacing12 : Theme.spacing16
        anchors.rightMargin: Theme.spacing12
        anchors.topMargin: compact ? Theme.spacing8 : Theme.spacing12
        anchors.bottomMargin: compact ? Theme.spacing8 : Theme.spacing12
        spacing: 0

        Label {
            text: tile.label
            color: Theme.muted
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontCaption
            elide: Text.ElideRight
            Layout.fillWidth: true
        }
        Item { Layout.fillHeight: true }
        Label {
            text: tile.value
            color: Theme.ink
            font.family: Theme.fontFamily
            font.pixelSize: tile.compact ? 16 : 18
            font.weight: Font.DemiBold
            elide: Text.ElideRight
            Layout.fillWidth: true
        }
    }
}
