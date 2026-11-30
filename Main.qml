import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import QtQuick.Window

// 主监控工作台：所有内核状态通过 bridge 快照绑定，QML 不实现操作系统规则。
ApplicationWindow {
    id: window
    width: 1180
    height: Math.min(850, Screen.desktopAvailableHeight - 65)
    minimumWidth: 820
    minimumHeight: 540
    visible: true
    title: qsTr("模拟操作系统 · 实验六")
    color: canvas

    property var bridge: kernel // 避免子窗口属性名与全局 context property 产生绑定循环。
    property real zoomFactor: 1.0
    property bool darkMode: false
    readonly property real baseWorkspaceWidth: 1160
    readonly property real baseWorkspaceHeight: 750

    readonly property color ink: darkMode ? "#e6edf3" : "#18212b"
    readonly property color muted: darkMode ? "#9ba8b4" : "#66727d"
    readonly property color line: darkMode ? "#3a4650" : "#d5dce1"
    readonly property color panel: darkMode ? "#202a33" : "#ffffff"
    readonly property color canvas: darkMode ? "#11181f" : "#eef2f4"
    readonly property color surface: darkMode ? "#27333d" : "#f5f8f9"
    readonly property color surfaceAlt: darkMode ? "#18232c" : "#f7f9fa"
    readonly property color rowAlt: darkMode ? "#24313b" : "#f1f5f6"
    readonly property color freeSurface: darkMode ? "#33414b" : "#dce5e7"
    readonly property color headerColor: darkMode ? "#0c1218" : "#18212b"
    readonly property color teal: "#087f8c"
    readonly property color amber: "#d88918"
    readonly property color red: "#c94c4c"
    readonly property color green: "#2e8b57"

    palette.window: canvas
    palette.windowText: ink
    palette.base: panel
    palette.text: ink
    palette.button: darkMode ? "#34414b" : "#dedede"
    palette.buttonText: ink
    palette.highlight: teal

    function stateColor(state) {
        if (state === "Running") return teal
        if (state === "Blocked") return red
        if (state === "Ready") return amber
        if (state === "Exited") return muted
        return "#8a6f3d"
    }

    function diskColor(status) {
        if (status === "system") return "#334e68"
        if (status === "root" || status === "directory") return teal
        if (status === "used") return amber
        return freeSurface
    }

    function executeCommand() {
        if (commandInput.text.trim().length === 0)
            return
        kernel.executeCommand(commandInput.text)
        commandInput.clear()
    }

    function launchApplication(id) {
        if (!kernel.openApplication(id))
            return
        var target = null
        if (id === "file-manager") target = fileManagerWindow
        else if (id === "calculator") target = calculatorWindow
        else if (id === "cpu-control") target = cpuWindow
        else if (id === "disk-scheduler") target = diskWindow
        if (target)
            window.openApplicationWindow(target)
    }

    function openApplicationWindow(target) {
        target.x = Math.max(20, window.x + (window.width - target.width) / 2)
        target.y = Math.max(48, window.y + (window.height - target.height) / 2)
        target.showWindow()
    }

    function applicationIsOpen(id) {
        for (var index = 0; index < kernel.applicationRows.length; ++index) {
            if (kernel.applicationRows[index].id === id)
                return kernel.applicationRows[index].open
        }
        return false
    }

    // 内核重置或关闭应用后，同步隐藏对应的独立 QML Window。
    function syncApplicationWindows() {
        if (!applicationIsOpen("file-manager")) fileManagerWindow.hideWindow()
        if (!applicationIsOpen("calculator")) calculatorWindow.hideWindow()
        if (!applicationIsOpen("cpu-control")) cpuWindow.hideWindow()
        if (!applicationIsOpen("disk-scheduler")) diskWindow.hideWindow()
    }

    header: ToolBar {
        height: 58
        background: Rectangle { color: headerColor }

        Flickable {
            id: headerScroll
            anchors.fill: parent
            clip: true
            contentWidth: Math.max(width, headerRow.implicitWidth + 36)
            contentHeight: height
            flickableDirection: Flickable.HorizontalFlick
            boundsBehavior: Flickable.StopAtBounds

        RowLayout {
            id: headerRow
            x: 18
            width: Math.max(headerScroll.width - 36, implicitWidth)
            height: parent.height
            spacing: 12

            Label {
                text: qsTr("模拟操作系统")
                color: "white"
                font.pixelSize: 20
                font.bold: true
            }
            Label {
                text: qsTr("实验六")
                color: "#a9c2c7"
                font.pixelSize: 13
            }
            Item { Layout.fillWidth: true }
            Label { text: qsTr("系统时钟"); color: "#a9c2c7"; font.pixelSize: 12 }
            Label { text: kernel.systemTime; color: "white"; font.bold: true; font.pixelSize: 17 }
            Rectangle { width: 1; height: 24; color: "#53616d" }

            RowLayout {
                spacing: 7
                Switch {
                    id: autoSwitch
                    text: ""
                    checked: kernel.autoArrival
                    Layout.preferredWidth: 48
                    Layout.preferredHeight: 28
                    indicator: Rectangle {
                        x: 0
                        y: (autoSwitch.height - height) / 2
                        implicitWidth: 46
                        implicitHeight: 24
                        radius: 12
                        color: autoSwitch.checked ? window.green : "#5b6872"
                        border.color: autoSwitch.checked ? "#86c79e" : "#aeb8bd"
                        border.width: 1
                        Rectangle {
                            width: 18
                            height: 18
                            y: 2
                            x: autoSwitch.checked ? parent.width - width - 3 : 3
                            radius: 9
                            color: "white"
                        }
                    }
                    onToggled: kernel.autoArrival = checked
                }
                Label {
                    text: kernel.autoArrival ? qsTr("自动到达：开") : qsTr("自动到达：关")
                    color: kernel.autoArrival ? "#bce8c8" : "#c5cdd1"
                    font.pixelSize: 12
                }
            }

            Label { text: qsTr("缩放"); color: "#a9c2c7"; font.pixelSize: 12 }
            ToolButton {
                text: "−"
                Layout.preferredWidth: 30
                Layout.preferredHeight: 30
                ToolTip.visible: hovered
                ToolTip.text: qsTr("缩小主界面")
                onClicked: window.zoomFactor = Math.max(0.85, Number((window.zoomFactor - 0.05).toFixed(2)))
            }
            Label {
                text: Math.round(window.zoomFactor * 100) + "%"
                color: "white"
                horizontalAlignment: Text.AlignHCenter
                Layout.preferredWidth: 44
            }
            ToolButton {
                text: "+"
                Layout.preferredWidth: 30
                Layout.preferredHeight: 30
                ToolTip.visible: hovered
                ToolTip.text: qsTr("放大主界面")
                onClicked: window.zoomFactor = Math.min(1.2, Number((window.zoomFactor + 0.05).toFixed(2)))
            }

            Button {
                text: window.darkMode ? qsTr("浅色模式") : qsTr("深色模式")
                Layout.preferredWidth: 88
                Layout.preferredHeight: 34
                onClicked: window.darkMode = !window.darkMode
            }

            Button {
                text: kernel.running ? qsTr("暂停") : qsTr("启动")
                Layout.preferredWidth: 78
                Layout.preferredHeight: 34
                onClicked: kernel.running = !kernel.running
            }
            Button {
                text: qsTr("单步")
                Layout.preferredWidth: 78
                Layout.preferredHeight: 34
                onClicked: kernel.step()
            }
            Button {
                text: qsTr("重置")
                Layout.preferredWidth: 78
                Layout.preferredHeight: 34
                onClicked: kernel.reset()
            }
        }
        }
    }

    // 工作区按可用宽高扩展；小窗口仍可双向滚动而不是压缩到不可读。
    Flickable {
        id: workspaceScroll
        anchors.fill: parent
        anchors.margins: 14
        clip: true
        contentWidth: workspace.width * window.zoomFactor
        contentHeight: workspace.height * window.zoomFactor
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.HorizontalAndVerticalFlick

        ScrollBar.horizontal: ScrollBar { policy: ScrollBar.AsNeeded }
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        Item {
            id: workspace
            width: Math.max(window.baseWorkspaceWidth, workspaceScroll.width / window.zoomFactor)
            height: Math.max(window.baseWorkspaceHeight, workspaceScroll.height / window.zoomFactor)
            scale: window.zoomFactor // 缩放只影响视觉尺寸，布局仍使用稳定的设计坐标。
            transformOrigin: Item.TopLeft

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 12

        RowLayout {
            id: overview
            Layout.fillWidth: true
            Layout.minimumHeight: 84
            Layout.preferredHeight: 84
            Layout.maximumHeight: 84
            spacing: 10

            Repeater {
                model: [
                    { label: qsTr("当前调度"), value: kernel.currentProcessId === 0 ? qsTr("P0 闲逛") : "P" + kernel.currentProcessId, accent: teal },
                    { label: qsTr("本步执行"), value: kernel.lastExecution.pid === undefined ? "—"
                        : "P" + kernel.lastExecution.pid + " · " + kernel.lastExecution.instruction, accent: amber },
                    { label: qsTr("当前时间片"), value: kernel.quantumRemaining, accent: red },
                    { label: qsTr("内存占用"), value: kernel.memoryUsed + " / 512 B", accent: green },
                    { label: qsTr("磁盘空闲"), value: kernel.diskFree + " blocks", accent: "#536dfe" }
                ]
                delegate: Rectangle {
                    Layout.fillWidth: true
                    Layout.minimumHeight: overview.height
                    Layout.preferredHeight: overview.height
                    Layout.maximumHeight: overview.height
                    color: panel
                    border.color: line
                    radius: 6

                    Rectangle {
                        width: 4
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        color: modelData.accent
                        radius: 2
                    }
                    Label {
                        anchors.left: parent.left
                        anchors.leftMargin: 16
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.top: parent.top
                        anchors.topMargin: 12
                        text: modelData.label
                        color: muted
                        font.pixelSize: 12
                        elide: Text.ElideRight
                    }
                    Label {
                        anchors.left: parent.left
                        anchors.leftMargin: 16
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 12
                        text: modelData.value
                        color: ink
                        font.pixelSize: 18
                        font.bold: true
                        elide: Text.ElideRight
                    }
                }
            }
        }

        RowLayout {
            id: applications
            Layout.fillWidth: true
            Layout.preferredHeight: 62
            Layout.minimumHeight: 62
            Layout.maximumHeight: 62
            spacing: 8
            Label { text: qsTr("应用"); color: ink; font.bold: true; font.pixelSize: 15; Layout.preferredWidth: 52 }
            Repeater {
                model: kernel.applicationRows
                delegate: Button {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    text: modelData.title + (modelData.open ? qsTr(" · 已打开") : "")
                    onClicked: window.launchApplication(modelData.id)
                }
            }
        }

        RowLayout {
            id: dashboard
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 12

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumWidth: 300
                Layout.preferredWidth: 1

                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    color: panel
                    border.color: line
                    radius: 6

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            Label { text: qsTr("用户命令接口"); color: ink; font.bold: true; font.pixelSize: 16 }
                            Item { Layout.fillWidth: true }
                            Label { text: qsTr("SHELL"); color: teal; font.pixelSize: 11; font.bold: true }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 36
                            TextField {
                                id: commandInput
                                Layout.fillWidth: true
                                placeholderText: qsTr("输入命令，例如 run \\bin\\ini.e")
                                selectByMouse: true
                                onAccepted: window.executeCommand()
                            }
                            Button { text: qsTr("执行"); Layout.preferredWidth: 68; onClicked: window.executeCommand() }
                        }
                        Label { text: qsTr("系统日志"); color: ink; font.bold: true; Layout.preferredHeight: 24; topPadding: 6 }
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            color: "#15202a"
                            radius: 4
                            ScrollView {
                                id: logScroll
                                anchors.fill: parent
                                anchors.margins: 8
                                clip: true
                                contentWidth: availableWidth
                                Text {
                                    width: logScroll.availableWidth
                                    text: kernel.logRows.join("\n")
                                    textFormat: Text.PlainText
                                    color: "#d8e3e8"
                                    font.family: "Consolas"
                                    font.pixelSize: 12
                                    wrapMode: Text.Wrap
                                }
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 32
                            Label { text: qsTr("create · delete · type · copy · mkdir · rmdir · dir · run · kill"); color: muted; font.pixelSize: 10; elide: Text.ElideRight; Layout.fillWidth: true }
                            Button { text: qsTr("清空"); Layout.preferredWidth: 58; onClicked: kernel.clearLogs() }
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumWidth: 300
                Layout.preferredWidth: 1
                spacing: 12

                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 325
                    Layout.preferredHeight: 1.45
                    color: panel
                    border.color: line
                    radius: 6

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8
                        Label { text: qsTr("进程管理 / CPU"); color: ink; font.bold: true; font.pixelSize: 16; Layout.preferredHeight: 28 }
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 146
                            Layout.minimumHeight: 146
                            Layout.maximumHeight: 146
                            color: surface
                            border.color: line
                            radius: 4
                            GridLayout {
                                anchors.fill: parent
                                anchors.margins: 10
                                columns: 2
                                rowSpacing: 5
                                Label { text: qsTr("当前调度进程"); color: muted }
                                Label { text: kernel.currentProcessId === 0 ? qsTr("P0 闲逛进程") : "P" + kernel.currentProcessId; color: teal; font.bold: true }
                                Label { text: qsTr("程序计数器 PC"); color: muted }
                                Label { text: kernel.currentPc; color: ink; font.bold: true }
                                Label { text: qsTr("寄存器 AX"); color: muted }
                                Label { text: kernel.currentX; color: ink; font.bold: true }
                                Label { text: qsTr("指令寄存器 IR"); color: muted }
                                Label { text: kernel.currentInstruction; color: ink; font.family: "Consolas"; elide: Text.ElideRight; Layout.fillWidth: true }
                                Label { text: qsTr("本步结果"); color: muted }
                                Label {
                                    text: kernel.lastExecution.pid > 0
                                        ? "P" + kernel.lastExecution.pid + " · x=" + kernel.lastExecution.x : "—"
                                    color: ink
                                }
                                Label { text: qsTr("本步 PSW 中断"); color: muted }
                                Label {
                                    text: [kernel.lastInterrupts & 1 ? qsTr("结束") : "",
                                           kernel.lastInterrupts & 2 ? qsTr("时钟") : "",
                                           kernel.lastInterrupts & 4 ? qsTr("I/O") : ""].filter(Boolean).join(" · ") || "—"
                                    color: kernel.lastInterrupts ? amber : muted
                                }
                            }
                        }
                        GridLayout {
                            Layout.fillWidth: true
                            columns: 2
                            columnSpacing: 8
                            rowSpacing: 3
                            Label { text: qsTr("就绪队列"); color: muted; font.pixelSize: 12 }
                            Label {
                                Layout.fillWidth: true; color: teal; font.pixelSize: 12; elide: Text.ElideRight
                                text: kernel.readyPids.length ? kernel.readyPids.join(" → ") : qsTr("空")
                                ToolTip.visible: readyHover.hovered
                                ToolTip.text: text
                                HoverHandler { id: readyHover }
                            }
                            Label { text: qsTr("阻塞队列"); color: muted; font.pixelSize: 12 }
                            Label {
                                Layout.fillWidth: true; color: amber; font.pixelSize: 12; elide: Text.ElideRight
                                text: kernel.blockedPids.length ? kernel.blockedPids.join(" · ") : qsTr("空")
                                ToolTip.visible: blockedHover.hovered
                                ToolTip.text: text
                                HoverHandler { id: blockedHover }
                            }
                        }
                        Label { text: qsTr("PCB %1 / 10 · 含近期退出结果").arg(kernel.activeProcessCount); color: ink; font.bold: true; Layout.preferredHeight: 22 }
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            color: surfaceAlt
                            border.color: line
                            radius: 4
                            ListView {
                                anchors.fill: parent
                                anchors.margins: 4
                                clip: true
                                model: kernel.processRows
                                delegate: Rectangle {
                                    width: ListView.view.width
                                    height: 36
                                    color: index % 2 ? panel : rowAlt
                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 8
                                        spacing: 6
                                        Label { text: "P" + modelData.pid; color: ink; font.bold: true; Layout.preferredWidth: 28 }
                                        Label { text: modelData.state; color: window.stateColor(modelData.state); font.bold: true; Layout.preferredWidth: 62 }
                                        Label { text: modelData.program; color: muted; elide: Text.ElideMiddle; Layout.fillWidth: true }
                                        Label { text: "PC " + modelData.pc + "/" + modelData.total; color: muted; Layout.preferredWidth: 66 }
                                        Label { text: "x=" + modelData.x; color: ink; Layout.preferredWidth: 34 }
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 170
                    Layout.preferredHeight: 0.85
                    color: panel
                    border.color: line
                    radius: 6

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8
                        Label { text: qsTr("动态分区内存"); color: ink; font.bold: true; font.pixelSize: 16; Layout.preferredHeight: 28 }
                         Label {
                             text: qsTr("首次适配 · 空闲 %1 B · 最大空洞 %2 B · 外部碎片 %3%")
                                 .arg(kernel.memoryStats["freeBytes"])
                                 .arg(kernel.memoryStats["largestFree"])
                                 .arg(kernel.memoryStats["externalFragmentation"])
                             color: muted
                             font.pixelSize: 11
                             Layout.preferredHeight: 18
                             elide: Text.ElideRight
                         }
                         Rectangle {
                             Layout.fillWidth: true
                             Layout.preferredHeight: 34
                            Layout.minimumHeight: 34
                            Layout.maximumHeight: 34
                            color: surface
                            border.color: line
                            Row {
                                anchors.fill: parent
                                Repeater {
                                    model: kernel.memoryRows
                                    delegate: Rectangle {
                                        width: Math.max(2, parent.width * modelData.size / 512)
                                        height: parent.height
                                        color: modelData.free ? freeSurface : teal
                                        border.color: "white"
                                        Label { anchors.centerIn: parent; text: modelData.free ? "" : "P" + modelData.pid; color: "white"; font.pixelSize: 10; visible: width > 26 }
                                    }
                                 }
                             }
                         }
                         RowLayout {
                             Layout.fillWidth: true
                             Label { text: qsTr("待装入"); color: muted; font.pixelSize: 11 }
                             Label {
                                 Layout.fillWidth: true; color: kernel.memoryWaiters.length ? amber : muted
                                 font.pixelSize: 11; elide: Text.ElideRight
                                 text: kernel.memoryWaiters.length ? kernel.memoryWaiters.join(" · ") : qsTr("空")
                                 ToolTip.visible: memoryHover.hovered
                                 ToolTip.text: text
                                 HoverHandler { id: memoryHover }
                             }
                         }
                         ListView {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            model: kernel.memoryRows
                            delegate: RowLayout {
                                width: ListView.view.width
                                height: 26
                                Label { text: modelData.free ? qsTr("空闲") : "P" + modelData.pid; color: modelData.free ? muted : teal; font.bold: true; Layout.preferredWidth: 54 }
                                Label { text: modelData.start + " - " + (modelData.start + modelData.size - 1); color: ink; Layout.fillWidth: true }
                                Label { text: modelData.size + " B"; color: muted; Layout.preferredWidth: 55 }
                            }
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumWidth: 300
                Layout.preferredWidth: 1
                spacing: 12

                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 371
                    Layout.preferredHeight: 1.35
                    color: panel
                    border.color: line
                    radius: 6

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 7
                        Label { text: qsTr("文件管理 / 磁盘"); color: ink; font.bold: true; font.pixelSize: 16; Layout.preferredHeight: 28 }
                        Label { text: qsTr("目录结构"); color: muted; font.bold: true; Layout.preferredHeight: 20 }
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.minimumHeight: 130
                            Layout.preferredHeight: 1
                            color: surfaceAlt
                            border.color: line
                            radius: 4
                            ListView {
                                anchors.fill: parent
                                anchors.margins: 5
                                clip: true
                                model: kernel.directoryRows
                                delegate: RowLayout {
                                    width: ListView.view.width
                                    height: 26
                                    spacing: 6
                                    Label { text: modelData.kind; color: modelData.kind === "DIR" ? teal : (modelData.kind === "EXE" ? amber : muted); font.bold: true; Layout.preferredWidth: 38 }
                                    Label { text: modelData.path; color: ink; elide: Text.ElideMiddle; Layout.fillWidth: true }
                                    Label { text: modelData.blocks + " blk"; color: muted; Layout.preferredWidth: 48 }
                                }
                            }
                        }
                        Label { text: qsTr("磁盘块使用情况"); color: muted; font.bold: true; Layout.preferredHeight: 20 }
                        ScrollView {
                            id: diskScroll
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.minimumHeight: 96
                            clip: true
                            Grid {
                                id: diskGrid
                                width: diskScroll.width
                                columns: 32
                                rowSpacing: 2
                                columnSpacing: 2
                                Repeater {
                                    model: kernel.diskRows
                                    delegate: Rectangle {
                                        width: Math.max(6, Math.floor((diskGrid.width - 64) / 32))
                                        height: width
                                        radius: 2
                                        color: window.diskColor(modelData.status)
                                        border.color: modelData.status === "free" ? line : panel
                                        ToolTip.visible: tileMouse.containsMouse
                                        ToolTip.text: qsTr("块 %1: %2 %3").arg(modelData.block).arg(modelData.status).arg(modelData.owner)
                                        MouseArea { id: tileMouse; anchors.fill: parent; hoverEnabled: true }
                                    }
                                }
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 18
                            spacing: 10
                            Label { text: qsTr("系统"); color: "#334e68"; font.pixelSize: 10 }
                            Label { text: qsTr("目录"); color: teal; font.pixelSize: 10 }
                            Label { text: qsTr("文件"); color: amber; font.pixelSize: 10 }
                            Label { text: qsTr("空闲"); color: muted; font.pixelSize: 10 }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 160
                    Layout.preferredHeight: 0.65
                    color: panel
                    border.color: line
                    radius: 6

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 7
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            Label { text: qsTr("设备管理 / 阻塞队列"); color: ink; font.bold: true; font.pixelSize: 16 }
                            Item { Layout.fillWidth: true }
                            Label { text: qsTr("A×2  B×3  C×3"); color: muted; font.pixelSize: 11 }
                        }
                        ListView {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            model: kernel.deviceRows
                            delegate: Rectangle {
                                width: ListView.view.width
                                height: 32
                                color: index % 2 ? panel : rowAlt
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    spacing: 6
                                    Label { text: modelData.type + modelData.number; color: teal; font.bold: true; Layout.preferredWidth: 38 }
                                    Label { text: modelData.busy ? qsTr("占用 P") + modelData.pid : qsTr("空闲"); color: modelData.busy ? red : green; Layout.preferredWidth: 70 }
                                    Label { text: modelData.busy ? modelData.remaining + qsTr(" tick") : ""; color: muted; Layout.preferredWidth: 55 }
                                    Label {
                                        id: deviceWaitLabel
                                        text: modelData.waiting.length ? qsTr("等待：") + modelData.waiting : ""
                                        color: amber
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                        ToolTip.visible: deviceWaitHover.hovered && truncated
                                        ToolTip.text: text
                                        HoverHandler { id: deviceWaitHover }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
            }
        }
    }

    Connections {
        target: window.bridge
        function onStateChanged() {
            window.syncApplicationWindows()
        }
    }

    FileManagerWindow {
        id: fileManagerWindow
        bridge: window.bridge
        darkMode: window.darkMode
    }

    CalculatorWindow {
        id: calculatorWindow
        bridge: window.bridge
        darkMode: window.darkMode
    }

    CpuControlWindow {
        id: cpuWindow
        bridge: window.bridge
        darkMode: window.darkMode
    }

    DiskSchedulerWindow {
        id: diskWindow
        bridge: window.bridge
        darkMode: window.darkMode
    }
}
