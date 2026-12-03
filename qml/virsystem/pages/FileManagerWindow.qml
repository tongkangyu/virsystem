import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import QtQuick.Controls.FluentWinUI3
import QtQuick.Effects

// 文件管理器试水：保留 bridge 文件操作和窗口生命周期，只替换表现层。
ApplicationWindow {
    id: fileManager

    property QtObject bridge
    property string currentPath: "\\"
    property var rows: []
    property var rootDirs: []
    property string selectedPath: ""
    property var selectedEntry: null
    property string searchText: ""
    property int dialogOpenSerial: 0
    property string statusMessage: ""
    property bool statusError: false
    readonly property bool glassProbeMode: Qt.application.arguments.indexOf("--glass-probe") >= 0
    readonly property bool motionProbeMode: Qt.application.arguments.indexOf("--motion-probe") >= 0
    readonly property string captureDir: {
        for (var i = 0; i < Qt.application.arguments.length; ++i) {
            var arg = String(Qt.application.arguments[i])
            if (arg.indexOf("--capture-dir=") === 0)
                return arg.substring("--capture-dir=".length)
        }
        return ""
    }
    readonly property var visibleRows: rows.filter(function(row) {
        return !searchText || String(row.name).toLowerCase().indexOf(searchText.toLowerCase()) >= 0
    })

    width: 1040
    height: 700
    minimumWidth: 900
    minimumHeight: 580
    visible: false
    title: qsTr("文件管理器")
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.Window
    font.family: Theme.fontFamily
    font.pixelSize: 13

    palette.window: Theme.canvas
    palette.windowText: Theme.ink
    palette.text: Theme.ink
    palette.buttonText: Theme.ink
    palette.button: Theme.buttonSurface
    palette.base: Theme.fileList
    palette.placeholderText: Theme.muted
    palette.highlight: Theme.selection
    palette.accent: Theme.accent
    palette.highlightedText: Theme.selectionText

    Component.onCompleted: {
        titleGlass.refresh()
        if (glassProbeMode)
            console.log("GLASS_PROBE_READY")
    }
    onVisibleChanged: {
        console.log("FM_VISIBLE=" + visible + " titleGlass=" + titleGlass.effectActive
                    + " loaded=" + titleGlass.effectLoaded)
        if (visible) {
            titleGlass.refresh()
            if (createDialog.opened) {
                dialogGlass.clearGeometryLock()
                dialogGlass.invalidateGeometry()
                dialogGlass.refresh()
            }
        } else {
            dialogGlass.clearGeometryLock()
        }
    }

    function showWindow() {
        var wasVisible = visible
        currentPath = "\\"
        searchText = ""
        refresh()
        rootDirs = bridge ? bridge.listDirectory("\\").filter(function(entry) {
            return entry.directory
        }) : []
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
            bridge.closeApplication("file-manager")
        visible = false
    }

    function reportResult(result, succeeded) {
        var success = result.indexOf("Deleted:") === 0
            || result.indexOf("Directory removed:") === 0
            || result.indexOf("Readonly attribute updated:") === 0
        statusMessage = result
        statusError = !(succeeded === undefined ? success : succeeded)
        statusTimer.restart()
    }

    function refresh() {
        rows = bridge ? bridge.listDirectory(currentPath) : []
        if (currentPath === "\\")
            rootDirs = rows.filter(function(entry) { return entry.directory })
        var stillPresent = rows.some(function(entry) { return entry.path === selectedPath })
        if (!stillPresent) {
            selectedPath = rows.length ? rows[0].path : ""
            selectedEntry = rows.length ? rows[0] : null
        }
    }

    function navigateTo(path) {
        currentPath = path
        searchText = ""
        refresh()
    }

    function goUp() {
        if (currentPath === "\\")
            return
        var clean = currentPath
        if (clean.endsWith("\\"))
            clean = clean.slice(0, -1)
        var index = clean.lastIndexOf("\\")
        navigateTo(index <= 0 ? "\\" : clean.slice(0, index))
    }

    function openEntry(entry) {
        if (!entry)
            return
        if (entry.directory) {
            navigateTo(entry.path)
        } else if (entry.kind === "EXE") {
            bridge.executeCommand("run " + entry.path)
        } else {
            viewer.openFor(entry)
        }
    }

    function commitCreate() {
        var name = nameField.text.trim()
        if (!bridge || name.length === 0)
            return
        var path = currentPath + (currentPath === "\\" ? "" : "\\") + name
        bridge.executeCommand((createDialog.directory ? "mkdir " : "create ") + path
                              + (createDialog.directory ? "" : " " + contentField.text))
        console.log("FM_CREATE directory=" + createDialog.directory + " path=" + path)
        createDialog.close()
    }

    function popupHasFocus() {
        var item = fileManager.activeFocusItem
        while (item) {
            if (item === createDialog.contentItem)
                return true
            item = item.parent
        }
        return false
    }

    function tryDialogFocus() {
        if (!createDialog.opened || !createDialog.focusPending
                || createDialog.sessionSerial !== dialogOpenSerial
                || !fileManager.visible)
            return
        if (!fileManager.active)
            return

        if (popupHasFocus()) {
            if (nameField.activeFocus) {
                nameField.selectAll()
                createDialog.focusPending = false
                console.log("FM_NAME_FOCUS=true serial=" + dialogOpenSerial + " existing=true")
                return
            }
            if (contentField.activeFocus) {
                createDialog.focusPending = false
                console.log("FM_NAME_FOCUS=content serial=" + dialogOpenSerial)
                return
            }
        }

        if (createDialog.focusAttempts >= 5) {
            createDialog.focusPending = false
            console.log("FM_NAME_FOCUS=false serial=" + dialogOpenSerial)
            return
        }
        ++createDialog.focusAttempts
        nameField.forceActiveFocus()
        nameField.selectAll()
        if (nameField.activeFocus) {
            createDialog.focusPending = false
            console.log("FM_NAME_FOCUS=true serial=" + dialogOpenSerial)
        } else {
            Qt.callLater(tryDialogFocus)
        }
    }

    onClosing: if (bridge) bridge.closeApplication("file-manager")

    Timer {
        id: statusTimer
        interval: 6000
        onTriggered: fileManager.statusMessage = ""
    }

    Connections {
        target: fileManager.bridge
        function onStateChanged() {
            if (fileManager.visible)
                fileManager.refresh()
        }
    }

    Connections {
        target: fileManager
        function onActiveChanged() {
            if (fileManager.active)
                fileManager.tryDialogFocus()
        }
    }

    Connections {
        target: Theme
        function onDarkModeChanged() {
            console.log("FM_THEME_DARK=" + Theme.darkMode)
            titleGlass.refresh()
            dialogGlass.refresh()
        }
        function onGlassEnabledChanged() {
            if (Theme.glassEnabled && createDialog.opened && createDialog.samplingEnabled) {
                dialogGlass.clearGeometryLock()
                dialogGlass.invalidateGeometry()
                dialogGlass.refresh()
            }
        }
        function onReduceMotionChanged() {
            if (Theme.reduceMotion) {
                createDialog.scale = 1
                createDialog.opacity = 1
                operationDialog.scale = 1
                operationDialog.opacity = 1
                deleteDialog.scale = 1
                deleteDialog.opacity = 1
                viewer.scale = 1
                viewer.opacity = 1
                propertyDialog.scale = 1
                propertyDialog.opacity = 1
            }
        }
    }

    component FluentIcon: Text {
        font.family: "Segoe Fluent Icons"
        font.pixelSize: 16
        color: Theme.ink
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }

    component NavigationEntry: AbstractButton {
        id: entry
        property string glyph: "\uE8B7"
        property bool current: false
        implicitHeight: 36
        hoverEnabled: true
        background: Rectangle {
            radius: Theme.radiusSmall
            color: entry.current ? "#0a000000" : entry.hovered ? "#06000000" : "transparent"
            scale: entry.down ? 0.98 : entry.hovered ? 1.01 : 1
            opacity: entry.enabled ? 1 : 0.55
            Behavior on scale {
                NumberAnimation { duration: Theme.reduceMotion ? 0 : Theme.durationFast; easing.type: Theme.easeStandard }
            }
            Behavior on opacity {
                NumberAnimation { duration: Theme.reduceMotion ? 0 : Theme.durationFast; easing.type: Theme.easeStandard }
            }
            Behavior on color {
                ColorAnimation { duration: Theme.reduceMotion ? 0 : Theme.durationFast }
            }
            Rectangle {
                x: 0
                width: 3
                height: 16
                anchors.verticalCenter: parent.verticalCenter
                radius: 2
                color: Theme.accent
                visible: entry.current
            }
            border.width: entry.visualFocus ? 2 : 0
            border.color: Theme.focusRing
        }
        contentItem: RowLayout {
            spacing: 12
            FluentIcon { text: entry.glyph; color: entry.current ? Theme.accent : Theme.muted; Layout.preferredWidth: 18 }
            Label { text: entry.text; color: entry.enabled ? Theme.ink : Theme.muted; Layout.fillWidth: true }
        }
        leftPadding: 14
        rightPadding: 12
        Accessible.name: text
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

    WindowFrame {
        id: frame
        anchors.fill: parent
        surfaceColor: Theme.canvas
        borderColor: Theme.darkMode ? "#55ffffff" : "#26000000"
        rounded: fileManager.visibility !== Window.Maximized

    WindowBackdrop {
        id: backdrop
        anchors.fill: parent
        anchors.margins: -Theme.blurMargin
        z: -1
    }

    Item {
        id: windowContent
        anchors.fill: parent

        // 静态工作面：真实模糊只保留在标题栏和新建弹窗。
        Rectangle {
            anchors.fill: parent
            radius: fileManager.visibility === Window.Maximized ? 0 : Theme.radius
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.windowGradientTop }
                GradientStop { position: 0.25; color: Theme.canvas }
                GradientStop { position: 1.0; color: Theme.windowGradientBottom }
            }
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            AppTitleBar {
                id: titleBar
                Layout.fillWidth: true
                window: fileManager
                backdrop: backdrop
                title: qsTr("文件管理器")
                glyph: "\uE8B7"
                glassLogName: "file-manager"
                onCloseRequested: fileManager.closeWindow()
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 54
                Layout.leftMargin: 14
                Layout.rightMargin: 18
                spacing: 6

                ToolButton {
                    text: "\uE74A"
                    font.family: "Segoe Fluent Icons"
                    flat: true
                    enabled: fileManager.currentPath !== "\\"
                    Accessible.name: qsTr("上级")
                    onClicked: fileManager.goUp()
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34
                    radius: Theme.radiusSmall
                    color: Theme.darkMode ? "#0affffff" : "#9effffff"
                    border.color: Theme.line
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 11
                        FluentIcon { text: "\uE8B7"; color: "#a87b22"; font.pixelSize: 14 }
                        Label { text: qsTr("磁盘"); color: Theme.secondary; font.pixelSize: 12 }
                        FluentIcon { text: "\uE76C"; color: Theme.muted; font.pixelSize: 9 }
                        Label { text: fileManager.currentPath === "\\" ? qsTr("根目录") : fileManager.currentPath.substring(1); color: Theme.ink; font.pixelSize: 12; elide: Text.ElideMiddle; Layout.fillWidth: true }
                    }
                }

                TextField {
                    id: searchField
                    Layout.preferredWidth: 232
                    Layout.preferredHeight: 34
                    placeholderText: qsTr("搜索此文件夹")
                    leftPadding: 34
                    font.pixelSize: 12
                    color: Theme.ink
                    placeholderTextColor: Theme.muted
                    text: fileManager.searchText
                    onTextChanged: fileManager.searchText = text
                    FluentIcon { x: 12; anchors.verticalCenter: parent.verticalCenter; text: "\uE721"; font.pixelSize: 13; color: Theme.muted }
                    Accessible.name: qsTr("搜索此文件夹")
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 52
                Layout.leftMargin: 16
                Layout.rightMargin: 16
                spacing: 4
                ToolbarButton { objectName: "newFile"; text: qsTr("新建"); glyph: "\uE710"; onClicked: createDialog.openFor(false) }
                ToolbarButton { objectName: "newFolder"; text: qsTr("新建目录"); glyph: "\uE8B7"; onClicked: createDialog.openFor(true) }
                Item { Layout.fillWidth: true }
                ToolbarButton {
                    id: effectsButton
                    objectName: "appearance"
                    text: qsTr("外观")
                    glyph: "\uE790"
                    onClicked: effectsMenu.popup(effectsButton, effectsButton.width - effectsMenu.width, effectsButton.height)
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                ColumnLayout {
                    Layout.preferredWidth: 204
                    Layout.minimumWidth: 204
                    Layout.maximumWidth: 204
                    Layout.fillHeight: true
                    Layout.leftMargin: 10
                    Layout.rightMargin: 10
                    spacing: 3
                    NavigationEntry { text: qsTr("主页"); glyph: "\uE80F"; current: fileManager.currentPath === "\\"; Layout.fillWidth: true; onClicked: fileManager.navigateTo("\\") }
                    NavigationEntry { text: qsTr("磁盘"); glyph: "\uEDA2"; Layout.fillWidth: true; enabled: false }
                    Rectangle { Layout.fillWidth: true; Layout.topMargin: 11; Layout.bottomMargin: 12; Layout.preferredHeight: 1; color: Theme.line }
                    Label { text: qsTr("目录"); color: Theme.secondary; font.pixelSize: 11; leftPadding: 14; Layout.bottomMargin: 7 }
                    Repeater {
                        model: fileManager.rootDirs
                        delegate: NavigationEntry {
                            required property var modelData
                            text: modelData.name
                            current: fileManager.currentPath === modelData.path
                            Layout.fillWidth: true
                            onClicked: fileManager.navigateTo(modelData.path)
                        }
                    }
                    Item { Layout.fillHeight: true }
                    RowLayout {
                        Layout.leftMargin: 14
                        Layout.bottomMargin: 18
                        spacing: 8
                        StatusBadge {
                            text: qsTr("FAT 文件系统")
                            tone: "info"
                        }
                    }
                }

                Rectangle {
                    id: fileSurface
                    Layout.fillWidth: true
                    Layout.minimumWidth: 400
                    Layout.fillHeight: true
                    color: Theme.fileList
                    topLeftRadius: 7
                    bottomRightRadius: fileManager.visibility === Window.Maximized ? 0 : Theme.radius
                    border.color: Theme.line

                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 0

                        SectionHeader {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 72
                            Layout.leftMargin: 28
                            Layout.rightMargin: 28
                            title: fileManager.currentPath === "\\" ? qsTr("根目录") : fileManager.currentPath.substring(1)
                            titlePixelSize: 23
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 34
                            Layout.leftMargin: 28
                            Layout.rightMargin: 28
                            spacing: 14
                            Label { text: qsTr("名称"); color: Theme.secondary; font.pixelSize: 12; Layout.fillWidth: true }
                            Label { text: qsTr("类型"); color: Theme.secondary; font.pixelSize: 12; Layout.preferredWidth: 124 }
                            Label { text: qsTr("大小"); color: Theme.secondary; font.pixelSize: 12; Layout.preferredWidth: 66 }
                        }
                        Rectangle { Layout.fillWidth: true; Layout.leftMargin: 24; Layout.rightMargin: 24; Layout.preferredHeight: 1; color: Theme.line }

                        ListView {
                            id: fileList
                            objectName: "fileList"
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.margins: 16
                            clip: true
                            spacing: 3
                            model: fileManager.visibleRows
                            ScrollBar.vertical: ScrollBar {}

                            MouseArea {
                                anchors.fill: parent
                                z: -1 // 只接空白处右键；行内的右键由 delegate 处理。
                                acceptedButtons: Qt.RightButton
                                onClicked: blankMenu.popup()
                            }

                            delegate: ItemDelegate {
                                id: fileRow
                                required property var modelData
                                required property int index
                                width: fileList.width
                                height: 43
                                padding: 12
                                background: Rectangle {
                                    radius: Theme.radiusSmall
                                    color: fileManager.selectedPath === fileRow.modelData.path ? Theme.selection
                                           : fileRow.hovered ? Theme.surfaceAlt : "transparent"
                                    border.width: fileRow.visualFocus ? 2 : 0
                                    border.color: Theme.focusRing
                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 3
                                        height: 16
                                        radius: 2
                                        color: Theme.accent
                                        visible: Theme.darkMode && fileManager.selectedPath === fileRow.modelData.path
                                    }
                                }
                                contentItem: RowLayout {
                                    spacing: 14
                                    FluentIcon {
                                        text: fileRow.modelData.directory ? "\uE8B7" : "\uE8A5"
                                        color: fileRow.modelData.directory ? Theme.accent : Theme.muted
                                        font.pixelSize: 21
                                        Layout.preferredWidth: 24
                                    }
                                    Label {
                                        text: fileRow.modelData.name
                                        color: fileManager.selectedPath === fileRow.modelData.path ? Theme.selectionText : Theme.ink
                                        Layout.fillWidth: true
                                        elide: Text.ElideMiddle
                                    }
                                    Label {
                                        text: fileRow.modelData.directory ? qsTr("文件夹")
                                              : fileRow.modelData.kind === "EXE" ? qsTr("可执行文件") : qsTr("文本文件")
                                        color: Theme.secondary
                                        font.pixelSize: 12
                                        Layout.preferredWidth: 124
                                    }
                                    Label {
                                        text: fileRow.modelData.directory ? qsTr("目录") : fileRow.modelData.size + " B"
                                        color: Theme.secondary
                                        font.pixelSize: 12
                                        Layout.preferredWidth: 66
                                    }
                                }
                                onClicked: {
                                    fileManager.selectedPath = modelData.path
                                    fileManager.selectedEntry = modelData
                                }
                                onDoubleClicked: fileManager.openEntry(modelData)
                                 onPressAndHold: entryMenu.openFor(modelData)
                                Accessible.name: modelData.name

                                MouseArea {
                                    anchors.fill: parent
                                    z: 2
                                    acceptedButtons: Qt.RightButton
                                     onClicked: entryMenu.openFor(fileRow.modelData)
                                }
                            }
                        }

                        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.line }
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 34
                            Layout.leftMargin: 20
                            Layout.rightMargin: 20
                            Label { text: qsTr("%1 个项目").arg(fileManager.visibleRows.length); color: Theme.secondary; font.pixelSize: 11 }
                            Label {
                                text: fileManager.selectedPath.length ? qsTr("已选择 1 个项目") : ""
                                color: Theme.secondary
                                font.pixelSize: 11
                                Layout.leftMargin: 18
                            }
                            Item { Layout.fillWidth: true }
                            Label {
                                text: fileManager.statusMessage
                                visible: text.length > 0
                                color: fileManager.statusError ? Theme.danger : Theme.success
                                font.pixelSize: 11
                                elide: Text.ElideMiddle
                                horizontalAlignment: Text.AlignRight
                                Layout.maximumWidth: 420
                            }
                            Label { text: fileManager.searchText.length ? qsTr("已筛选") : ""; color: Theme.secondary; font.pixelSize: 11 }
                        }
                    }
                }
            }
    }

    }

    }

    // WindowFrame owns the rounded mask and the animated reveal.

    readonly property alias titleGlass: titleBar

    Connections {
        target: titleGlass
        function onEffectActiveChanged() {
            console.log("FM_TITLE_GLASS active=" + titleGlass.effectActive
                        + " loaded=" + titleGlass.effectLoaded
                        + " reason=" + titleGlass.fallbackReason
                        + " refresh=" + titleGlass.refreshCount
                        + " source=" + titleGlass.sourceRect)
        }
    }

    Menu {
        id: effectsMenu
        objectName: "effectsMenu"
        popupType: Popup.Item
        enter: PanelEnter {}
        onClosed: fileManager.contentItem.forceActiveFocus()
        MenuItem {
            objectName: "glassOption"
            text: qsTr("玻璃效果")
            checkable: true
            checked: Theme.glassEnabled
            onTriggered: {
                Theme.glassEnabled = !Theme.glassEnabled
                console.log("FM_GLASS=" + Theme.glassEnabled)
            }
        }
        MenuItem {
            objectName: "motionOption"
            text: qsTr("减少动态效果")
            checkable: true
            checked: Theme.reduceMotion
            onTriggered: {
                Theme.reduceMotion = !Theme.reduceMotion
                console.log("FM_REDUCE_MOTION=" + Theme.reduceMotion)
            }
        }
    }

    Menu {
        id: blankMenu
        MenuItem { text: qsTr("新建文件"); onTriggered: createDialog.openFor(false) }
        MenuItem { text: qsTr("新建目录"); onTriggered: createDialog.openFor(true) }
    }

    Menu {
        id: entryMenu
        property var target: null
        readonly property int copyIndex: 4 // 插在分隔线与「移动」之间。
        property MenuItem copyItem: MenuItem {
            text: qsTr("复制")
            onTriggered: operationDialog.openFor("copy", entryMenu.target.path)
        }
        function openFor(entry) {
            fileManager.selectedPath = entry.path
            fileManager.selectedEntry = entry
            target = entry
            // Fluent 的菜单列表会为隐藏项保留一整行。
            const containsCopy = itemAt(copyIndex) === copyItem
            if (entry.directory && containsCopy)
                takeItem(copyIndex)
            else if (!entry.directory && !containsCopy)
                insertItem(copyIndex, copyItem)
            popup()
        }
        MenuItem { text: qsTr("打开 / 运行"); onTriggered: fileManager.openEntry(entryMenu.target) }
        MenuItem {
            text: qsTr("查看内容")
            enabled: entryMenu.target !== null
            onTriggered: viewer.openFor(entryMenu.target)
        }
        MenuItem { text: qsTr("属性"); enabled: entryMenu.target !== null; onTriggered: propertyDialog.openFor(entryMenu.target) }
        MenuSeparator { }
        MenuItem { text: qsTr("移动"); enabled: entryMenu.target !== null; onTriggered: operationDialog.openFor("move", entryMenu.target.path) }
        MenuItem {
            text: qsTr("删除")
            enabled: entryMenu.target !== null
            onTriggered: {
                deleteDialog.target = entryMenu.target
                deleteDialog.open()
            }
        }
        MenuItem {
            text: qsTr("设为只读")
            enabled: entryMenu.target !== null && !entryMenu.target.readOnly
            onTriggered: fileManager.reportResult(fileManager.bridge.executeCommand("readonly " + entryMenu.target.path + " on"))
        }
        MenuItem {
            text: qsTr("取消只读")
            enabled: entryMenu.target !== null && entryMenu.target.readOnly
            onTriggered: fileManager.reportResult(fileManager.bridge.executeCommand("readonly " + entryMenu.target.path + " off"))
        }
    }

    Dialog {
        id: deleteDialog
        objectName: "deleteDialog"
        property var target: null
        width: 380
        x: Math.max(12, Math.round((fileManager.width - width) / 2))
        y: Math.max(64, Math.round((fileManager.height - height) / 2))
        title: qsTr("删除")
        modal: true
        standardButtons: Dialog.Ok | Dialog.Cancel
        enter: PanelEnter {}
        exit: PanelExit {}
        contentItem: ColumnLayout {
            spacing: 8
            Label {
                text: deleteDialog.target ? qsTr("确定删除“%1”吗？").arg(deleteDialog.target.name) : ""
                color: Theme.ink
                font.bold: true
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }
            Label {
                text: deleteDialog.target && deleteDialog.target.kind === "DIR"
                      ? qsTr("目录必须为空才能删除。")
                      : qsTr("删除后无法恢复。")
                color: Theme.muted
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }
        }
        onAccepted: {
            if (!deleteDialog.target || !fileManager.bridge)
                return
            fileManager.reportResult(fileManager.bridge.executeCommand(
                (deleteDialog.target.kind === "DIR" ? "rmdir " : "delete ")
                + deleteDialog.target.path))
        }
    }

    Popup {
        id: createDialog
        objectName: "createDialog"
        property bool directory: false
        property bool samplingEnabled: false
        property int sessionSerial: 0
        property int closeSerial: -1
        property bool focusPending: false
        property int focusAttempts: 0
        parent: Overlay.overlay
        width: 456
        height: directory ? 320 : 438
        x: Math.round((parent.width - width) / 2)
        y: Math.round((parent.height - height) / 2)
        modal: true
        popupType: Popup.Item
        focus: true
        padding: 0
        topPadding: 0
        bottomPadding: 0
        leftPadding: 0
        rightPadding: 0
        closePolicy: Popup.CloseOnEscape

        function openFor(isDirectory) {
            ++fileManager.dialogOpenSerial
            sessionSerial = fileManager.dialogOpenSerial
            closeSerial = -1
            samplingEnabled = false
            focusPending = false
            focusAttempts = 0
            dialogGlass.clearGeometryLock()
            dialogGlass.invalidateGeometry()
            directory = isDirectory
            nameField.text = isDirectory ? "lab" : "new.t"
            contentField.text = ""
            open()
        }

        Overlay.modal: Rectangle { color: "#26000000" }

        background: Item {
            RectangularShadow {
                anchors.fill: parent
                offset: Qt.vector2d(0, 12)
                blur: 36
                spread: 0
                radius: 8
                color: "#30000000"
            }
            GlassSurface {
                id: dialogGlass
                anchors.fill: parent
                sourceItem: backdrop
                glassEnabled: Theme.glassEnabled && fileManager.visible && createDialog.samplingEnabled
                solidColor: Theme.dialogSurface
                tintColor: Theme.darkMode ? Theme.dialogSurface : "#ffffff"
                tintOpacity: Theme.darkMode ? 0.62 : 0.74
                saturation: Theme.darkMode ? -0.30 : -0.12
                 blurRadius: 32
                cornerRadius: 8
                onEffectActiveChanged: Qt.callLater(function() {
                    console.log("FM_DIALOG_GLASS active=" + dialogGlass.effectActive
                                + " loaded=" + dialogGlass.effectLoaded
                                + " reason=" + dialogGlass.fallbackReason
                                + " session=" + createDialog.sessionSerial)
                })
            }
            Rectangle {
                anchors.fill: parent
                radius: 8
                color: "transparent"
                border.color: Theme.line
            }
        }

        enter: PanelEnter {}
        exit: PanelExit {}
        onOpened: {
            if (sessionSerial !== fileManager.dialogOpenSerial)
                return
            samplingEnabled = true
            focusPending = true
            focusAttempts = 0
            dialogGlass.clearGeometryLock()
            dialogGlass.invalidateGeometry()
            dialogGlass.refresh()
            Qt.callLater(fileManager.tryDialogFocus)
            console.log("FM_DIALOG_OPENED directory=" + directory
                        + " focus=" + nameField.activeFocus
                        + " reduceMotion=" + Theme.reduceMotion
                        + " session=" + sessionSerial)
        }
        onAboutToHide: {
            closeSerial = sessionSerial
            dialogGlass.lockGeometry()
            console.log("FM_DIALOG_HIDING session=" + sessionSerial + " close=" + closeSerial)
        }
        onClosed: {
            if (closeSerial === sessionSerial && !visible && !opened) {
                samplingEnabled = false
                focusPending = false
                dialogGlass.clearGeometryLock()
                console.log("FM_DIALOG_CLOSED session=" + sessionSerial
                            + " active=" + dialogGlass.effectActive
                            + " loaded=" + dialogGlass.effectLoaded)
            } else {
                console.log("FM_DIALOG_CLOSED_STALE close=" + closeSerial
                            + " session=" + sessionSerial)
            }
        }
        onAboutToShow: {
            samplingEnabled = false
            focusPending = false
            closeSerial = -1
            dialogGlass.clearGeometryLock()
            dialogGlass.invalidateGeometry()
            nameField.text = directory ? "lab" : "new.t"
            contentField.clear()
            if (fileManager.motionProbeMode)
                fileManager.startMotionProbe(createDialog, "create-dialog")
        }
        onXChanged: if (visible) { dialogGlass.invalidateGeometry(); if (opened) dialogGlass.refresh() }
        onYChanged: if (visible) { dialogGlass.invalidateGeometry(); if (opened) dialogGlass.refresh() }
        onWidthChanged: if (visible) { dialogGlass.invalidateGeometry(); if (opened) dialogGlass.refresh() }
        onHeightChanged: if (visible) { dialogGlass.invalidateGeometry(); if (opened) dialogGlass.refresh() }

        contentItem: Item {
            ColumnLayout {
                anchors.fill: parent
                spacing: 0

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.margins: 28
                    spacing: 10
                    Label {
                        text: createDialog.directory ? qsTr("新建目录") : qsTr("新建文件")
                        color: Theme.ink
                        font.pixelSize: 20
                        font.weight: Font.DemiBold
                        Layout.bottomMargin: 2
                    }
                    RowLayout {
                        spacing: 6
                        Label { text: qsTr("位置"); color: Theme.secondary; font.pixelSize: 12 }
                        Label { text: qsTr("磁盘  ›  ") + (fileManager.currentPath === "\\" ? qsTr("根目录") : fileManager.currentPath.substring(1)); color: Theme.secondary; font.pixelSize: 12 }
                    }
                    Label { text: qsTr("名称"); color: Theme.ink; Layout.topMargin: 12 }
                    TextField {
                        id: nameField
                        objectName: "nameInput"
                        Layout.fillWidth: true
                        Layout.preferredHeight: 34
                        color: Theme.ink
                        placeholderText: createDialog.directory ? "lab" : "new.t"
                        placeholderTextColor: Theme.muted
                        selectByMouse: true
                        Accessible.name: qsTr("名称")
                        Keys.onReturnPressed: fileManager.commitCreate()
                        onActiveFocusChanged: if (activeFocus) console.log("FM_NAME_FOCUS=true")
                    }
                    Label {
                        visible: !createDialog.directory
                        text: qsTr("内容")
                        color: Theme.ink
                        Layout.topMargin: 7
                    }
                    ScrollView {
                        visible: !createDialog.directory
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        TextArea {
                            id: contentField
                            objectName: "contentInput"
                            color: Theme.ink
                            placeholderText: nameField.text.toLowerCase().endsWith(".e")
                                             ? "x=3; x++; !A2; end" : qsTr("输入文件内容")
                            placeholderTextColor: Theme.muted
                            wrapMode: TextEdit.Wrap
                            verticalAlignment: TextEdit.AlignTop
                            selectByMouse: true
                            Accessible.name: qsTr("文件内容")
                        }
                    }
                    Label {
                        text: createDialog.directory ? qsTr("目录名 1–3 个字符，不带扩展名")
                                                     : qsTr("文件名 1–3 个字符，扩展名最多 1 个字符")
                        color: Theme.secondary
                        font.pixelSize: 11
                        Layout.topMargin: 2
                    }
                }

                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.line }
                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 76
                    Layout.leftMargin: 28
                    Layout.rightMargin: 28
                    spacing: 10
                    Item { Layout.fillWidth: true }
                    Button {
                        id: createButton
                        objectName: "createFile"
                        text: qsTr("创建")
                        highlighted: true
                        Layout.preferredWidth: 108
                        Layout.preferredHeight: 32
                        enabled: nameField.text.trim().length > 0
                        background: Rectangle {
                            radius: Theme.radiusSmall
                            color: Theme.accentFill
                            opacity: parent.enabled ? 1 : 0.55
                            border.width: createButton.visualFocus ? 2 : 0
                            border.color: Theme.focusRingOnAccent
                        }
                        contentItem: Text {
                            text: parent.text
                            color: Theme.accentText
                            font: parent.font
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                        onClicked: fileManager.commitCreate()
                    }
                    Button {
                        id: cancelButton
                        objectName: "cancelCreate"
                        text: qsTr("取消")
                        Layout.preferredWidth: 108
                        Layout.preferredHeight: 32
                        palette.buttonText: Theme.ink
                        background: Rectangle {
                            radius: Theme.radiusSmall
                            color: Theme.darkMode ? Theme.buttonSurface : "#ffffff"
                            border.color: cancelButton.visualFocus ? Theme.focusRing : Theme.line
                            border.width: cancelButton.visualFocus ? 2 : 1
                        }
                        contentItem: Text {
                            text: parent.text
                            color: Theme.ink
                            font: parent.font
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            elide: Text.ElideRight
                        }
                        onClicked: createDialog.close()
                    }
                }
            }
        }
    }

    CaptureProbe {
        target: titleBar
        fileName: "edge-file-manager-titlebar.png"
        active: fileManager.visible
    }

    CaptureProbe {
        target: fileSurface
        fileName: "edge-file-surface.png"
        active: fileManager.visible
    }

    CaptureProbe {
        target: dialogGlass
        fileName: "edge-dialog-glass.png"
        active: createDialog.opened && dialogGlass.effectLoaded
    }

    Loader {
        active: fileManager.glassProbeMode
        sourceComponent: Item {
            Rectangle {
                id: probeBackdrop
                x: 200
                y: 200
                width: 300
                height: 200
                color: "transparent"
                Rectangle { width: 275; height: parent.height; color: "#2255aa" }
                Rectangle { x: 275; width: 25; height: parent.height; color: "#cc5500" }
            }

            GlassSurface {
                id: probeVisual
                x: 450
                y: 250
                width: 100
                height: 100
                sourceItem: probeBackdrop
                solidColor: "#ff00ff"
                tintOpacity: 0
                saturation: 0
                blurRadius: 12
                cornerRadius: 0
                borderWidth: 0
                highlightEnabled: false
            }

            GlassSurface {
                id: probeNone
                x: 700
                y: 250
                width: 100
                height: 100
                sourceItem: probeBackdrop
                solidColor: "#ff00ff"
                cornerRadius: 0
                borderWidth: 0
                visible: false
            }

            GlassSurface {
                id: probeEdge
                x: 501
                y: 250
                width: 100
                height: 100
                sourceItem: probeBackdrop
                solidColor: "#ff00ff"
                cornerRadius: 0
                borderWidth: 0
                visible: false
            }

            function saveProbe(name, next) {
                probeVisual.grabToImage(function(result) {
                    var path = fileManager.captureDir + "/" + name
                    if (result.saveToFile(path))
                        console.log("GLASS_PROBE_SAVED " + name)
                    else
                        console.log("GLASS_PROBE_SAVE_FAIL " + name)
                    if (next)
                        next()
                })
            }

            Timer {
                interval: 1200
                running: fileManager.visible
                onTriggered: {
                    console.log("GLASS_PROBE_NONE active=" + probeNone.effectActive
                                + " sourceW=" + probeNone.sourceRect.width
                                + " targetW=" + probeNone.targetRect.width)
                    console.log("GLASS_PROBE_EDGE active=" + probeEdge.effectActive
                                + " sourceW=" + probeEdge.sourceRect.width
                                + " targetW=" + probeEdge.targetRect.width)
                    console.log("GLASS_PROBE_PARTIAL active=" + probeVisual.effectActive
                                + " targetX=" + probeVisual.targetRect.x
                                + " targetW=" + probeVisual.targetRect.width
                                + " sourceX=" + probeVisual.sourceRect.x
                                + " sourceW=" + probeVisual.sourceRect.width
                                + " sourceOffsetX=" + probeVisual.sourceOffsetX
                                + " drawX=" + probeVisual.drawX)
                    saveProbe("glass-probe-blur-on.png", function() {
                        probeVisual.blurEnabled = false
                        probeVisual.refresh()
                        Qt.callLater(function() {
                            saveProbe("glass-probe-blur-off.png", function() {
                                probeVisual.blurEnabled = true
                                probeBackdrop.children[0].color = "#117744"
                                probeBackdrop.children[1].color = "#bb1166"
                                probeVisual.refresh()
                                Qt.callLater(function() {
                                    saveProbe("glass-probe-refresh-after.png")
                                })
                            })
                        })
                    })
                }
            }
        }
    }

    property var motionSamples: []
    property var motionProbeTarget: null
    property string motionProbeLabel: "create-dialog"
    function startMotionProbe(target, label) {
        motionSamples = []
        motionProbeTarget = target
        motionProbeLabel = label
        motionSampleTimer.start()
        motionEndTimer.start()
    }
    Timer {
        id: motionSampleTimer
        interval: 8
        repeat: true
        running: false
        onTriggered: {
            if (fileManager.motionSamples.length < 90 && fileManager.motionProbeTarget)
                fileManager.motionSamples.push(Number(fileManager.motionProbeTarget.scale.toFixed(4)))
        }
    }
    Timer {
        id: motionEndTimer
        interval: 700
        repeat: false
        running: false
        onTriggered: {
            motionSampleTimer.stop()
            var samples = fileManager.motionSamples
            if (samples.length === 0)
                return
            var minValue = samples[0]
            var maxValue = samples[0]
            for (var i = 1; i < samples.length; ++i) {
                minValue = Math.min(minValue, samples[i])
                maxValue = Math.max(maxValue, samples[i])
            }
            var first = samples.slice(0, 8).join(",")
            console.log((fileManager.motionProbeLabel === "create-dialog" ? "FM_MOTION_SAMPLES" : "FM_PANEL_MOTION")
                        + " mode=" + (Theme.reduceMotion ? "reduce" : "normal")
                        + (fileManager.motionProbeLabel === "create-dialog" ? "" : " panel=" + fileManager.motionProbeLabel)
                        + " count=" + samples.length
                        + " min=" + minValue.toFixed(4)
                        + " max=" + maxValue.toFixed(4)
                        + " last=" + samples[samples.length - 1].toFixed(4)
                        + " first=" + first)
        }
    }

    Dialog {
        id: operationDialog
        objectName: "operationDialog"
        property string operation: "copy"
        property string sourcePath: ""
        property string errorMessage: ""
        width: 440
        x: Math.max(12, Math.round((fileManager.width - width) / 2))
        y: Math.max(64, Math.round((fileManager.height - height) / 2))
        function openFor(action, source) {
            operation = action
            sourcePath = source
            errorMessage = ""
            destinationField.text = fileManager.currentPath
            open()
        }
        function submit() {
            const destination = destinationField.text.trim()
            if (!fileManager.bridge || destination.length === 0)
                return
            if (/\s/.test(destination)) {
                errorMessage = qsTr("目标路径不能包含空格。")
                return
            }
            const result = fileManager.bridge.executeCommand(operation + " " + sourcePath + " " + destination)
            const successPrefix = operation === "copy" ? "Copied to:" : "Moved to:"
            if (!result.startsWith(successPrefix)) {
                errorMessage = result
                destinationField.forceActiveFocus()
                return
            }
            fileManager.reportResult(result, true)
            close()
        }
        title: operation === "copy" ? qsTr("复制到") : qsTr("移动到")
        modal: true
        focus: true
        closePolicy: Popup.CloseOnEscape
        enter: PanelEnter {}
        exit: PanelExit {}
        footer: DialogButtonBox {
            Button {
                text: qsTr("确定")
                DialogButtonBox.buttonRole: DialogButtonBox.ActionRole
                highlighted: true
                enabled: destinationField.text.trim().length > 0
                onClicked: operationDialog.submit()
            }
            Button {
                text: qsTr("取消")
                DialogButtonBox.buttonRole: DialogButtonBox.RejectRole
            }
        }
        contentItem: ColumnLayout {
            spacing: 8
            Label { text: operationDialog.sourcePath; color: Theme.muted; wrapMode: Text.Wrap; Layout.fillWidth: true }
            TextField {
                id: destinationField
                objectName: "destinationInput"
                Layout.fillWidth: true
                selectByMouse: true
                placeholderText: qsTr("目标目录或目标路径")
                Accessible.name: placeholderText
                onTextEdited: operationDialog.errorMessage = ""
                onAccepted: operationDialog.submit()
            }
            Label {
                text: operationDialog.errorMessage
                visible: text.length > 0
                color: Theme.danger
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }
        }
        onOpened: {
            destinationField.forceActiveFocus()
            destinationField.selectAll()
            console.log("FM_PANEL_OPEN operation reduceMotion=" + Theme.reduceMotion)
            if (fileManager.motionProbeMode)
                fileManager.startMotionProbe(operationDialog, "operation")
        }
        onClosed: console.log("FM_PANEL_CLOSED operation")
    }

    Dialog {
        id: viewer
        objectName: "viewerDialog"
        property string path: ""
        property string content: ""
        width: 480
        height: 380
        x: Math.max(12, Math.round((fileManager.width - width) / 2))
        y: Math.max(64, Math.round((fileManager.height - height) / 2))
        function openFor(entry) {
            if (!entry || !fileManager.bridge)
                return
            path = entry.path
            if (entry.directory) {
                const children = fileManager.bridge.listDirectory(path)
                content = children.length ? children.map(function(child) {
                    return child.name + (child.directory ? "/" : "")
                }).join("\n") : qsTr("此目录为空。")
            } else {
                const text = fileManager.bridge.readFile(path)
                content = text.length > 0 ? text : qsTr("此文件为空。")
            }
            contentScroll.contentItem.contentY = 0
            open()
        }
        title: qsTr("查看内容")
        modal: true
        standardButtons: Dialog.Close
        enter: PanelEnter {}
        exit: PanelExit {}
        contentItem: ColumnLayout {
            spacing: 8
            Label { text: viewer.path; color: Theme.muted; elide: Text.ElideMiddle; Layout.fillWidth: true }
            ScrollView {
                id: contentScroll
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentWidth: availableWidth
                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                TextArea {
                    objectName: "viewerText"
                    text: viewer.content
                    textFormat: TextEdit.PlainText
                    readOnly: true
                    selectByMouse: true
                    wrapMode: TextEdit.Wrap
                }
            }
        }
        onOpened: {
            console.log("FM_PANEL_OPEN viewer reduceMotion=" + Theme.reduceMotion)
            if (fileManager.motionProbeMode)
                fileManager.startMotionProbe(viewer, "viewer")
        }
        onClosed: console.log("FM_PANEL_CLOSED viewer")
    }

    Dialog {
        id: propertyDialog
        objectName: "propertyDialog"
        property var entry: null
        width: 380
        x: Math.max(12, Math.round((fileManager.width - width) / 2))
        y: Math.max(64, Math.round((fileManager.height - height) / 2))
        function openFor(value) {
            entry = value
            open()
        }
        title: qsTr("属性")
        modal: true
        standardButtons: Dialog.Close
        enter: PanelEnter {}
        exit: PanelExit {}
        contentItem: ColumnLayout {
            spacing: 7
            Label { text: propertyDialog.entry ? qsTr("名称：%1").arg(propertyDialog.entry.name) : ""; color: Theme.ink; font.bold: true }
            Label { text: propertyDialog.entry ? qsTr("路径：%1").arg(propertyDialog.entry.path) : ""; color: Theme.muted; wrapMode: Text.Wrap; Layout.fillWidth: true }
            Label { text: propertyDialog.entry ? qsTr("类型：%1").arg(propertyDialog.entry.kind) : ""; color: Theme.muted }
            Label {
                text: !propertyDialog.entry ? "" : propertyDialog.entry.directory
                      ? qsTr("子项：%1 个").arg(propertyDialog.entry.size)
                      : qsTr("大小：%1 B").arg(propertyDialog.entry.size)
                color: Theme.muted
            }
            Label {
                text: propertyDialog.entry ? qsTr("数据块：%1 · 起始块：%2").arg(propertyDialog.entry.blocks).arg(propertyDialog.entry.start) : ""
                color: Theme.muted
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }
            Label { text: propertyDialog.entry ? qsTr("属性：%1").arg(propertyDialog.entry.readOnly ? qsTr("只读") : qsTr("读写")) : ""; color: propertyDialog.entry && propertyDialog.entry.readOnly ? Theme.danger : Theme.success; font.bold: true }
        }
        onOpened: {
            console.log("FM_PANEL_OPEN property reduceMotion=" + Theme.reduceMotion)
            if (fileManager.motionProbeMode)
                fileManager.startMotionProbe(propertyDialog, "property")
        }
        onClosed: console.log("FM_PANEL_CLOSED property")
    }
}
