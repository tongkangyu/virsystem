import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.FluentWinUI3

// 共享工具栏按钮：Fluent 按钮 + 可选 Fluent 图标 + 2px 键盘焦点环。
Button {
    id: control

    property string glyph: ""

    flat: true
    hoverEnabled: true
    implicitHeight: Theme.controlHeight
    implicitWidth: Math.max(Theme.controlHeight, row.implicitWidth + Theme.spacing16)
    leftPadding: Theme.spacing8
    rightPadding: Theme.spacing8
    topPadding: 0
    bottomPadding: 0
    scale: control.down ? 0.97 : control.hovered ? 1.01 : 1
    opacity: control.enabled ? 1 : 0.55

    Behavior on scale {
        NumberAnimation {
            duration: Theme.reduceMotion ? 0 : Theme.durationFast
            easing.type: Theme.easeStandard
        }
    }
    Behavior on opacity {
        NumberAnimation {
            duration: Theme.reduceMotion ? 0 : Theme.durationFast
            easing.type: Theme.easeStandard
        }
    }

    background: Rectangle {
        radius: Theme.radiusSmall
        color: control.down ? (Theme.darkMode ? "#33ffffff" : "#14000000")
                            : control.hovered ? (Theme.darkMode ? "#1affffff" : "#0a000000")
                                              : "transparent"
        border.width: control.visualFocus ? 2 : 0
        border.color: Theme.focusRing
        Behavior on color {
            ColorAnimation { duration: Theme.reduceMotion ? 0 : Theme.durationFast }
        }
    }

    contentItem: RowLayout {
        id: row
        spacing: Theme.spacing8

        Text {
            visible: control.glyph.length > 0
            text: control.glyph
            color: control.enabled ? Theme.ink : Theme.muted
            opacity: control.enabled ? 1 : 0.45
            font.family: "Segoe Fluent Icons"
            font.pixelSize: 16
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        Label {
            visible: control.text.length > 0
            text: control.text
            color: control.enabled ? Theme.ink : Theme.muted
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontBody
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
    }

    Accessible.name: text
}
