import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import QtQuick.Window

// 磁盘实验同时展示独立逻辑磁盘调度和 FAT 文件区的大文件负载测试。
Window {
    id: diskWindow
    property QtObject bridge
    property string runStatus: qsTr("等待运行四算法对比")
    property string fileTestStatus: qsTr("测试文件：\\tmp\\big.t，4096 B / 64 blocks")
    property bool darkMode: false
    readonly property color ink: darkMode ? "#e6edf3" : "#18212b"
    readonly property color muted: darkMode ? "#9ba8b4" : "#66727d"
    readonly property color line: darkMode ? "#3a4650" : "#d5dce1"
    readonly property color panel: darkMode ? "#202a33" : "#ffffff"
    readonly property color surface: darkMode ? "#27333d" : "#f3f7f8"
    readonly property color surfaceAlt: darkMode ? "#18232c" : "#f6f8f9"
    readonly property color unplayed: darkMode ? "#3a4852" : "#dce5e7"
    readonly property color headerColor: darkMode ? "#0c1218" : "#18212b"

    palette.window: panel
    palette.windowText: ink
    palette.base: panel
    palette.text: ink
    palette.button: darkMode ? "#34414b" : "#dedede"
    palette.buttonText: ink
    palette.highlight: "#087f8c"

    width: 820
    height: 680
    minimumWidth: 680
    minimumHeight: 520
    visible: false
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.Window

    function showWindow() {
        visible = true
        requestActivate()
        if (bridge && bridge.diskScheduleRows.length === 0) {
            bridge.runDiskSchedule("FCFS")
            runStatus = qsTr("已完成：同一批 400 请求，当前展示 FCFS 轨迹")
        }
    }

    function hideWindow() {
        visible = false
    }

    function closeWindow() {
        if (bridge)
            bridge.closeApplication("disk-scheduler")
        visible = false
    }

    onClosing: if (bridge) bridge.closeApplication("disk-scheduler")

    Rectangle {
        id: frame
        anchors.fill: parent
        color: diskWindow.panel
        border.color: diskWindow.line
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
                color: diskWindow.headerColor

                MouseArea {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.rightMargin: 52
                    z: 2
                    onPressed: diskWindow.startSystemMove()
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 8
                    z: 1
                    Label { text: qsTr("磁盘调度实验"); color: "white"; font.bold: true; font.pixelSize: 17 }
                    Label { text: qsTr("1500 道 / 400 请求"); color: "#b9c8cd"; font.pixelSize: 11 }
                    Item { Layout.fillWidth: true }
                    ToolButton {
                        text: "×"
                        Layout.preferredWidth: 40
                        Layout.preferredHeight: 40
                        onClicked: diskWindow.closeWindow()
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
                    Label { text: qsTr("算法"); color: diskWindow.muted }
                    ComboBox { id: algorithm; model: ["FCFS", "SSTF", "SCAN", "C-SCAN"]; Layout.preferredWidth: 120 }
                    Button {
                        text: qsTr("运行四算法对比")
                        onClicked: if (bridge) {
                            var selected = bridge.runDiskSchedule(algorithm.currentText)
                            diskWindow.runStatus = qsTr("已完成：同一批 400 请求，当前展示 %1 轨迹").arg(selected)
                        }
                    }
                    Button { text: qsTr("播放一步"); onClicked: if (bridge) bridge.diskScheduleStep() }
                    Label { text: qsTr("已播放 %1").arg(bridge ? bridge.diskScheduleStepIndex : 0); color: "#087f8c"; Layout.fillWidth: true; horizontalAlignment: Text.AlignRight }
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 16
                    Label { text: qsTr("当前：%1").arg(bridge ? bridge.diskAlgorithm : "-"); color: diskWindow.ink; font.bold: true }
                    Label { text: qsTr("总移动 %1").arg(bridge ? bridge.diskTotalMovement : 0); color: "#d88918" }
                    Label { text: qsTr("平均移动 %1").arg(Number(bridge ? bridge.diskAverageMovement : 0).toFixed(2)); color: diskWindow.muted }
                    Label { text: qsTr("平均等待 %1").arg(Number(bridge ? bridge.diskAverageWait : 0).toFixed(2)); color: diskWindow.muted }
                }
                Label { text: diskWindow.runStatus; color: "#087f8c"; font.bold: true; Layout.fillWidth: true }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 112
                    color: diskWindow.surfaceAlt
                    border.color: diskWindow.line
                    radius: 4
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 6
                        spacing: 2
                        RowLayout {
                            Layout.fillWidth: true
                            Label { text: qsTr("算法"); color: diskWindow.muted; font.bold: true; Layout.preferredWidth: 80 }
                            Label { text: qsTr("总移动"); color: diskWindow.muted; font.bold: true; Layout.preferredWidth: 100 }
                            Label { text: qsTr("平均移动"); color: diskWindow.muted; font.bold: true; Layout.preferredWidth: 110 }
                            Label { text: qsTr("平均等待"); color: diskWindow.muted; font.bold: true; Layout.fillWidth: true }
                        }
                        Repeater {
                            model: bridge ? bridge.diskComparisonRows : []
                            delegate: RowLayout {
                                Layout.fillWidth: true
                                Label { text: modelData.algorithm; color: modelData.selected ? "#087f8c" : diskWindow.ink; font.bold: modelData.selected; Layout.preferredWidth: 80 }
                                Label { text: modelData.totalMovement; color: diskWindow.ink; Layout.preferredWidth: 100 }
                                Label { text: Number(modelData.averageMovement).toFixed(2); color: diskWindow.muted; Layout.preferredWidth: 110 }
                                Label { text: Number(modelData.averageWait).toFixed(2); color: diskWindow.muted; Layout.fillWidth: true }
                            }
                        }
                    }
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 58
                    color: diskWindow.surface
                    border.color: diskWindow.line
                    radius: 4
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 8
                        Label { text: qsTr("文件磁盘负载"); color: diskWindow.ink; font.bold: true }
                        Button { text: qsTr("写入 4 KiB 文件"); onClicked: if (bridge) diskWindow.fileTestStatus = bridge.writeLargeDiskTestFile() }
                        Button { text: qsTr("删除测试文件"); onClicked: if (bridge) diskWindow.fileTestStatus = bridge.deleteLargeDiskTestFile() }
                        Label { text: qsTr("已用 %1 / 空闲 %2 blocks").arg(bridge ? bridge.diskUsed : 0).arg(bridge ? bridge.diskFree : 0); color: "#d88918" }
                        Label { text: diskWindow.fileTestStatus; color: diskWindow.muted; elide: Text.ElideRight; Layout.fillWidth: true }
                    }
                }
                Label { text: qsTr("磁头轨迹"); color: diskWindow.ink; font.bold: true }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 72
                    color: diskWindow.surface
                    border.color: diskWindow.line
                    radius: 4
                    ListView {
                        anchors.fill: parent
                        anchors.margins: 8
                        orientation: ListView.Horizontal
                        spacing: 6
                        clip: true
                        model: bridge ? bridge.diskTrajectoryRows : []
                        delegate: Rectangle {
                            width: 52
                            height: 42
                            radius: 3
                            color: modelData.played ? "#087f8c" : diskWindow.unplayed
                            Label { anchors.centerIn: parent; text: modelData.track; color: modelData.played ? "white" : diskWindow.ink; font.pixelSize: 10 }
                        }
                    }
                }
                Label { text: qsTr("请求完成顺序"); color: diskWindow.ink; font.bold: true }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    color: diskWindow.surfaceAlt
                    border.color: diskWindow.line
                    radius: 4
                    ListView {
                        anchors.fill: parent
                        anchors.margins: 4
                        clip: true
                        model: bridge ? bridge.diskScheduleRows : []
                        delegate: RowLayout {
                            width: ListView.view.width
                            height: 27
                            spacing: 8
                            Label { text: modelData.played ? "✓" : ""; color: "#2e8b57"; Layout.preferredWidth: 20 }
                            Label { text: "#" + modelData.index; color: diskWindow.muted; Layout.preferredWidth: 38 }
                            Label { text: "request " + modelData.sequence; color: "#087f8c"; Layout.preferredWidth: 90 }
                            Label { text: qsTr("track %1").arg(modelData.track); color: diskWindow.ink; Layout.preferredWidth: 90 }
                            Label { text: qsTr("from %1").arg(modelData.head); color: diskWindow.muted; Layout.fillWidth: true }
                            Label { text: qsTr("move %1").arg(modelData.movement); color: "#d88918"; Layout.preferredWidth: 72 }
                        }
                    }
                }
            }
        }
    }
}
