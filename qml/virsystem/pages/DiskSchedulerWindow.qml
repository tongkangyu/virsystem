pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.FluentWinUI3
import QtQuick.Window

// 磁盘实验同时展示独立逻辑磁盘调度和 FAT 文件区的大文件负载测试。
ApplicationWindow {
    id: diskWindow
    property QtObject bridge
    property string runStatus: qsTr("等待运行四算法对比")
    property string fileTestStatus: qsTr("测试文件：\\tmp\\big.t，4096 B / 64 blocks")

    readonly property color ink: Theme.ink
    readonly property color muted: Theme.muted
    readonly property color line: Theme.line
    readonly property color panel: Theme.panel
    readonly property color surface: Theme.surface
    readonly property color surfaceAlt: Theme.surfaceAlt
    readonly property color unplayed: Theme.buttonSurface
    readonly property color headerColor: Theme.headerSurface

    width: 820
    height: 680
    minimumWidth: 680
    minimumHeight: 520
    visible: false
    title: qsTr("磁盘调度实验")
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
    WindowFrame {
        id: frame
        anchors.fill: parent
        surfaceColor: diskWindow.panel
        borderColor: diskWindow.line
        rounded: diskWindow.visibility !== Window.Maximized

        WindowBackdrop {
            id: backdrop
            anchors.fill: parent
            anchors.margins: -Theme.blurMargin
            z: -1
        }

        Rectangle {
            anchors.fill: parent
            color: diskWindow.panel
            z: -0.5
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            AppTitleBar {
                id: titleBar
                Layout.fillWidth: true
                window: diskWindow
                backdrop: backdrop
                title: qsTr("磁盘调度实验")
                glyph: "\uEDA2"
                detail: qsTr("1500 道 / 400 请求")
                glassLogName: "disk"
                onCloseRequested: diskWindow.closeWindow()
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.margins: 14
                spacing: 10
                RowLayout {
                    Layout.fillWidth: true
                    Label { text: qsTr("算法"); color: diskWindow.muted }
                    ComboBox { id: algorithm; objectName: "diskAlgorithmCombo"; model: ["FCFS", "SSTF", "SCAN", "C-SCAN"]; Layout.preferredWidth: 120 }
                    Button {
                        objectName: "runDisk"
                        text: qsTr("运行四算法对比")
                        onClicked: if (bridge) {
                            var selected = bridge.runDiskSchedule(algorithm.currentText)
                            diskWindow.runStatus = qsTr("已完成：同一批 400 请求，当前展示 %1 轨迹").arg(selected)
                        }
                    }
                    Button { objectName: "diskStep"; text: qsTr("播放一步"); onClicked: if (bridge) bridge.diskScheduleStep() }
                    Label { text: qsTr("已播放 %1").arg(bridge ? bridge.diskScheduleStepIndex : 0); color: Theme.info; Layout.fillWidth: true; horizontalAlignment: Text.AlignRight }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 66
                    Layout.minimumHeight: 66
                    Layout.maximumHeight: 66
                    spacing: 8
                    StatTile {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 64
                        Layout.maximumHeight: 64
                        compact: true
                        label: qsTr("当前算法")
                        value: bridge ? bridge.diskAlgorithm : "-"
                        accentColor: Theme.accent
                    }
                    StatTile {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 64
                        Layout.maximumHeight: 64
                        compact: true
                        label: qsTr("总移动")
                        value: bridge ? bridge.diskTotalMovement : 0
                        accentColor: Theme.warning
                    }
                    StatTile {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 64
                        Layout.maximumHeight: 64
                        compact: true
                        label: qsTr("平均移动")
                        value: Number(bridge ? bridge.diskAverageMovement : 0).toFixed(2)
                        accentColor: Theme.info
                    }
                    StatTile {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 64
                        Layout.maximumHeight: 64
                        compact: true
                        label: qsTr("平均等待")
                        value: Number(bridge ? bridge.diskAverageWait : 0).toFixed(2)
                        accentColor: Theme.success
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    StatusBadge {
                        objectName: "diskRunStatus"
                        text: diskWindow.runStatus
                        tone: diskWindow.runStatus.indexOf(qsTr("已完成")) === 0 ? "success" : "info"
                    }
                    Item { Layout.fillWidth: true }
                }
                AppCard {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 112
                    padding: 6
                    color: Theme.surfaceAlt
                    ColumnLayout {
                        anchors.fill: parent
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
                                id: comparisonRow
                                required property var modelData
                                Layout.fillWidth: true
                                Label { text: comparisonRow.modelData.algorithm; color: comparisonRow.modelData.selected ? Theme.info : diskWindow.ink; font.bold: comparisonRow.modelData.selected; Layout.preferredWidth: 80 }
                                Label { text: comparisonRow.modelData.totalMovement; color: diskWindow.ink; Layout.preferredWidth: 100 }
                                Label { text: Number(comparisonRow.modelData.averageMovement).toFixed(2); color: diskWindow.muted; Layout.preferredWidth: 110 }
                                Label { text: Number(comparisonRow.modelData.averageWait).toFixed(2); color: diskWindow.muted; Layout.fillWidth: true }
                            }
                        }
                    }
                }
                AppCard {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 58
                    padding: 8
                    color: Theme.surface
                    RowLayout {
                        anchors.fill: parent
                        Label { text: qsTr("文件磁盘负载"); color: diskWindow.ink; font.bold: true }
                        Button { text: qsTr("写入 4 KiB 文件"); onClicked: if (bridge) diskWindow.fileTestStatus = bridge.writeLargeDiskTestFile() }
                        Button { text: qsTr("删除测试文件"); onClicked: if (bridge) diskWindow.fileTestStatus = bridge.deleteLargeDiskTestFile() }
                        Label { text: qsTr("已用 %1 / 空闲 %2 blocks").arg(bridge ? bridge.diskUsed : 0).arg(bridge ? bridge.diskFree : 0); color: Theme.warning }
                        Label { text: diskWindow.fileTestStatus; color: diskWindow.muted; elide: Text.ElideRight; Layout.fillWidth: true }
                    }
                }
                SectionHeader {
                    Layout.fillWidth: true
                    title: qsTr("磁头轨迹")
                    titlePixelSize: Theme.fontBody
                }
                AppCard {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 72
                    padding: 8
                    color: Theme.surface
                    ListView {
                        anchors.fill: parent
                        orientation: ListView.Horizontal
                        spacing: 6
                        clip: true
                        model: bridge ? bridge.diskTrajectoryRows : []
                        delegate: Rectangle {
                            id: trajectoryCell
                            required property var modelData
                            width: 52
                            height: 42
                            radius: 3
                            color: trajectoryCell.modelData.played ? Theme.accentFill : diskWindow.unplayed
                            Label { anchors.centerIn: parent; text: trajectoryCell.modelData.track; color: trajectoryCell.modelData.played ? "white" : diskWindow.ink; font.pixelSize: 10 }
                        }
                    }
                }
                SectionHeader {
                    Layout.fillWidth: true
                    title: qsTr("请求完成顺序")
                    titlePixelSize: Theme.fontBody
                }
                AppCard {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    padding: 4
                    color: Theme.surfaceAlt
                    ListView {
                        anchors.fill: parent
                        anchors.margins: 4
                        clip: true
                        model: bridge ? bridge.diskScheduleRows : []
                        delegate: RowLayout {
                            id: scheduleRow
                            required property var modelData
                            width: ListView.view.width
                            height: 27
                            spacing: 8
                            Label { text: scheduleRow.modelData.played ? "✓" : ""; color: Theme.success; Layout.preferredWidth: 20 }
                            Label { text: "#" + scheduleRow.modelData.index; color: diskWindow.muted; Layout.preferredWidth: 38 }
                            Label { text: "request " + scheduleRow.modelData.sequence; color: Theme.info; Layout.preferredWidth: 90 }
                            Label { text: qsTr("track %1").arg(scheduleRow.modelData.track); color: diskWindow.ink; Layout.preferredWidth: 90 }
                            Label { text: qsTr("from %1").arg(scheduleRow.modelData.head); color: diskWindow.muted; Layout.fillWidth: true }
                            Label { text: qsTr("move %1").arg(scheduleRow.modelData.movement); color: Theme.warning; Layout.preferredWidth: 72 }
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
        fileName: "edge-disk.png"
        active: diskWindow.visible
    }
}
