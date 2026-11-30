import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import QtQuick.Window

// 计算器将表达式计算映射为模拟进程，结果仅在进程完成后显示。
Window {
    id: calculatorWindow
    property QtObject bridge
    property string message: ""
    property bool darkMode: false
    readonly property color ink: darkMode ? "#e6edf3" : "#18212b"
    readonly property color muted: darkMode ? "#9ba8b4" : "#66727d"
    readonly property color line: darkMode ? "#3a4650" : "#d5dce1"
    readonly property color panel: darkMode ? "#202a33" : "#ffffff"
    readonly property color surface: darkMode ? "#27333d" : "#f3f7f8"
    readonly property color headerColor: darkMode ? "#0c1218" : "#18212b"

    palette.window: panel
    palette.windowText: ink
    palette.base: panel
    palette.text: ink
    palette.button: darkMode ? "#34414b" : "#dedede"
    palette.buttonText: ink
    palette.highlight: "#087f8c"

    width: 460
    height: 390
    minimumWidth: 400
    minimumHeight: 340
    visible: false
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.Window

    function showWindow() {
        visible = true
        requestActivate()
        expression.forceActiveFocus()
    }

    function hideWindow() {
        visible = false
    }

    function closeWindow() {
        if (bridge)
            bridge.closeApplication("calculator")
        visible = false
    }

    function submit() {
        message = bridge ? bridge.launchCalculator(expression.text) : qsTr("模拟器尚未连接")
    }

    onClosing: if (bridge) bridge.closeApplication("calculator")

    Rectangle {
        id: frame
        anchors.fill: parent
        color: calculatorWindow.panel
        border.color: calculatorWindow.line
        border.width: 1
        radius: 7
        clip: true

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            Rectangle {
                id: titleBar
                Layout.fillWidth: true
                Layout.preferredHeight: 52
                color: calculatorWindow.headerColor

                MouseArea {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.rightMargin: 52
                    z: 2
                    onPressed: calculatorWindow.startSystemMove()
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 8
                    z: 1
                    Label { text: qsTr("模拟计算器"); color: "white"; font.bold: true; font.pixelSize: 17 }
                    Item { Layout.fillWidth: true }
                    ToolButton {
                        text: "×"
                        Layout.preferredWidth: 40
                        Layout.preferredHeight: 40
                        onClicked: calculatorWindow.closeWindow()
                        background: Rectangle { color: parent.down ? "#56616a" : "#6d7780"; radius: 3 }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.margins: 18
                spacing: 10
                Label { text: qsTr("格式：整数、+ - * / % ^ 和括号；指数必须为非负整数"); color: calculatorWindow.muted; font.pixelSize: 12; wrapMode: Text.Wrap; Layout.fillWidth: true }
                RowLayout {
                    Layout.fillWidth: true
                    TextField {
                        id: expression
                        Layout.fillWidth: true
                        placeholderText: qsTr("例如 2 ^ 10 或 (-2) ^ 3")
                        selectByMouse: true
                        onAccepted: calculatorWindow.submit()
                    }
                    Button { text: qsTr("提交"); onClicked: calculatorWindow.submit() }
                }
                Label { text: bridge ? bridge.calculatorStatus : qsTr("未连接"); color: bridge && bridge.calculatorStatus === "Completed" ? "#2e8b57" : "#087f8c"; font.bold: true; font.pixelSize: 17 }
                Label { text: calculatorWindow.message; color: calculatorWindow.message.startsWith("Calculator rejected") ? "#c94c4c" : calculatorWindow.muted; elide: Text.ElideRight; Layout.fillWidth: true }
                ProgressBar {
                    Layout.fillWidth: true
                    visible: bridge && bridge.calculatorStatus !== "Idle" && bridge.calculatorStatus !== "Completed"
                    from: 0
                    to: Math.max(1, bridge ? bridge.calculatorWorkTotal : 0)
                    value: Math.max(0, (bridge ? bridge.calculatorWorkTotal : 0) - (bridge ? bridge.calculatorWorkRemaining : 0))
                }
                Label { text: bridge && bridge.calculatorProcessId >= 0 ? qsTr("模拟进程 P%1").arg(bridge.calculatorProcessId) : qsTr("尚未创建模拟进程"); color: calculatorWindow.muted }
                RowLayout {
                    Layout.fillWidth: true
                    Button { text: bridge && bridge.running ? qsTr("暂停") : qsTr("启动"); onClicked: if (bridge) bridge.running = !bridge.running }
                    Button { text: qsTr("单步"); onClicked: if (bridge) bridge.step() }
                    Item { Layout.fillWidth: true }
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 58
                    color: calculatorWindow.surface
                    border.color: calculatorWindow.line
                    radius: 4
                    Label {
                        anchors.centerIn: parent
                        text: bridge && bridge.calculatorResult.length > 0 ? bridge.calculatorResult
                              : (bridge && bridge.calculatorStatus === "Completed" ? qsTr("无结果") : qsTr("结果将在进程完成后显示"))
                        color: calculatorWindow.ink
                        font.bold: true
                        font.pixelSize: 20
                        elide: Text.ElideRight
                        width: parent.width - 24
                        horizontalAlignment: Text.AlignHCenter
                    }
                }
            }
        }
    }
}
