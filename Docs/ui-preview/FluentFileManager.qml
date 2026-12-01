pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import QtQuick.Controls.FluentWinUI3
import QtQuick.Effects

ApplicationWindow {
    id: window
    width: 1040
    height: 700
    minimumWidth: 900
    minimumHeight: 580
    visible: true
    title: "文件管理器 · virsystem"
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"
    font.family: "Microsoft YaHei UI"
    font.pixelSize: 13

    property bool glassEnabled: Qt.application.arguments.indexOf("--solid") < 0
    property bool reduceMotion: Qt.application.arguments.indexOf("--reduce-motion") >= 0
    property string selectedName: "one.t"
    property string folderName: "usr"
    property string statusMessage: ""
    property var files: [
        { folder: "usr", name: "one.t", content: "first user text file" },
        { folder: "usr", name: "two.t", content: "second user text file" },
        { folder: "usr", name: "log.t", content: "system log placeholder" }
    ]
    readonly property var visibleFiles: files.filter(file => file.folder === folderName
                                               && file.name.toLowerCase().includes(searchField.text.toLowerCase()))
    readonly property color ink: "#1b1b1b"
    readonly property color secondary: "#646464"
    readonly property color accent: "#0067c0"

    palette.window: "#f3f3f3"
    palette.windowText: ink
    palette.text: ink
    palette.buttonText: ink
    palette.base: "#ffffff"
    palette.placeholderText: "#7b7b7b"
    palette.highlight: accent
    palette.accent: accent
    palette.highlightedText: "#ffffff"

    Component.onCompleted: {
        // Fluent's image assets and the application palette must use the same mode.
        const systemScheme = Application.styleHints.colorScheme
        Application.styleHints.colorScheme = Qt.Light
        console.log("PREVIEW_READY previousColorScheme=" + systemScheme + " colorScheme=" + Application.styleHints.colorScheme)
        if (Qt.application.arguments.indexOf("--dialog") >= 0)
            Qt.callLater(createDialog.open)
    }

    component PanelEnter: Transition {
        SpringAnimation {
            property: "scale"
            from: window.reduceMotion ? 1 : 0.96
            to: 1
            spring: window.reduceMotion ? 0 : 3.0
            damping: 0.30
            epsilon: 0.001
        }
    }

    component FluentIcon: Text {
        font.family: "Segoe Fluent Icons"
        font.pixelSize: 16
        color: window.ink
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }

    component CommandButton: Button {
        id: command
        property string glyph: ""
        flat: true
        hoverEnabled: true
        implicitHeight: 34
        implicitWidth: contentItem.implicitWidth + 24
        leftPadding: 12
        rightPadding: 12
        topPadding: 0
        bottomPadding: 0
        background: Rectangle {
            radius: 4
            color: command.down ? "#0c000000" : command.hovered ? "#07000000" : "transparent"
            Behavior on color { ColorAnimation { duration: window.reduceMotion ? 0 : 100 } }
            border.width: command.visualFocus ? 2 : 0
            border.color: window.ink
        }
        contentItem: RowLayout {
            spacing: 10
            FluentIcon { text: command.glyph; visible: command.glyph.length > 0; opacity: command.enabled ? 1 : 0.35 }
            Label { text: command.text; color: command.enabled ? window.ink : "#9a9a9a" }
        }
        Accessible.name: text
    }

    component NavigationEntry: AbstractButton {
        id: entry
        property string glyph: "\uE8B7"
        property bool current: false
        implicitHeight: 36
        hoverEnabled: true
        background: Rectangle {
            radius: 4
            color: entry.current ? "#0a000000" : entry.hovered ? "#06000000" : "transparent"
            Rectangle {
                x: 0
                width: 3
                height: 16
                anchors.verticalCenter: parent.verticalCenter
                radius: 2
                color: window.accent
                visible: entry.current
            }
            border.width: entry.visualFocus ? 2 : 0
            border.color: window.ink
        }
        contentItem: RowLayout {
            spacing: 12
            FluentIcon { text: entry.glyph; color: entry.current ? window.accent : "#5e6670"; Layout.preferredWidth: 18 }
            Label { text: entry.text; color: entry.enabled ? window.ink : window.secondary; Layout.fillWidth: true }
        }
        leftPadding: 14
        rightPadding: 12
        Accessible.name: text
    }

    component CaptionButton: AbstractButton {
        id: caption
        property string glyph: ""
        property bool closeAction: false
        implicitWidth: 46
        implicitHeight: 40
        hoverEnabled: true
        background: Rectangle {
            color: caption.hovered ? (caption.closeAction ? "#c42b1c" : "#0b000000") : "transparent"
            topRightRadius: caption.closeAction && window.visibility !== Window.Maximized ? 8 : 0
        }
        contentItem: FluentIcon {
            text: caption.glyph
            font.pixelSize: 10
            color: caption.hovered && caption.closeAction ? "white" : "#343434"
        }
    }

    Item {
        anchors.fill: parent

        Item {
            anchors.fill: parent

            Item {
                id: backdrop
                anchors.fill: parent
                visible: false

                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0; color: "#dce8f5" }
                        GradientStop { position: 0.55; color: "#f1f1f6" }
                        GradientStop { position: 1; color: "#e8e8f0" }
                    }
                }
                Rectangle {
                    width: 520; height: 520
                    x: -160; y: -330
                    radius: 260
                    color: "#b0cdee"
                    rotation: -20
                    opacity: 0.45
                }
                Rectangle {
                    width: 650; height: 350
                    x: parent.width - 390; y: -210
                    radius: 175
                    color: "#d4c9e9"
                    opacity: 0.55
                }
                Rectangle {
                    width: 700
                    height: 170
                    x: 40
                    y: 180
                    radius: 85
                    rotation: -32
                    gradient: Gradient {
                        GradientStop { position: 0; color: "#c5d5e8" }
                        GradientStop { position: 1; color: "#e7edf6" }
                    }
                    opacity: 0.5
                }
            }

            PreviewGlass {
                anchors.fill: parent
                backdrop: backdrop
                glassEnabled: window.glassEnabled
                tintOpacity: 0.55
                cornerRadius: window.visibility === Window.Maximized ? 0 : 8
            }

            ColumnLayout {
                anchors.fill: parent
                spacing: 0

                Item {
                    id: titleBar
                    Layout.fillWidth: true
                    Layout.preferredHeight: 46

                    MouseArea {
                        anchors.fill: parent
                        anchors.rightMargin: 138
                        onPressed: window.startSystemMove()
                        onDoubleClicked: window.visibility === Window.Maximized ? window.showNormal() : window.showMaximized()
                    }
                    RowLayout {
                        anchors.fill: parent
                        spacing: 0
                        Item { Layout.preferredWidth: 20 }
                        FluentIcon { text: "\uE8B7"; color: "#b78421"; font.pixelSize: 16 }
                        Label { text: "文件管理器"; leftPadding: 10; color: window.ink; font.pixelSize: 12 }
                        Item { Layout.fillWidth: true }
                        CaptionButton { glyph: "\uE921"; Accessible.name: "最小化"; onClicked: window.showMinimized() }
                        CaptionButton {
                            glyph: window.visibility === Window.Maximized ? "\uE923" : "\uE922"
                            Accessible.name: window.visibility === Window.Maximized ? "还原" : "最大化"
                            onClicked: window.visibility === Window.Maximized ? window.showNormal() : window.showMaximized()
                        }
                        CaptionButton { glyph: "\uE8BB"; closeAction: true; Accessible.name: "关闭"; onClicked: window.close() }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 54
                    Layout.leftMargin: 14
                    Layout.rightMargin: 18
                    spacing: 6

                    ToolButton { text: "\uE72B"; font.family: "Segoe Fluent Icons"; flat: true; enabled: false; Accessible.name: "后退" }
                    ToolButton { text: "\uE72A"; font.family: "Segoe Fluent Icons"; flat: true; enabled: false; Accessible.name: "前进" }
                    ToolButton { text: "\uE74A"; font.family: "Segoe Fluent Icons"; flat: true; Accessible.name: "返回示例目录"; enabled: window.folderName !== "usr"; onClicked: window.openFolder("usr") }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 34
                        radius: 4
                        color: "#9effffff"
                        border.color: "#0c000000"
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 11
                            FluentIcon { text: "\uE8B7"; color: "#a87b22"; font.pixelSize: 14 }
                            Label { text: "磁盘"; color: window.secondary; font.pixelSize: 12 }
                            FluentIcon { text: "\uE76C"; color: "#8d8d8d"; font.pixelSize: 9 }
                            Label { text: window.folderName; color: window.ink; font.pixelSize: 12 }
                            Item { Layout.fillWidth: true }
                        }
                    }

                    TextField {
                        id: searchField
                        objectName: "searchField"
                        Layout.preferredWidth: 232
                        Layout.preferredHeight: 34
                        placeholderText: "搜索此文件夹"
                        leftPadding: 34
                        font.pixelSize: 12
                        color: window.ink
                        placeholderTextColor: window.secondary
                        FluentIcon { x: 12; anchors.verticalCenter: parent.verticalCenter; text: "\uE721"; font.pixelSize: 13; color: "#707070" }
                        Accessible.name: "搜索此文件夹"
                        onTextEdited: window.selectedName = ""
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 52
                    Layout.leftMargin: 16
                    Layout.rightMargin: 16
                    spacing: 4
                    CommandButton { objectName: "newFile"; text: "新建"; glyph: "\uE710"; onClicked: createDialog.open() }
                    Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 19; color: "#1a000000"; Layout.leftMargin: 8; Layout.rightMargin: 8 }
                    CommandButton { text: "复制"; glyph: "\uE8C8"; enabled: false }
                    CommandButton { text: "删除"; glyph: "\uE74D"; enabled: false }
                    Item { Layout.fillWidth: true }
                    CommandButton {
                        id: effectsButton
                        objectName: "appearance"
                        text: "外观"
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
                        NavigationEntry { text: "主页"; glyph: "\uE80F"; Layout.fillWidth: true; onClicked: window.openFolder("usr") }
                        NavigationEntry { text: "磁盘"; glyph: "\uEDA2"; Layout.fillWidth: true; enabled: false }
                        Rectangle { Layout.fillWidth: true; Layout.topMargin: 11; Layout.bottomMargin: 12; Layout.preferredHeight: 1; color: "#10000000" }
                        Label { text: "目录"; color: window.secondary; font.pixelSize: 11; leftPadding: 14; Layout.bottomMargin: 7 }
                        Repeater {
                            model: ["bin", "usr", "tmp", "doc", "sys"]
                            delegate: NavigationEntry {
                                required property string modelData
                                text: modelData
                                current: window.folderName === modelData
                                Layout.fillWidth: true
                                onClicked: window.openFolder(modelData)
                            }
                        }
                        Item { Layout.fillHeight: true }
                        RowLayout {
                            Layout.leftMargin: 14
                            Layout.bottomMargin: 18
                            spacing: 8
                            FluentIcon { text: "\uE9D9"; font.pixelSize: 13; color: "#7a7a7a" }
                            Label { text: "FAT · 99 个空闲块"; font.pixelSize: 11; color: window.secondary }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 400
                        Layout.fillHeight: true
                        color: "#ffffff"
                        topLeftRadius: 7
                        bottomRightRadius: window.visibility === Window.Maximized ? 0 : 8
                        border.color: "#11000000"

                        ColumnLayout {
                            anchors.fill: parent
                            spacing: 0

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 72
                                Layout.leftMargin: 28
                                Layout.rightMargin: 28
                                spacing: 12
                                Label { text: window.folderName; font.pixelSize: 23; font.weight: Font.DemiBold; color: window.ink }
                                Item { Layout.fillWidth: true }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 34
                                Layout.leftMargin: 28
                                Layout.rightMargin: 28
                                spacing: 14
                                Label { text: "名称"; color: window.secondary; font.pixelSize: 12; Layout.fillWidth: true }
                                Label { text: "类型"; color: window.secondary; font.pixelSize: 12; Layout.preferredWidth: 124 }
                                Label { text: "大小"; color: window.secondary; font.pixelSize: 12; Layout.preferredWidth: 66 }
                            }
                            Rectangle { Layout.fillWidth: true; Layout.leftMargin: 24; Layout.rightMargin: 24; Layout.preferredHeight: 1; color: "#ededed" }

                            ListView {
                                id: fileList
                                objectName: "fileList"
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.margins: 16
                                clip: true
                                spacing: 3
                                model: window.visibleFiles
                                ScrollBar.vertical: ScrollBar {}
                                delegate: ItemDelegate {
                                    id: fileRow
                                    required property var modelData
                                    width: fileList.width
                                    height: 43
                                    padding: 12
                                    background: Rectangle {
                                        radius: 4
                                        color: window.selectedName === fileRow.modelData.name ? "#eaf3fc" : fileRow.hovered ? "#f5f5f5" : "transparent"
                                        border.width: fileRow.visualFocus ? 2 : 0
                                        border.color: window.ink
                                    }
                                    contentItem: RowLayout {
                                        spacing: 14
                                        FluentIcon { text: "\uE8A5"; color: "#767676"; font.pixelSize: 21; Layout.preferredWidth: 24 }
                                        Label { text: fileRow.modelData.name; color: window.ink; Layout.fillWidth: true }
                                        Label { text: "文本文件"; color: window.secondary; font.pixelSize: 12; Layout.preferredWidth: 124 }
                                        Label {
                                            text: encodeURIComponent(fileRow.modelData.content).replace(/%[0-9A-F]{2}/g, "x").length + " B"
                                            color: window.secondary
                                            font.pixelSize: 12
                                            Layout.preferredWidth: 66
                                        }
                                    }
                                    onClicked: window.selectedName = modelData.name
                                    onDoubleClicked: {
                                        window.selectedName = modelData.name
                                        previewText.text = modelData.content
                                        viewer.open()
                                    }
                                    Accessible.name: modelData.name
                                }
                            }

                            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: "#ededed" }
                            RowLayout {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 34
                                Layout.leftMargin: 20
                                Layout.rightMargin: 20
                                Label { text: fileList.count + " 个项目"; color: window.secondary; font.pixelSize: 11 }
                                Label { text: window.selectedName.length ? "已选择 1 个项目" : ""; color: window.secondary; font.pixelSize: 11; Layout.leftMargin: 18 }
                                Item { Layout.fillWidth: true }
                                Label { text: window.statusMessage; color: window.secondary; font.pixelSize: 11 }
                            }
                        }
                    }
                }
            }

            Menu {
                id: effectsMenu
                objectName: "effectsMenu"
                popupType: Popup.Item
                enter: PanelEnter {}
                MenuItem {
                    objectName: "glassOption"
                    text: "玻璃效果"
                    checkable: true
                    checked: window.glassEnabled
                    onTriggered: window.glassEnabled = !window.glassEnabled
                }
                MenuItem { objectName: "motionOption"; text: "减少动态效果"; checkable: true; checked: window.reduceMotion; onTriggered: window.reduceMotion = !window.reduceMotion }
            }

            Popup {
                id: createDialog
                objectName: "createDialog"
                parent: Overlay.overlay
                width: 456
                height: 438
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
                topInset: 0
                bottomInset: 0
                leftInset: 0
                rightInset: 0
                closePolicy: Popup.CloseOnEscape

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
                    PreviewGlass {
                        anchors.fill: parent
                        backdrop: backdrop
                        glassEnabled: window.glassEnabled && createDialog.visible
                        sourceOrigin: Qt.point(createDialog.x, createDialog.y)
                        solidColor: "#fafafa"
                        tintOpacity: 0.62
                        blurRadius: 48
                    }
                    Rectangle {
                        anchors.fill: parent
                        radius: 8
                        color: "transparent"
                        border.color: "#18000000"
                    }
                }

                enter: PanelEnter {}
                exit: Transition {
                    NumberAnimation { property: "scale"; to: 0.98; duration: window.reduceMotion ? 0 : 100; easing.type: Easing.InCubic }
                }

                contentItem: Item {
                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 0

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.margins: 28
                            spacing: 10
                            Label { text: "新建文件"; color: window.ink; font.pixelSize: 20; font.weight: Font.DemiBold; Layout.bottomMargin: 2 }
                            RowLayout {
                                spacing: 6
                                Label { text: "位置"; color: window.secondary; font.pixelSize: 12 }
                                Label { text: "磁盘  ›  " + window.folderName; color: window.secondary; font.pixelSize: 12 }
                            }
                            Label { text: "文件名"; color: window.ink; Layout.topMargin: 12 }
                            TextField {
                                id: nameInput
                                objectName: "nameInput"
                                Layout.fillWidth: true
                                Layout.preferredHeight: 34
                                text: "new.t"
                                color: window.ink
                                placeholderText: "例如 new.t"
                                placeholderTextColor: "#777777"
                                selectByMouse: true
                                Accessible.name: "文件名"
                                Keys.onReturnPressed: window.createPreviewFile()
                            }
                            Label { text: "内容"; color: window.ink; Layout.topMargin: 7 }
                            ScrollView {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                TextArea {
                                    id: contentInput
                                    objectName: "contentInput"
                                    placeholderText: "输入文件内容"
                                    color: window.ink
                                    placeholderTextColor: "#777777"
                                    wrapMode: TextEdit.Wrap
                                    verticalAlignment: TextEdit.AlignTop
                                    selectByMouse: true
                                    Accessible.name: "文件内容"
                                }
                            }
                            Label { text: "文件名 1–3 个字符，扩展名最多 1 个字符"; color: window.secondary; font.pixelSize: 11; Layout.topMargin: 2 }
                        }

                        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: "#e9e9e9" }
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 76
                            Layout.leftMargin: 28
                            Layout.rightMargin: 28
                            spacing: 10
                            Item { Layout.fillWidth: true }
                            Button {
                                objectName: "createFile"
                                text: "创建"
                                highlighted: true
                                Layout.preferredWidth: 108
                                Layout.preferredHeight: 32
                                enabled: window.validName(nameInput.text.trim())
                                onClicked: window.createPreviewFile()
                            }
                            Button { objectName: "cancelFile"; text: "取消"; Layout.preferredWidth: 108; Layout.preferredHeight: 32; onClicked: createDialog.close() }
                        }
                    }
                }

                onAboutToShow: {
                    nameInput.text = "new.t"
                    contentInput.clear()
                }
                onOpened: {
                    nameInput.forceActiveFocus()
                    nameInput.selectAll()
                    console.log("PREVIEW_DIALOG_OPENED")
                }
            }

            Popup {
                id: viewer
                objectName: "fileViewer"
                parent: Overlay.overlay
                width: 420
                height: 240
                x: (parent.width - width) / 2
                y: (parent.height - height) / 2
                modal: true
                popupType: Popup.Item
                topPadding: 24
                bottomPadding: 24
                leftPadding: 24
                rightPadding: 24
                topInset: 0
                bottomInset: 0
                leftInset: 0
                rightInset: 0
                enter: PanelEnter {}
                exit: Transition {}
                background: Rectangle { radius: 8; color: "#fcfcfc"; border.color: "#d5d5d5" }
                contentItem: ColumnLayout {
                    spacing: 16
                    Label { text: window.selectedName; font.pixelSize: 20; font.weight: Font.DemiBold; color: window.ink }
                    TextArea { id: previewText; readOnly: true; wrapMode: TextEdit.Wrap; Layout.fillWidth: true; Layout.fillHeight: true; color: window.ink }
                    Button { text: "关闭"; Layout.alignment: Qt.AlignRight; onClicked: viewer.close() }
                }
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: window.visibility === Window.Maximized ? 0 : 8
            color: "transparent"
            border.color: "#26000000"
            z: 10
        }
    }

    function createPreviewFile() {
        const name = nameInput.text.trim()
        if (!validName(name))
            return
        files = files.concat({ folder: folderName, name: name, content: contentInput.text })
        searchField.clear()
        window.selectedName = name
        window.statusMessage = "已创建 " + name
        createDialog.close()
        console.log("PREVIEW_CREATED " + name)
    }

    function validName(name: string): bool {
        return /^[^\s.\\/]{1,3}(\.[^\s.\\/])?$/.test(name)
                && !files.some(file => file.folder === folderName && file.name === name)
    }

    function openFolder(folder: string) {
        folderName = folder
        selectedName = ""
        statusMessage = ""
        searchField.clear()
    }
}
