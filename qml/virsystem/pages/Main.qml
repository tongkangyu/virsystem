pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.FluentWinUI3
import QtQuick.Window

// 主监控工作台：所有内核状态通过 bridge 快照绑定，QML 不实现操作系统规则。
ApplicationWindow {
    id: window
    width: 1180
    height: Math.min(850, Screen.desktopAvailableHeight - 65)
    minimumWidth: 820
    minimumHeight: 540
    visible: true
    title: qsTr("模拟操作系统")
    color: Theme.canvas

    property var bridge: kernel // 避免子窗口属性名与全局 context property 产生绑定循环。
    property real zoomFactor: 1.0
    property real workspaceRevealProgress: 1
    readonly property real baseWorkspaceWidth: 1160
    readonly property real baseWorkspaceHeight: 750

    font.family: Theme.fontFamily
    font.pixelSize: Theme.fontBody

    // Theme 是唯一主题状态；主入口只把派生值写给 Fluent 控件。
    function syncTheme() {
        Application.styleHints.colorScheme = Theme.darkMode ? Qt.Dark : Qt.Light
        console.log("APP_THEME_DARK=" + Theme.darkMode
                    + " colorScheme=" + Application.styleHints.colorScheme)
    }

    function playWorkspaceReveal() {
        workspaceRevealAnimation.stop()
        workspaceRevealProgress = Theme.reduceMotion ? 1 : 0
        if (!Theme.reduceMotion)
            workspaceRevealAnimation.start()
    }

    Component.onCompleted: {
        syncTheme()
        playWorkspaceReveal()
    }

    Connections {
        target: Theme
        function onDarkModeChanged() { window.syncTheme() }
        function onReduceMotionChanged() {
            if (Theme.reduceMotion) {
                workspaceRevealAnimation.stop()
                window.workspaceRevealProgress = 1
            }
        }
    }

    readonly property color ink: Theme.ink
    readonly property color muted: Theme.muted
    readonly property color line: Theme.line
    readonly property color panel: Theme.panel
    readonly property color canvas: Theme.canvas
    readonly property color surface: Theme.surface
    readonly property color surfaceAlt: Theme.surfaceAlt
    readonly property color rowAlt: Theme.rowAlt
    readonly property color freeSurface: Theme.buttonSurface
    readonly property color headerColor: Theme.headerSurface
    readonly property color teal: Theme.info
    readonly property color amber: Theme.warning
    readonly property color red: Theme.danger
    readonly property color green: Theme.success

    palette.window: canvas
    palette.windowText: ink
    palette.base: panel
    palette.text: ink
    palette.button: Theme.buttonSurface
    palette.buttonText: ink
    palette.highlight: Theme.selection
    palette.highlightedText: Theme.selectionText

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
        if (status === "swap-used") return "#c94c4c"
        if (status === "swap-free") return Theme.darkMode ? "#4b3a43" : "#ead8df"
        if (status === "reserved") return "#9aa5ad"
        return freeSurface
    }

    function applicationGlyph(id) {
        if (id === "file-manager") return "\uE8B7"
        if (id === "calculator") return "\uE8EF"
        if (id === "cpu-control") return "\uE950"
        if (id === "disk-scheduler") return "\uEDA2"
        return "\uE71D"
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

    background: Item {
        WindowBackdrop {
            id: backdrop
            anchors.fill: parent
            anchors.margins: -Theme.blurMargin
        }
    }

    header: ToolBar {
        id: mainHeader
        height: 58
        background: Item {
            GlassSurface {
                id: headerGlass
                anchors.fill: parent
                sourceItem: backdrop
                glassEnabled: Theme.glassEnabled
                solidColor: Theme.headerSurface
                tintColor: Theme.darkMode ? Theme.headerSurface : "#ffffff"
                tintOpacity: Theme.darkMode ? 0.62 : 0.70
                cornerRadius: 0
                borderWidth: 0
                onGlassEnabledChanged: console.log("APP_HEADER_GLASS active=" + effectActive
                                                    + " loaded=" + effectLoaded + " reason=" + fallbackReason)
            }
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 1
                color: Theme.line
            }
        }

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
                color: Theme.ink
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontTitle
                font.bold: true
            }
            Label {
                text: qsTr("内容六")
                color: Theme.muted
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontBody
            }
            Item { Layout.fillWidth: true }
            Label { text: qsTr("系统时钟"); color: Theme.muted; font.pixelSize: Theme.fontCaption }
            Label {
                objectName: "systemClock"
                text: kernel.systemTime
                color: Theme.ink
                font.family: Theme.fontFamily
                font.bold: true
                font.pixelSize: Theme.fontWindowTitle
            }
            Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 24; color: Theme.line }

            RowLayout {
                spacing: 7
                Switch {
                    id: autoSwitch
                    text: ""
                    checked: kernel.autoArrival
                    Layout.preferredWidth: 48
                    Layout.preferredHeight: 28
                    onToggled: kernel.autoArrival = checked
                }
                Label {
                    text: kernel.autoArrival ? qsTr("自动到达：开") : qsTr("自动到达：关")
                    color: kernel.autoArrival ? Theme.success : Theme.muted
                    font.pixelSize: Theme.fontCaption
                }
            }

            Label { text: qsTr("缩放"); color: Theme.muted; font.pixelSize: Theme.fontCaption }
            ToolbarButton {
                text: "−"
                Layout.preferredWidth: 30
                Layout.preferredHeight: 30
                ToolTip.visible: hovered
                ToolTip.text: qsTr("缩小主界面")
                onClicked: window.zoomFactor = Math.max(0.85, Number((window.zoomFactor - 0.05).toFixed(2)))
            }
            Label {
                text: Math.round(window.zoomFactor * 100) + "%"
                color: Theme.ink
                font.family: Theme.fontFamily
                horizontalAlignment: Text.AlignHCenter
                Layout.preferredWidth: 44
            }
            ToolbarButton {
                text: "+"
                Layout.preferredWidth: 30
                Layout.preferredHeight: 30
                ToolTip.visible: hovered
                ToolTip.text: qsTr("放大主界面")
                onClicked: window.zoomFactor = Math.min(1.2, Number((window.zoomFactor + 0.05).toFixed(2)))
            }

            ToolbarButton {
                objectName: "themeToggle"
                text: Theme.darkMode ? qsTr("浅色") : qsTr("深色")
                glyph: Theme.darkMode ? "\uE706" : "\uE708"
                Layout.preferredWidth: 76
                Layout.preferredHeight: 34
                onClicked: Theme.darkMode = !Theme.darkMode
            }
            ToolbarButton {
                id: appearanceButton
                objectName: "mainAppearance"
                text: qsTr("效果")
                glyph: "\uE790"
                onClicked: appearanceMenu.popup(appearanceButton, 0, appearanceButton.height)
            }

            Button {
                objectName: "startPause"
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
    Rectangle {
        anchors.fill: parent
        color: Theme.canvas
    }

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
            scale: window.zoomFactor * (0.985 + window.workspaceRevealProgress * 0.015)
            opacity: 0.92 + window.workspaceRevealProgress * 0.08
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
                    { label: qsTr("当前调度"), value: kernel.currentProcessId === 0 ? qsTr("P0 闲逛") : "P" + kernel.currentProcessId },
                    { label: qsTr("本步执行"), value: kernel.lastExecution.pid === undefined ? "-" : "P" + kernel.lastExecution.pid + " · " + kernel.lastExecution.instruction },
                    { label: qsTr("当前时间片"), value: kernel.quantumRemaining },
                    { label: qsTr("内存占用"), value: kernel.memoryUsed + " / 512 B" },
                    { label: qsTr("磁盘空闲"), value: kernel.diskFree + " blocks" }
                ]
                delegate: StatTile {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.minimumHeight: overview.height
                    Layout.preferredHeight: overview.height
                    Layout.maximumHeight: overview.height
                    label: modelData.label
                    value: modelData.value
                    accentColor: Theme.accent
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
            SectionHeader {
                Layout.preferredWidth: 64
                Layout.fillHeight: true
                title: qsTr("应用")
            }
            Repeater {
                model: kernel.applicationRows
                delegate: Button {
                    required property var modelData
                    objectName: "app-" + modelData.id
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Accessible.name: modelData.title + (modelData.open ? qsTr("，已打开") : "")
                    hoverEnabled: true
                    scale: down ? 0.98 : hovered ? 1.005 : 1
                    Behavior on scale {
                        NumberAnimation { duration: Theme.reduceMotion ? 0 : Theme.durationFast; easing.type: Theme.easeStandard }
                    }
                    onClicked: window.launchApplication(modelData.id)

                    background: AppCard {
                        id: appCard
                        padding: 9
                        color: parent.hovered ? Theme.selection : Theme.panel
                        border.color: parent.visualFocus ? Theme.focusRing : Theme.line
                        border.width: parent.visualFocus ? 2 : 1
                        Behavior on color {
                            ColorAnimation {
                                duration: Theme.reduceMotion ? 0 : Theme.durationFast
                                easing.type: Theme.easeStandard
                            }
                        }
                    }

                    contentItem: RowLayout {
                        spacing: 10
                        Text {
                            text: window.applicationGlyph(modelData.id)
                            font.family: "Segoe Fluent Icons"
                            font.pixelSize: 19
                            color: Theme.accent
                        }
                        ColumnLayout {
                            spacing: 1
                            Label {
                                text: modelData.title
                                color: Theme.ink
                                font.bold: true
                                font.pixelSize: Theme.fontBody
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                            Label {
                                text: modelData.open ? qsTr("运行中") : qsTr("打开应用")
                                color: modelData.open ? Theme.success : Theme.muted
                                font.pixelSize: Theme.fontCaption
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }
                        Item { Layout.fillWidth: true }
                        StatusBadge {
                            visible: modelData.open
                            text: qsTr("已打开")
                            tone: "success"
                        }
                    }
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

                AppCard {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    padding: Theme.spacing12
                    color: "transparent"
                    border.width: 0

                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 8
                        SectionHeader {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            title: qsTr("用户命令接口")
                            trailing: qsTr("SHELL")
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 36
                            TextField {
                                id: commandInput
                                Layout.fillWidth: true
                                placeholderText: qsTr("输入命令，例如 run \\bin\\ini.e")
                                placeholderTextColor: Theme.muted
                                selectByMouse: true
                                onAccepted: window.executeCommand()
                            }
                            Button { text: qsTr("执行"); Layout.preferredWidth: 68; onClicked: window.executeCommand() }
                        }
                        Label { text: qsTr("系统日志"); color: ink; font.bold: true; Layout.preferredHeight: 24; topPadding: 6 }
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            color: Theme.surfaceAlt
                            border.color: Theme.line
                            border.width: 1
                            radius: 4
                            ScrollView {
                                anchors.fill: parent
                                anchors.margins: 8
                                clip: true
                                Text {
                                    width: parent.width
                                    text: kernel.logRows.join("\n")
                                    color: Theme.ink
                                    font.family: Theme.numericFontFamily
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

            Rectangle {
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                Layout.topMargin: 4
                Layout.bottomMargin: 4
                color: Theme.line
                opacity: 0.8
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumWidth: 300
                Layout.preferredWidth: 1
                spacing: 12

                AppCard {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 250
                    Layout.preferredHeight: 1.15
                    padding: Theme.spacing12
                    color: "transparent"
                    border.width: 0

                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 8
                        SectionHeader {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            title: qsTr("进程管理 / CPU")
                        }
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
                                    text: kernel.lastExecution.pid > 0 ? "P" + kernel.lastExecution.pid + " · x=" + kernel.lastExecution.x : "-"
                                    color: ink
                                }
                                Label { text: qsTr("本步 PSW 中断"); color: muted }
                                Label {
                                    text: [kernel.lastInterrupts & 1 ? qsTr("结束") : "",
                                           kernel.lastInterrupts & 2 ? qsTr("时钟") : "",
                                           kernel.lastInterrupts & 4 ? qsTr("I/O") : ""].filter(Boolean).join(" · ") || "-"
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
                            Label { Layout.fillWidth: true; color: teal; font.pixelSize: 12; elide: Text.ElideRight; text: kernel.readyPids.length ? kernel.readyPids.join(" · ") : qsTr("空") }
                            Label { text: qsTr("阻塞队列"); color: muted; font.pixelSize: 12 }
                            Label { Layout.fillWidth: true; color: amber; font.pixelSize: 12; elide: Text.ElideRight; text: kernel.blockedPids.length ? kernel.blockedPids.join(" · ") : qsTr("空") }
                        }
                        Label { text: qsTr("PCB %1 / 10").arg(kernel.activeProcessCount); color: ink; font.bold: true; Layout.preferredHeight: 22 }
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
                                    id: processRow
                                    required property var modelData
                                    required property int index
                                    width: ListView.view.width
                                    height: 36
                                    color: processRow.index % 2 ? panel : rowAlt
                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 8
                                        spacing: 6
                                        Label { text: "P" + processRow.modelData.pid; color: ink; font.bold: true; Layout.preferredWidth: 28 }
                                        Label { text: processRow.modelData.state; color: window.stateColor(processRow.modelData.state); font.bold: true; Layout.preferredWidth: 62 }
                                        Label { text: processRow.modelData.program; color: muted; elide: Text.ElideMiddle; Layout.fillWidth: true }
                                        Label { text: "PC " + processRow.modelData.pc + "/" + processRow.modelData.total; color: muted; Layout.preferredWidth: 66 }
                                        Label { text: "x=" + processRow.modelData.x; color: ink; Layout.preferredWidth: 34 }
                                    }
                                }
                            }
                        }
                    }
                }

                AppCard {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 170
                    Layout.preferredHeight: 0.85
                    padding: Theme.spacing12
                    color: "transparent"
                    border.width: 0

                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 8
                        SectionHeader {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            title: qsTr("动态分区内存")
                        }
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
                                        id: memoryCell
                                        required property var modelData
                                        width: Math.max(2, parent.width * memoryCell.modelData.size / 512)
                                        height: parent.height
                                        color: memoryCell.modelData.free ? freeSurface : teal
                                        border.color: "white"
                                        Label { anchors.centerIn: parent; text: memoryCell.modelData.free ? "" : "P" + memoryCell.modelData.pid; color: "white"; font.pixelSize: 10; visible: width > 26 }
                                    }
                                 }
                             }
                         }
                         RowLayout {
                             Layout.fillWidth: true
                             Layout.preferredHeight: 24
                             Label { text: qsTr("待装入"); color: muted; font.pixelSize: 11; Layout.preferredWidth: 54 }
                             Label { Layout.fillWidth: true; color: kernel.memoryWaiters.length ? amber : muted; font.pixelSize: 11; elide: Text.ElideRight; text: kernel.memoryWaiters.length ? kernel.memoryWaiters.join(" · ") : qsTr("空") }
                         }
                         ListView {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            model: kernel.memoryRows
                            delegate: RowLayout {
                                id: memoryRow
                                required property var modelData
                                width: ListView.view.width
                                height: 26
                                Label { text: memoryRow.modelData.free ? qsTr("空闲") : "P" + memoryRow.modelData.pid; color: memoryRow.modelData.free ? muted : teal; font.bold: true; Layout.preferredWidth: 54 }
                                Label { text: memoryRow.modelData.start + " - " + (memoryRow.modelData.start + memoryRow.modelData.size - 1); color: ink; Layout.fillWidth: true }
                                Label { text: memoryRow.modelData.size + " B"; color: muted; Layout.preferredWidth: 55 }
                            }
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                Layout.topMargin: 4
                Layout.bottomMargin: 4
                color: Theme.line
                opacity: 0.8
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumWidth: 300
                Layout.preferredWidth: 1
                spacing: 12

                AppCard {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 300
                    Layout.preferredHeight: 1.35
                    padding: Theme.spacing12
                    color: "transparent"
                    border.width: 0

                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 7
                        SectionHeader {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            title: qsTr("文件管理 / 磁盘")
                        }
                        SectionHeader {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 20
                            title: qsTr("目录结构")
                            titlePixelSize: Theme.fontCaption
                        }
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
                                    id: directoryRow
                                    required property var modelData
                                    width: ListView.view.width
                                    height: 26
                                    spacing: 6
                                    Label { text: directoryRow.modelData.kind; color: directoryRow.modelData.kind === "DIR" ? teal : (directoryRow.modelData.kind === "EXE" ? amber : muted); font.bold: true; Layout.preferredWidth: 38 }
                                    Label { text: directoryRow.modelData.path; color: ink; elide: Text.ElideMiddle; Layout.fillWidth: true }
                                    Label { text: directoryRow.modelData.blocks + " blk"; color: muted; Layout.preferredWidth: 48 }
                                }
                            }
                        }
                        SectionHeader {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 20
                            title: qsTr("磁盘块使用情况")
                            titlePixelSize: Theme.fontCaption
                        }
                        ScrollView {
                            id: diskScroll
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.minimumHeight: 120
                            clip: true
                            Grid {
                                id: diskGrid
                                width: diskScroll.width
                                columns: 16
                                rowSpacing: 3
                                columnSpacing: 3
                                Repeater {
                                    model: kernel.diskRows
                                    delegate: Rectangle {
                                        id: diskCell
                                        required property var modelData
                                        width: Math.max(9, Math.min(15, (diskGrid.width - 45) / 16))
                                        height: width
                                        radius: 2
                                        color: window.diskColor(diskCell.modelData.status)
                                        border.color: diskCell.modelData.status === "free" || diskCell.modelData.status === "swap-free" ? line : panel
                                        ToolTip.visible: tileMouse.containsMouse
                                        ToolTip.text: qsTr("块 %1: %2 %3").arg(diskCell.modelData.block).arg(diskCell.modelData.status).arg(diskCell.modelData.owner)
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
                            Label { text: qsTr("交换"); color: red; font.pixelSize: 10 }
                            Label { text: qsTr("空闲"); color: muted; font.pixelSize: 10 }
                        }
                    }
                }

                AppCard {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 160
                    Layout.preferredHeight: 0.65
                    padding: Theme.spacing12
                    color: "transparent"
                    border.width: 0

                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 7
                        SectionHeader {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            title: qsTr("设备管理 / 阻塞队列")
                            trailing: qsTr("A×2  B×3  C×3")
                            trailingColor: Theme.muted
                        }
                        ListView {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            model: kernel.deviceRows
                            delegate: Rectangle {
                                id: deviceRow
                                required property var modelData
                                required property int index
                                width: ListView.view.width
                                height: 32
                                color: deviceRow.index % 2 ? panel : rowAlt
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    spacing: 6
                                    Label { text: deviceRow.modelData.type + deviceRow.modelData.number; color: teal; font.bold: true; Layout.preferredWidth: 38 }
                                    Label { text: deviceRow.modelData.busy ? qsTr("占用 P") + deviceRow.modelData.pid : qsTr("空闲"); color: deviceRow.modelData.busy ? red : green; Layout.preferredWidth: 70 }
                                    Label { text: deviceRow.modelData.busy ? deviceRow.modelData.remaining + qsTr(" tick") : ""; color: muted; Layout.preferredWidth: 55 }
                                    Label { text: deviceRow.modelData.waiting.length > 0 ? qsTr("等待：") + deviceRow.modelData.waiting : ""; color: amber; elide: Text.ElideRight; Layout.fillWidth: true }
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

    Menu {
        id: appearanceMenu
        objectName: "mainAppearanceMenu"
        enter: PanelEnter {}
        exit: PanelExit {}
        MenuItem {
            objectName: "mainGlassOption"
            text: qsTr("玻璃效果")
            checkable: true
            checked: Theme.glassEnabled
            onTriggered: Theme.glassEnabled = !Theme.glassEnabled
        }
        MenuItem {
            objectName: "mainMotionOption"
            text: qsTr("减少动态效果")
            checkable: true
            checked: Theme.reduceMotion
            onTriggered: Theme.reduceMotion = !Theme.reduceMotion
        }
    }

    FileManagerWindow {
        id: fileManagerWindow
        bridge: window.bridge
    }

    CalculatorWindow {
        id: calculatorWindow
        bridge: window.bridge
    }

    CpuControlWindow {
        id: cpuWindow
        bridge: window.bridge
    }

    DiskSchedulerWindow {
        id: diskWindow
        bridge: window.bridge
    }

    CaptureProbe {
        target: mainHeader
        fileName: "edge-main-header.png"
        active: window.visible
    }

    component PanelEnter: Transition {
        ParallelAnimation {
            SpringAnimation {
                property: "scale"
                from: Theme.reduceMotion ? 1 : 0.96
                to: 1
                spring: Theme.reduceMotion ? 0 : Theme.springSpring
                damping: Theme.springDamping
                epsilon: Theme.springEpsilon
            }
            NumberAnimation {
                property: "opacity"
                from: Theme.reduceMotion ? 1 : 0
                to: 1
                duration: Theme.reduceMotion ? 0 : Theme.durationNormal
                easing.type: Theme.easeStandard
            }
        }
    }

    component PanelExit: Transition {
        ParallelAnimation {
            NumberAnimation {
                property: "scale"
                to: Theme.reduceMotion ? 1 : 0.98
                duration: Theme.reduceMotion ? 0 : Theme.durationSlow
                easing.type: Theme.easeExit
            }
            NumberAnimation {
                property: "opacity"
                to: 0
                duration: Theme.reduceMotion ? 0 : Theme.durationNormal
                easing.type: Theme.easeExit
            }
        }
    }

    NumberAnimation {
        id: workspaceRevealAnimation
        target: window
        property: "workspaceRevealProgress"
        to: 1
        duration: Theme.durationPanel
        easing.type: Theme.easeBack
    }
}
