import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import QtQuick.Window

// CPU 控制台用于观察单核 RR 调度、滑动窗口利用率和压力进程生命周期。
Window {
    id: cpuWindow
    property QtObject bridge
    property string stressStatus: qsTr("尚未运行压力测试")
    property bool darkMode: false
    readonly property color ink: darkMode ? "#e6edf3" : "#18212b"
    readonly property color muted: darkMode ? "#9ba8b4" : "#66727d"
    readonly property color line: darkMode ? "#3a4650" : "#d5dce1"
    readonly property color panel: darkMode ? "#202a33" : "#ffffff"
    readonly property color surface: darkMode ? "#27333d" : "#f3f7f8"
    readonly property color surfaceAlt: darkMode ? "#18232c" : "#f6f8f9"
    readonly property color headerColor: darkMode ? "#0c1218" : "#18212b"

    palette.window: panel
    palette.windowText: ink
    palette.base: panel
    palette.text: ink
    palette.button: darkMode ? "#34414b" : "#dedede"
    palette.buttonText: ink
    palette.highlight: "#087f8c"

    width: 720
    height: 620
    minimumWidth: 620
    minimumHeight: 500
    visible: false
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.Window

    function showWindow() {
        visible = true
        requestActivate()
    }

    function hideWindow() {
        visible = false
    }

    function closeWindow() {
        if (bridge)
            bridge.closeApplication("cpu-control")
        visible = false
    }

    onClosing: if (bridge) bridge.closeApplication("cpu-control")

    Rectangle {
        id: frame
        anchors.fill: parent
        color: cpuWindow.panel
        border.color: cpuWindow.line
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
                color: cpuWindow.headerColor

                MouseArea {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.rightMargin: 52
                    z: 2
                    onPressed: cpuWindow.startSystemMove()
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 8
                    z: 1
                    Label { text: qsTr("CPU 控制台"); color: "white"; font.bold: true; font.pixelSize: 17 }
                    Item { Layout.fillWidth: true }
                    ToolButton {
                        text: "×"
                        Layout.preferredWidth: 40
                        Layout.preferredHeight: 40
                        onClicked: cpuWindow.closeWindow()
                        background: Rectangle { color: parent.down ? "#56616a" : "#6d7780"; radius: 3 }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.margins: 14
                spacing: 10
                RowLayout {
                    Layout.fillWidth: true
                    Label { text: qsTr("时间片"); color: cpuWindow.muted; Layout.preferredWidth: 70 }
                    SpinBox {
                        from: 1
                        to: 32
                        value: bridge ? bridge.quantum : 6
                        onValueModified: if (bridge) bridge.quantum = value
                    }
                    Label { text: qsTr("模拟时钟间隔"); color: cpuWindow.muted; Layout.preferredWidth: 105 }
                    SpinBox {
                        from: 80
                        to: 2000
                        stepSize: 20
                        value: bridge ? bridge.simulationIntervalMs : 420
                        onValueModified: if (bridge) bridge.simulationIntervalMs = value
                    }
                    Item { Layout.fillWidth: true }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Label { text: bridge && bridge.autoArrival ? qsTr("自动进程到达：开") : qsTr("自动进程到达：关"); color: cpuWindow.muted; Layout.fillWidth: true }
                    Switch {
                        checked: bridge ? bridge.autoArrival : false
                        onToggled: if (bridge) bridge.autoArrival = checked
                    }
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 72
                    color: cpuWindow.surface
                    border.color: cpuWindow.line
                    radius: 4
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        Label { text: qsTr("单核 CPU 利用率（最近 24 tick）"); color: cpuWindow.muted }
                        Label { text: Number(bridge ? bridge.cpuUtilization : 0).toFixed(1) + "%"; color: "#087f8c"; font.bold: true; font.pixelSize: 22; Layout.preferredWidth: 88 }
                        ProgressBar { from: 0; to: 100; value: bridge ? bridge.cpuUtilization : 0; Layout.fillWidth: true }
                        Label { text: qsTr("忙碌 %1 / %2 tick").arg(bridge ? bridge.cpuBusyTicks : 0).arg(bridge ? bridge.systemTime : 0); color: cpuWindow.muted; Layout.preferredWidth: 120; horizontalAlignment: Text.AlignRight }
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Button { text: bridge && bridge.running ? qsTr("暂停") : qsTr("启动"); onClicked: if (bridge) bridge.running = !bridge.running }
                    Button { text: qsTr("单步"); onClicked: if (bridge) bridge.step() }
                    Button { text: qsTr("CPU 压力测试"); onClicked: if (bridge) cpuWindow.stressStatus = bridge.launchStressTest() }
                    Button { text: qsTr("停止压力测试"); onClicked: if (bridge) cpuWindow.stressStatus = bridge.stopStressTest() }
                    Button { text: qsTr("重置"); onClicked: if (bridge) bridge.reset() }
                    Item { Layout.fillWidth: true }
                    Label { text: bridge ? qsTr("当前 P%1 / %2").arg(bridge.currentProcessId).arg(bridge.currentProcessState) : qsTr("未连接"); color: "#087f8c"; font.bold: true }
                }
                Label { text: cpuWindow.stressStatus; color: cpuWindow.muted; elide: Text.ElideRight; Layout.fillWidth: true }
                Label { text: qsTr("CPU 指令轨迹"); color: cpuWindow.ink; font.bold: true }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    color: cpuWindow.surfaceAlt
                    border.color: cpuWindow.line
                    radius: 4
                    ListView {
                        anchors.fill: parent
                        anchors.margins: 4
                        clip: true
                        model: bridge ? bridge.cpuTraceRows : []
                        delegate: RowLayout {
                            width: ListView.view.width
                            height: 28
                            spacing: 7
                            Label { text: "t" + modelData.time; color: cpuWindow.muted; Layout.preferredWidth: 45 }
                            Label { text: "P" + modelData.pid; color: "#087f8c"; font.bold: true; Layout.preferredWidth: 34 }
                            Label { text: modelData.instruction; color: cpuWindow.ink; Layout.preferredWidth: 95; elide: Text.ElideRight }
                            Label { text: modelData.event; color: cpuWindow.muted; Layout.fillWidth: true; elide: Text.ElideRight }
                            Label { text: "PC " + modelData.pc; color: cpuWindow.muted; Layout.preferredWidth: 48 }
                            Label { text: "q " + modelData.quantum; color: "#d88918"; Layout.preferredWidth: 42 }
                        }
                    }
                }
            }
        }
    }
}
