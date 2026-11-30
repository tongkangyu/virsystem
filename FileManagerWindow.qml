import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import QtQuick.Window

// 独立文件管理器窗口：目录操作全部调用 bridge 的 Shell/文件系统接口。
Window {
    id: fileManager
    property QtObject bridge
    property string currentPath: "\\"
    property var rows: []
    property string selectedPath: ""
    property var selectedEntry: null
    property bool darkMode: false
    readonly property color ink: darkMode ? "#e6edf3" : "#18212b"
    readonly property color muted: darkMode ? "#9ba8b4" : "#66727d"
    readonly property color line: darkMode ? "#3a4650" : "#d5dce1"
    readonly property color panel: darkMode ? "#202a33" : "#ffffff"
    readonly property color surface: darkMode ? "#18232c" : "#f6f8f9"
    readonly property color rowAlt: darkMode ? "#27333d" : "#edf2f3"
    readonly property color headerColor: darkMode ? "#0c1218" : "#18212b"

    palette.window: panel
    palette.windowText: ink
    palette.base: panel
    palette.text: ink
    palette.button: darkMode ? "#34414b" : "#dedede"
    palette.buttonText: ink
    palette.highlight: "#087f8c"

    width: 760
    height: 520
    minimumWidth: 620
    minimumHeight: 400
    visible: false
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.Window

    function showWindow() {
        currentPath = "\\" // 每次打开从根目录开始，避免重置后遗留失效路径。
        refresh()
        visible = true
        requestActivate()
    }

    function hideWindow() {
        visible = false
    }

    function closeWindow() {
        if (bridge)
            bridge.closeApplication("file-manager")
        visible = false
    }

    function refresh() {
        rows = bridge ? bridge.listDirectory(currentPath) : []
    }

    function openEntry(entry) {
        if (entry.directory) {
            currentPath = entry.path
            refresh()
        } else if (entry.kind === "EXE") {
            bridge.executeCommand("run " + entry.path)
        } else {
            viewerPath.text = entry.path
            viewerText.text = bridge.readFile(entry.path)
            viewer.open()
        }
    }

    function goUp() {
        if (currentPath === "\\")
            return
        var clean = currentPath
        if (clean.endsWith("\\"))
            clean = clean.slice(0, -1)
        var index = clean.lastIndexOf("\\")
        currentPath = index <= 0 ? "\\" : clean.slice(0, index)
        refresh()
    }

    onClosing: if (bridge) bridge.closeApplication("file-manager")

    Connections {
        target: fileManager.bridge
        function onStateChanged() {
            if (fileManager.visible)
                fileManager.refresh()
        }
    }

    Rectangle {
        id: frame
        anchors.fill: parent
        color: fileManager.panel
        border.color: fileManager.line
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
                color: fileManager.headerColor

                MouseArea {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.rightMargin: 52
                    z: 2
                    onPressed: fileManager.startSystemMove() // 使用原生窗口拖动，避免手动修改坐标导致抖动。
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 8
                    z: 1
                    Label { text: qsTr("文件管理器"); color: "white"; font.bold: true; font.pixelSize: 17 }
                    Label { text: fileManager.currentPath; color: "#b9c8cd"; elide: Text.ElideMiddle; Layout.fillWidth: true }
                    ToolButton {
                        text: "×"
                        Layout.preferredWidth: 40
                        Layout.preferredHeight: 40
                        onClicked: fileManager.closeWindow()
                        background: Rectangle { color: parent.down ? "#56616a" : "#6d7780"; radius: 3 }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 42
                Layout.leftMargin: 10
                Layout.rightMargin: 10
                spacing: 6
                Button { text: qsTr("上级"); onClicked: fileManager.goUp() }
                Button { text: qsTr("新建文件"); onClicked: createDialog.openFor(false) }
                Button { text: qsTr("新建目录"); onClicked: createDialog.openFor(true) }
                Item { Layout.fillWidth: true }
                Label { text: qsTr("双击打开，右键操作"); color: fileManager.muted; font.pixelSize: 11 }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.margins: 10
                color: fileManager.surface
                border.color: fileManager.line
                radius: 4

                MouseArea {
                    anchors.fill: parent
                    z: 0
                    acceptedButtons: Qt.RightButton
                    onClicked: blankMenu.popup()
                }

                ListView {
                    id: fileList
                    anchors.fill: parent
                    anchors.margins: 5
                    z: 1
                    clip: true
                    model: fileManager.rows
                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        width: fileList.width
                        height: 34
                        color: index % 2 ? fileManager.panel : fileManager.rowAlt
                        border.color: modelData.path === fileManager.selectedPath ? "#087f8c" : "transparent"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 8
                            Label { text: modelData.directory ? "DIR" : modelData.kind; color: modelData.directory ? "#087f8c" : (modelData.kind === "EXE" ? "#d88918" : "#66727d"); font.bold: true; Layout.preferredWidth: 42 }
                            Label { text: modelData.name; color: fileManager.ink; elide: Text.ElideMiddle; Layout.fillWidth: true }
                            Label { text: modelData.directory ? qsTr("目录") : modelData.size + " B"; color: fileManager.muted; Layout.preferredWidth: 72 }
                            Label { text: modelData.readOnly ? qsTr("只读") : ""; color: "#c94c4c"; Layout.preferredWidth: 38 }
                        }

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: {
                                fileManager.selectedPath = modelData.path
                                fileManager.selectedEntry = modelData
                                if (mouse.button === Qt.RightButton) {
                                    entryMenu.target = modelData
                                    entryMenu.popup()
                                }
                            }
                            onDoubleClicked: fileManager.openEntry(modelData)
                        }
                    }
                }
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
        MenuItem { text: qsTr("打开 / 运行"); onTriggered: fileManager.openEntry(entryMenu.target) }
        MenuItem {
            text: qsTr("查看内容")
            enabled: entryMenu.target && !entryMenu.target.directory
            onTriggered: {
                viewerPath.text = entryMenu.target.path
                viewerText.text = fileManager.bridge.readFile(entryMenu.target.path)
                viewer.open()
            }
        }
        MenuItem { text: qsTr("属性"); enabled: entryMenu.target !== null; onTriggered: propertyDialog.openFor(entryMenu.target) }
        MenuSeparator { }
        MenuItem { text: qsTr("复制"); enabled: entryMenu.target !== null; onTriggered: operationDialog.openFor("copy", entryMenu.target.path) }
        MenuItem { text: qsTr("移动"); enabled: entryMenu.target !== null; onTriggered: operationDialog.openFor("move", entryMenu.target.path) }
        MenuItem { text: qsTr("删除"); enabled: entryMenu.target !== null; onTriggered: fileManager.bridge.executeCommand((entryMenu.target.kind === "DIR" ? "rmdir " : "delete ") + entryMenu.target.path) }
        MenuItem { text: qsTr("设为只读"); enabled: entryMenu.target !== null && !entryMenu.target.readOnly; onTriggered: fileManager.bridge.executeCommand("readonly " + entryMenu.target.path + " on") }
        MenuItem { text: qsTr("取消只读"); enabled: entryMenu.target !== null && entryMenu.target.readOnly; onTriggered: fileManager.bridge.executeCommand("readonly " + entryMenu.target.path + " off") }
    }

    Dialog {
        id: createDialog
        property bool directory: false
        width: 360
        height: 250
        x: Math.max(12, Math.round((fileManager.width - width) / 2))
        y: Math.max(64, Math.round((fileManager.height - height) / 2))
        function openFor(isDirectory) {
            directory = isDirectory
            nameField.text = ""
            contentField.text = ""
            open()
        }
        title: directory ? qsTr("新建目录") : qsTr("新建文件")
        modal: true
        standardButtons: Dialog.Ok | Dialog.Cancel
        contentItem: ColumnLayout {
            spacing: 8
            Label { text: qsTr("名称"); color: fileManager.muted }
            TextField { id: nameField; Layout.fillWidth: true; placeholderText: createDialog.directory ? "lab" : "new.t" }
            Label { text: qsTr("内容"); color: fileManager.muted; visible: !createDialog.directory }
            TextArea { id: contentField; Layout.fillWidth: true; Layout.preferredHeight: 80; visible: !createDialog.directory; placeholderText: nameField.text.toLowerCase().endsWith(".e") ? "x=3; x++; !A2; end" : qsTr("文件内容") }
        }
        onAccepted: {
            var path = fileManager.currentPath + (fileManager.currentPath === "\\" ? "" : "\\") + nameField.text
            fileManager.bridge.executeCommand((createDialog.directory ? "mkdir " : "create ") + path + (createDialog.directory ? "" : " " + contentField.text))
        }
    }

    Dialog {
        id: operationDialog
        property string operation: "copy"
        property string sourcePath: ""
        width: 360
        height: 170
        x: Math.max(12, Math.round((fileManager.width - width) / 2))
        y: Math.max(64, Math.round((fileManager.height - height) / 2))
        function openFor(action, source) {
            operation = action
            sourcePath = source
            destinationField.text = fileManager.currentPath
            open()
        }
        title: operation === "copy" ? qsTr("复制到") : qsTr("移动到")
        modal: true
        standardButtons: Dialog.Ok | Dialog.Cancel
        contentItem: ColumnLayout {
            Label { text: operationDialog.sourcePath; color: fileManager.muted; elide: Text.ElideMiddle; Layout.fillWidth: true }
            TextField { id: destinationField; Layout.fillWidth: true; placeholderText: qsTr("目标目录或目标路径") }
        }
        onAccepted: fileManager.bridge.executeCommand(operation + " " + sourcePath + " " + destinationField.text)
    }

    Dialog {
        id: viewer
        property string path: ""
        width: 480
        height: 330
        x: Math.max(12, Math.round((fileManager.width - width) / 2))
        y: Math.max(64, Math.round((fileManager.height - height) / 2))
        title: viewerPath.text
        modal: true
        standardButtons: Dialog.Close
        contentItem: ColumnLayout {
            Label { id: viewerPath; text: ""; color: fileManager.muted; elide: Text.ElideMiddle; Layout.fillWidth: true }
            TextArea { id: viewerText; readOnly: true; wrapMode: TextArea.Wrap; Layout.fillWidth: true; Layout.fillHeight: true }
        }
    }

    Dialog {
        id: propertyDialog
        property var entry: null
        width: 380
        height: 220
        x: Math.max(12, Math.round((fileManager.width - width) / 2))
        y: Math.max(64, Math.round((fileManager.height - height) / 2))
        function openFor(value) {
            entry = value
            open()
        }
        title: qsTr("属性")
        modal: true
        standardButtons: Dialog.Close
        contentItem: ColumnLayout {
            spacing: 7
            Label { text: propertyDialog.entry ? qsTr("名称：%1").arg(propertyDialog.entry.name) : ""; color: fileManager.ink; font.bold: true }
            Label { text: propertyDialog.entry ? qsTr("路径：%1").arg(propertyDialog.entry.path) : ""; color: fileManager.muted; elide: Text.ElideMiddle; Layout.fillWidth: true }
            Label { text: propertyDialog.entry ? qsTr("类型：%1").arg(propertyDialog.entry.kind) : ""; color: fileManager.muted }
            Label { text: propertyDialog.entry ? qsTr("大小：%1 B · 数据块：%2 · 起始块：%3").arg(propertyDialog.entry.size).arg(propertyDialog.entry.blocks).arg(propertyDialog.entry.start) : ""; color: fileManager.muted; wrapMode: Text.Wrap; Layout.fillWidth: true }
            Label { text: propertyDialog.entry ? qsTr("属性：%1").arg(propertyDialog.entry.readOnly ? qsTr("只读") : qsTr("读写")) : ""; color: propertyDialog.entry && propertyDialog.entry.readOnly ? "#c94c4c" : "#2e8b57"; font.bold: true }
        }
    }
}
