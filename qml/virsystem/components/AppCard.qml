pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.FluentWinUI3

// 共享卡片外壳：1px 低对比边框 + Theme 圆角 + 统一内边距。
Rectangle {
    id: card

    default property alias contentData: content.data
    property int padding: Theme.spacing12
    property real cornerRadius: Theme.radius

    color: Theme.panel
    border.color: Theme.line
    border.width: 1
    radius: cornerRadius

    Item {
        id: content
        anchors.fill: parent
        anchors.margins: card.padding
    }

    Accessible.role: Accessible.Pane
}
