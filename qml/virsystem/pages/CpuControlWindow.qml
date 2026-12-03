pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.FluentWinUI3
import QtQuick.Window

// CPU 控制台用于观察单核 RR 调度、滑动窗口利用率和压力进程生命周期。
ApplicationWindow {
    id: cpuWindow
    property QtObject bridge
    property string stressStatus: qsTr("尚未运行压力测试")

    readonly property color ink: Theme.ink
    readonly property color muted: Theme.muted
    readonly property color line: Theme.line
    readonly property color panel: Theme.panel
    readonly property color surface: Theme.surface
    readonly property color surfaceAlt: Theme.surfaceAlt
    readonly property color headerColor: Theme.headerSurface

    width: 720
    height: 620
    minimumWidth: 620
    minimumHeight: 500
    visible: false
    title: qsTr("CPU 控制台")
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.Window

    font.family: Theme.fontFamily
    font.pixelSize: Theme.fontBody

    palette.window: panel
    palette.windowText: ink
    palette.base: panel
    palette.text: ink
    palette.button: Theme.buttonSurface
    palette.buttonText: ink
    palette.highlight: Theme.selection
    palette.highlightedText: Theme.selectionText

    function showWindow() {
        var wasVisible = visible
        visible = true
        requestActivate()
        if (!wasVisible)
            frame.playReveal()
        titleGlass.refresh()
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
    WindowFrame {
        id: frame
        anchors.fill: parent
        surfaceColor: cpuWindow.panel
        borderColor: cpuWindow.line
        rounded: cpuWindow.visibility !== Window.Maximized

        WindowBackdrop {
            id: backdrop
            anchors.fill: parent
            anchors.margins: -Theme.blurMargin
            z: -1
        }

        Rectangle {
            anchors.fill: parent
            color: cpuWindow.panel
            z: -0.5
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            AppTitleBar {
                id: titleBar
                Layout.fillWidth: true
                window: cpuWindow
                backdrop: backdrop
                title: qsTr("CPU 控制台")
                glyph: "\uE950"
                glassLogName: "cpu"
                onCloseRequested: cpuWindow.closeWindow()
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.margins: 14
                spacing: 10
                AppCard {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 112
                    padding: 12
                    color: Theme.surfaceAlt
                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 8
                        RowLayout {
                            Layout.fillWidth: true
                            Label { text: qsTr("调度参数"); color: Theme.ink; font.bold: true }
                            Item { Layout.fillWidth: true }
                            Label { text: bridge && bridge.autoArrival ? qsTr("自动到达：开") : qsTr("自动到达：关"); color: bridge && bridge.autoArrival ? Theme.success : cpuWindow.muted; font.pixelSize: Theme.fontCaption }
                            Switch {
                                Accessible.name: qsTr("自动进程到达")
                                checked: bridge ? bridge.autoArrival : false
                                onToggled: if (bridge) bridge.autoArrival = checked
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Label { text: qsTr("时间片"); color: cpuWindow.muted; Layout.preferredWidth: 70 }
                            SpinBox {
                                objectName: "quantumSpin"
                                Accessible.name: qsTr("RR 时间片")
                                from: 1
                                to: 32
                                value: cpuWindow.bridge ? cpuWindow.bridge.quantum : 6
                                onValueModified: if (cpuWindow.bridge) cpuWindow.bridge.quantum = value
                            }
                            Label { text: qsTr("模拟时钟间隔"); color: cpuWindow.muted; Layout.preferredWidth: 105 }
                            SpinBox {
                                objectName: "intervalSpin"
                                from: 80
                                to: 2000
                                stepSize: 20
                                value: bridge ? bridge.simulationIntervalMs : 420
                                onValueModified: if (bridge) bridge.simulationIntervalMs = value
                            }
                            Item { Layout.fillWidth: true }
                        }
                    }
                }
                AppCard {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 72
                    padding: 10
                    RowLayout {
                        anchors.fill: parent
                        Label { text: qsTr("单核 CPU 利用率（最近 24 tick）"); color: cpuWindow.muted; font.family: Theme.fontFamily; font.pixelSize: Theme.fontCaption }
                        Label { text: Number(bridge ? bridge.cpuUtilization : 0).toFixed(1) + "%"; color: Theme.info; font.bold: true; font.pixelSize: 22; Layout.preferredWidth: 88 }
                        ProgressBar { from: 0; to: 100; value: bridge ? bridge.cpuUtilization : 0; Layout.fillWidth: true }
                        Label { text: qsTr("忙碌 %1 / %2 tick").arg(bridge ? bridge.cpuBusyTicks : 0).arg(bridge ? bridge.systemTime : 0); color: cpuWindow.muted; Layout.preferredWidth: 120; horizontalAlignment: Text.AlignRight; font.family: Theme.fontFamily; font.pixelSize: Theme.fontCaption }
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Button { objectName: "startPause"; text: bridge && bridge.running ? qsTr("暂停") : qsTr("启动"); onClicked: if (bridge) bridge.running = !bridge.running }
                    Button { objectName: "stepButton"; text: qsTr("单步"); onClicked: if (bridge) bridge.step() }
                    Button { text: qsTr("CPU 压力测试"); onClicked: if (bridge) cpuWindow.stressStatus = bridge.launchStressTest() }
                    Button { text: qsTr("停止压力测试"); onClicked: if (bridge) cpuWindow.stressStatus = bridge.stopStressTest() }
                    Button { text: qsTr("重置"); onClicked: if (bridge) bridge.reset() }
                    Item { Layout.fillWidth: true }
                    StatusBadge {
                        objectName: "cpuCurrent"
                        text: bridge ? qsTr("当前 P%1 / %2").arg(bridge.currentProcessId).arg(bridge.currentProcessState) : qsTr("未连接")
                        tone: bridge && bridge.currentProcessId > 0 ? "info" : "neutral"
                    }
                }
                Label { text: cpuWindow.stressStatus; color: cpuWindow.muted; elide: Text.ElideRight; Layout.fillWidth: true }
                SectionHeader {
                    Layout.fillWidth: true
                    title: qsTr("CPU 指令轨迹")
                    titlePixelSize: Theme.fontBody
                }
                AppCard {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    padding: 4
                    color: Theme.surfaceAlt
                    Item {
                        anchors.fill: parent
                        anchors.margins: 4
                        ListView {
                            id: traceList
                            anchors.fill: parent
                            clip: true
                            model: bridge ? bridge.cpuTraceRows : []
                            delegate: RowLayout {
                                id: traceRow
                                required property var modelData
                                width: ListView.view.width
                                height: 28
                                spacing: 7
                                Label { text: "t" + traceRow.modelData.time; color: cpuWindow.muted; Layout.preferredWidth: 45 }
                                Label { text: "P" + traceRow.modelData.pid; color: Theme.info; font.bold: true; Layout.preferredWidth: 34 }
                                Label { text: traceRow.modelData.instruction; color: cpuWindow.ink; Layout.preferredWidth: 95; elide: Text.ElideRight }
                                Label { text: traceRow.modelData.event; color: cpuWindow.muted; Layout.fillWidth: true; elide: Text.ElideRight }
                                Label { text: "PC " + traceRow.modelData.pc; color: cpuWindow.muted; Layout.preferredWidth: 48 }
                                Label { text: "q " + traceRow.modelData.quantum; color: Theme.warning; Layout.preferredWidth: 42 }
                            }
                        }
                        Item {
                            anchors.fill: traceList
                            visible: !bridge || bridge.cpuTraceRows.length === 0
                            z: 1
                            Column {
                                anchors.centerIn: parent
                                spacing: 6
                                Label {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: qsTr("暂无指令轨迹")
                                    color: cpuWindow.ink
                                    font.bold: true
                                }
                                Label {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: qsTr("启动 CPU 或执行单步后，这里会显示调度记录")
                                    color: cpuWindow.muted
                                    font.pixelSize: Theme.fontCaption
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    readonly property alias titleGlass: titleBar
    onVisibleChanged: if (visible) titleBar.refresh()

    CaptureProbe {
        target: frame
        fileName: "edge-cpu.png"
        active: cpuWindow.visible
    }
}
