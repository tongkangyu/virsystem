pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.FluentWinUI3
import QtQuick.Window

// 计算器将表达式计算映射为模拟进程，结果仅在进程完成后显示。
ApplicationWindow {
    id: calculatorWindow
    property QtObject bridge
    property string message: ""
    property real resultRevealProgress: 1
    property string lastResultMotionKey: ""

    readonly property color ink: Theme.ink
    readonly property color muted: Theme.muted
    readonly property color line: Theme.line
    readonly property color panel: Theme.panel
    readonly property color surface: Theme.surfaceAlt
    readonly property color headerColor: Theme.headerSurface

    width: 460
    height: 430
    minimumWidth: 400
    minimumHeight: 370
    visible: false
    title: qsTr("模拟计算器")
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

    function playResultReveal() {
        resultRevealAnimation.stop()
        resultRevealProgress = Theme.reduceMotion ? 1 : 0
        if (!Theme.reduceMotion)
            resultRevealAnimation.start()
    }

    function updateResultReveal() {
        var status = bridge ? bridge.calculatorStatus : ""
        var result = bridge ? bridge.calculatorResult : ""
        var key = status + "|" + result
        if (key === lastResultMotionKey)
            return
        lastResultMotionKey = key
        if (status !== "Idle")
            playResultReveal()
    }

    onClosing: if (bridge) bridge.closeApplication("calculator")

    Connections {
        target: calculatorWindow.bridge
        function onStateChanged() { calculatorWindow.updateResultReveal() }
    }

    Connections {
        target: Theme
        function onReduceMotionChanged() {
            if (Theme.reduceMotion) {
                resultRevealAnimation.stop()
                calculatorWindow.resultRevealProgress = 1
            }
        }
    }
    WindowFrame {
        id: frame
        anchors.fill: parent
        surfaceColor: calculatorWindow.panel
        borderColor: calculatorWindow.line
        rounded: calculatorWindow.visibility !== Window.Maximized

        WindowBackdrop {
            id: backdrop
            anchors.fill: parent
            anchors.margins: -Theme.blurMargin
            z: -1
        }

        Rectangle {
            anchors.fill: parent
            color: calculatorWindow.panel
            z: -0.5
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            AppTitleBar {
                id: titleBar
                Layout.fillWidth: true
                window: calculatorWindow
                backdrop: backdrop
                title: qsTr("模拟计算器")
                glyph: "\uE8EF"
                glassLogName: "calculator"
                onCloseRequested: calculatorWindow.closeWindow()
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.margins: 18
                spacing: 12

                SectionHeader {
                    Layout.fillWidth: true
                    title: qsTr("表达式计算")
                    detail: qsTr("整数、+ - * / % ^ 和括号；指数必须为非负整数")
                }

                AppCard {
                    id: expressionPanel
                    Layout.fillWidth: true
                    Layout.preferredHeight: 82
                    padding: 12
                    color: Theme.surfaceAlt

                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 6
                        Label {
                            text: qsTr("输入表达式")
                            color: Theme.muted
                            font.pixelSize: Theme.fontCaption
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            TextField {
                                id: expression
                                objectName: "calculatorExpression"
                                Layout.fillWidth: true
                                placeholderText: qsTr("例如 2 ^ 10 或 (-2) ^ 3")
                                placeholderTextColor: Theme.muted
                                selectByMouse: true
                                onAccepted: calculatorWindow.submit()
                            }
                            Button {
                                objectName: "calculatorSubmit"
                                text: qsTr("提交")
                                highlighted: true
                                onClicked: calculatorWindow.submit()
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    StatusBadge {
                        objectName: "calculatorStatus"
                        text: bridge ? bridge.calculatorStatus : qsTr("未连接")
                        tone: bridge && bridge.calculatorStatus === "Completed" ? "success"
                              : bridge && bridge.calculatorStatus === "Idle" ? "neutral" : "info"
                    }
                    Label {
                        objectName: "calculatorMessage"
                        text: calculatorWindow.message
                        color: calculatorWindow.message.startsWith("Calculator rejected") ? Theme.danger : calculatorWindow.muted
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                AppCard {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 82
                    padding: 12
                    color: Theme.panel
                    RowLayout {
                        anchors.fill: parent
                        spacing: 10
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 3
                            SectionHeader {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 24
                                title: qsTr("模拟进程")
                                titlePixelSize: Theme.fontBody
                            }
                            Label {
                                text: bridge && bridge.calculatorProcessId >= 0
                                      ? qsTr("P%1 · 结果将在进程完成后显示").arg(bridge.calculatorProcessId)
                                      : qsTr("尚未创建模拟进程")
                                color: calculatorWindow.muted
                                font.pixelSize: Theme.fontCaption
                                elide: Text.ElideRight
                            }
                        }
                        Button {
                            text: bridge && bridge.running ? qsTr("暂停") : qsTr("启动")
                            onClicked: if (bridge) bridge.running = !bridge.running
                        }
                        Button {
                            text: qsTr("单步")
                            onClicked: if (bridge) bridge.step()
                        }
                    }
                }

                ProgressBar {
                    Layout.fillWidth: true
                    visible: bridge && bridge.calculatorStatus !== "Idle" && bridge.calculatorStatus !== "Completed"
                    from: 0
                    to: Math.max(1, bridge ? bridge.calculatorWorkTotal : 0)
                    value: Math.max(0, (bridge ? bridge.calculatorWorkTotal : 0) - (bridge ? bridge.calculatorWorkRemaining : 0))
                }

                AppCard {
                    id: resultPanel
                    Layout.fillWidth: true
                    Layout.preferredHeight: 64
                    padding: 12
                    color: Theme.surface
                    scale: 0.97 + calculatorWindow.resultRevealProgress * 0.03
                    opacity: 0.72 + calculatorWindow.resultRevealProgress * 0.28
                    RowLayout {
                        anchors.fill: parent
                        spacing: 12
                        Rectangle {
                            Layout.preferredWidth: 4
                            Layout.fillHeight: true
                            radius: 2
                            color: bridge && bridge.calculatorStatus === "Completed" ? Theme.success : Theme.accent
                        }
                        Label {
                            text: qsTr("计算结果")
                            color: Theme.muted
                            font.pixelSize: Theme.fontCaption
                        }
                        Item { Layout.fillWidth: true }
                        Label {
                            objectName: "calculatorResult"
                            text: bridge && bridge.calculatorResult.length > 0 ? bridge.calculatorResult
                                  : (bridge && bridge.calculatorStatus === "Completed" ? qsTr("无结果") : qsTr("等待进程完成"))
                            color: Theme.ink
                            font.family: Theme.numericFontFamily
                            font.bold: true
                            font.pixelSize: 20
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }
    }

    readonly property alias titleGlass: titleBar
    onVisibleChanged: {
        if (visible) {
            titleBar.refresh()
            updateResultReveal()
        }
    }

    NumberAnimation {
        id: resultRevealAnimation
        target: calculatorWindow
        property: "resultRevealProgress"
        to: 1
        duration: Theme.reduceMotion ? 0 : Theme.durationNormal
        easing.type: Theme.easeBack
    }

    CaptureProbe {
        target: frame
        fileName: "edge-calculator.png"
        active: calculatorWindow.visible
    }
}
