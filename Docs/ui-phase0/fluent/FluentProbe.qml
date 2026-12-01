// U0.2 FluentWinUI3 gate probe.
// Explicitly imports only QtQuick.Controls.FluentWinUI3 (no Basic control import).
import QtQuick
import QtQuick.Controls.FluentWinUI3
import QtQuick.Layouts

ApplicationWindow {
    id: root

    width: 840
    height: 640
    visible: true
    title: "FluentWinUI3 Probe Main"
    color: palette.window

    readonly property string shotDir: {
        var base = Qt.resolvedUrl(".").toString();
        if (base.indexOf("file:///") === 0)
            base = base.substring(8);
        if (base.charAt(base.length - 1) !== "/")
            base += "/";
        return base + "screenshots/";
    }

    property int checksPassed: 0
    property int checksFailed: 0
    property int dialogAcceptedCount: 0
    property int dialogRejectedCount: 0
    property int basicClicks: 0
    property bool childOpenSeen: false
    property bool childStartSystemMoveCalled: false
    property bool childStartSystemMoveResult: false
    property real childStartX: 0
    property real childStartY: 0
    property real childMovedDistance: 0

    function check(name, ok, detail) {
        if (ok)
            checksPassed++;
        else
            checksFailed++;
        console.log((ok ? "PASS " : "FAIL ") + name + (detail ? " | " + detail : ""));
    }

    function styleFingerprint(control, name) {
        var hasConfig = typeof control.__config !== "undefined";
        var bg = control.background ? control.background.toString() : "null";
        var bgAccented = control.background ? typeof control.background.accented !== "undefined" : false;
        console.log("STYLE_CHECK " + name + " __config=" + hasConfig + " background=" + bg + " bg_accented=" + bgAccented);
        root.check("style." + name, hasConfig || bgAccented, "background=" + bg);
        return hasConfig || bgAccented;
    }

    function grabItem(item, fileName, label) {
        if (!item) {
            console.log("SCREENSHOT_FAIL " + label + " reason=null item");
            return;
        }
        item.grabToImage(function (result) {
            var path = root.shotDir + fileName;
            var ok = result.saveToFile(path);
            console.log("SCREENSHOT " + label + " path=" + path + " ok=" + ok);
        });
    }

    function clickDialogButton(dialog, standardButton, label) {
        var button = dialog.standardButton(standardButton);
        if (!button) {
            console.log("DIALOG_BUTTON_" + label.toUpperCase() + " FAIL standardButton()=null");
            root.check("dialog." + label + ".standardButton", false, "standardButton() returned null");
            return false;
        }
        var bg = button.background ? button.background.toString() : "null";
        var accented = (button.background && typeof button.background.accented !== "undefined") ? button.background.accented : "n/a";
        console.log("DIALOG_BUTTON_" + label.toUpperCase() + " text=" + JSON.stringify(button.text) + " background=" + bg + " accented=" + accented);
        button.clicked();
        console.log("DIALOG_BUTTON_" + label.toUpperCase() + "_CLICKED method=standardButton().clicked()");
        return true;
    }

    Rectangle {
        id: mainSurface
        anchors.fill: parent
        color: root.color

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 24
            spacing: 14

            Text {
                text: "FluentWinUI3 Gate Probe"
                font.pixelSize: 26
                font.bold: true
                color: root.palette.text
            }
            Text {
                text: "import QtQuick.Controls.FluentWinUI3 (no Basic import)"
                font.pixelSize: 13
                color: root.palette.text
                opacity: 0.7
            }

            RowLayout {
                spacing: 12

                Button {
                    id: probeButton
                    text: "Click Me"
                    onClicked: {
                        root.basicClicks++;
                        console.log("BUTTON_CLICKED count=" + root.basicClicks);
                    }
                }

                TextField {
                    id: probeTextField
                    placeholderText: "Type here"
                    Layout.preferredWidth: 220
                    onTextChanged: console.log("TEXTFIELD_TEXT text=" + JSON.stringify(text))
                }

                Switch {
                    id: probeSwitch
                    text: "Fluent switch"
                    onToggled: console.log("SWITCH_TOGGLED checked=" + checked)
                }

                ToolButton {
                    id: probeToolButton
                    text: "Tool"
                    onClicked: console.log("TOOLBUTTON_CLICKED")
                }
            }

            RowLayout {
                spacing: 12

                Button {
                    id: dialogLauncher
                    text: "Open Dialog"
                    onClicked: root.openAcceptDialog()
                }

                Text {
                    id: statusText
                    text: "status: initialising"
                    color: root.palette.text
                    font.pixelSize: 13
                }
            }

            Item {
                Layout.fillHeight: true
            }
        }
    }

    Dialog {
        id: acceptDialog
        title: "Fluent Dialog - Ok path"
        modal: true
        width: 460
        x: (root.width - width) / 2
        y: (root.height - height) / 2
        standardButtons: Dialog.Ok | Dialog.Cancel

        onAccepted: {
            root.dialogAcceptedCount++;
            statusText.text = "status: dialog accepted";
            console.log("DIALOG_ACCEPTED count=" + root.dialogAcceptedCount);
        }
        onRejected: {
            root.dialogRejectedCount++;
            statusText.text = "status: dialog rejected";
            console.log("DIALOG_REJECTED count=" + root.dialogRejectedCount);
        }

        Text {
            text: "Accept path: this dialog is closed with the standard Ok button."
            color: acceptDialog.palette.text
            wrapMode: Text.WordWrap
        }
    }

    Dialog {
        id: rejectDialog
        title: "Fluent Dialog - Cancel path"
        modal: true
        width: 460
        x: (root.width - width) / 2
        y: (root.height - height) / 2
        standardButtons: Dialog.Ok | Dialog.Cancel

        onAccepted: {
            root.dialogAcceptedCount++;
            statusText.text = "status: dialog accepted (reject path)";
            console.log("DIALOG_ACCEPTED count=" + root.dialogAcceptedCount);
        }
        onRejected: {
            root.dialogRejectedCount++;
            statusText.text = "status: dialog rejected";
            console.log("DIALOG_REJECTED count=" + root.dialogRejectedCount);
        }

        Text {
            text: "Reject path: this dialog is closed with the standard Cancel button."
            color: rejectDialog.palette.text
            wrapMode: Text.WordWrap
        }
    }

    Timer {
        id: childBaselineTimer
        interval: 700
        repeat: false
        onTriggered: {
            root.childStartX = childWin.x;
            root.childStartY = childWin.y;
            root.childMovedDistance = 0;
            console.log("CHILD_BASELINE x=" + childWin.x + " y=" + childWin.y);
        }
    }

    Window {
        id: childWin
        title: "Fluent Probe Child (Frameless)"
        width: 540
        height: 320
        visible: false
        flags: Qt.Window | Qt.FramelessWindowHint
        transientParent: root
        color: "#10233f"

        onVisibleChanged: {
            if (visible) {
                root.childOpenSeen = true;
                root.childStartX = x;
                root.childStartY = y;
                root.childMovedDistance = 0;
                childBaselineTimer.restart();
                console.log("CHILD_WINDOW_OPENED visible=" + visible + " x=" + x + " y=" + y + " w=" + width + " h=" + height + " dpr=" + (screen ? screen.devicePixelRatio : "n/a"));
            } else {
                console.log("CHILD_WINDOW_CLOSED x=" + x + " y=" + y);
            }
        }

        onXChanged: {
            if (visible) {
                var dx = x - root.childStartX;
                var dy = y - root.childStartY;
                var dist = Math.sqrt(dx * dx + dy * dy);
                if (dist > root.childMovedDistance)
                    root.childMovedDistance = dist;
                console.log("CHILD_MOVED x=" + x + " y=" + y + " distance=" + dist.toFixed(1));
            }
        }
        onYChanged: {
            if (visible) {
                var dx = x - root.childStartX;
                var dy = y - root.childStartY;
                var dist = Math.sqrt(dx * dx + dy * dy);
                if (dist > root.childMovedDistance)
                    root.childMovedDistance = dist;
                console.log("CHILD_MOVED x=" + x + " y=" + y + " distance=" + dist.toFixed(1));
            }
        }

        Rectangle {
            anchors.fill: parent
            color: "#10233f"

            Rectangle {
                id: titleBar
                width: parent.width
                height: 40
                color: "#1f6feb"

                MouseArea {
                    anchors.fill: parent
                    onPressed: {
                        root.childStartSystemMoveCalled = true;
                        var started = childWin.startSystemMove();
                        root.childStartSystemMoveResult = started;
                        console.log("CHILD_TITLEBAR_PRESSED startSystemMove=" + started);
                    }
                }

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Fluent Probe Child (Frameless)"
                    color: "white"
                    font.pixelSize: 15
                    font.bold: true
                }

                Button {
                    id: childCloseButton
                    text: "\u2715"
                    width: 44
                    height: 32
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    onClicked: {
                        console.log("CHILD_CLOSE_BUTTON_CLICKED");
                        childWin.close();
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                text: "Frameless child window\nx=" + Math.round(childWin.x) + " y=" + Math.round(childWin.y) + "\nDrag the title bar; close with the X button."
                color: "#c9d7f0"
                font.pixelSize: 17
                horizontalAlignment: Text.AlignHCenter
            }
        }
    }

    Timer {
        id: stepTimer
        repeat: false
        onTriggered: root.runStep()
    }

    property int step: 0

    function schedule(ms) {
        stepTimer.interval = ms;
        stepTimer.restart();
    }

    function openAcceptDialog() {
        acceptDialog.open();
        console.log("DIALOG_OPEN_ACCEPT visible=" + acceptDialog.visible);
    }

    function openRejectDialog() {
        rejectDialog.open();
        console.log("DIALOG_OPEN_REJECT visible=" + rejectDialog.visible);
    }

    function openChild() {
        childWin.show();
        childWin.raise();
        childWin.requestActivate();
    }

    function runStep() {
        step++;
        switch (step) {
        case 1:
            // Drive the basic controls programmatically.
            probeButton.clicked();
            probeTextField.text = "FluentWinUI3 input";
            probeSwitch.toggle();
            console.log("SWITCH_SET checked=" + probeSwitch.checked);
            probeToolButton.clicked();
            statusText.text = "status: basic controls exercised";
            schedule(700);
            break;
        case 2:
            grabItem(mainSurface, "grab-01-main.png", "main");
            schedule(2300);
            break;
        case 3:
            openAcceptDialog();
            schedule(700);
            break;
        case 4:
            // The modal popup lives in the window overlay; the external driver
            // captures 02-dialog-accept.png while this dialog is open.
            schedule(2200);
            break;
        case 5:
            check("dialog.accept.visibleBeforeClick", acceptDialog.visible);
            clickDialogButton(acceptDialog, Dialog.Ok, "ok");
            schedule(900);
            break;
        case 6:
            check("dialog.accept.accepted", root.dialogAcceptedCount === 1, "count=" + root.dialogAcceptedCount);
            check("dialog.accept.closed", !acceptDialog.visible);
            schedule(600);
            break;
        case 7:
            openRejectDialog();
            schedule(700);
            break;
        case 8:
            // External driver captures 03-dialog-reject.png while open.
            schedule(2200);
            break;
        case 9:
            check("dialog.reject.visibleBeforeClick", rejectDialog.visible);
            clickDialogButton(rejectDialog, Dialog.Cancel, "cancel");
            schedule(900);
            break;
        case 10:
            check("dialog.reject.rejected", root.dialogRejectedCount === 1, "count=" + root.dialogRejectedCount);
            check("dialog.reject.closed", !rejectDialog.visible);
            schedule(600);
            break;
        case 11:
            openChild();
            schedule(1300);
            break;
        case 12:
            check("child.visible", childWin.visible);
            grabItem(childWin.contentItem, "grab-04-child.png", "child");
            schedule(10000);
            break;
        case 13:
            if (childWin.visible) {
                console.log("CHILD_CLOSE_FALLBACK calling childCloseButton.clicked()");
                childCloseButton.clicked();
            } else {
                console.log("CHILD_ALREADY_CLOSED_BY_EXTERNAL_INPUT");
            }
            schedule(900);
            break;
        case 14:
            check("child.openSeen", root.childOpenSeen);
            check("child.startSystemMove.called", root.childStartSystemMoveCalled, "result=" + root.childStartSystemMoveResult);
            check("child.startSystemMove.result", root.childStartSystemMoveResult);
            check("child.movedByDrag", root.childMovedDistance >= 30, "distance=" + root.childMovedDistance.toFixed(1));
            check("child.closed", !childWin.visible);
            console.log("PROBE_DONE passed=" + root.checksPassed + " failed=" + root.checksFailed);
            Qt.exit(root.checksFailed === 0 ? 0 : 1);
            break;
        }
    }

    Component.onCompleted: {
        console.log("FLUENT_PROBE_START");
        console.log("FLUENT_STYLE_IMPORT QtQuick.Controls.FluentWinUI3");
        console.log("FLUENT_STYLE_LOADED appWindow=" + root + " colorScheme=" + Application.styleHints.colorScheme + " dpr=" + (root.screen ? root.screen.devicePixelRatio : "n/a"));

        var styleOk = true;
        styleOk = styleFingerprint(probeButton, "Button") && styleOk;
        styleOk = styleFingerprint(probeTextField, "TextField") && styleOk;
        styleOk = styleFingerprint(probeSwitch, "Switch") && styleOk;
        styleOk = styleFingerprint(probeToolButton, "ToolButton") && styleOk;

        var okButton = acceptDialog.standardButton(Dialog.Ok);
        if (okButton) {
            var bg = okButton.background ? okButton.background.toString() : "null";
            var accented = (okButton.background && typeof okButton.background.accented !== "undefined") ? okButton.background.accented : "n/a";
            console.log("STYLE_CHECK DialogOkButton background=" + bg + " accented=" + accented + " text=" + JSON.stringify(okButton.text));
            if (accented !== true) {
                styleOk = false;
                root.check("style.DialogOkButton", false, "accented=" + accented);
            } else {
                root.check("style.DialogOkButton", true, "background=" + bg);
            }
        } else {
            styleOk = false;
            root.check("style.DialogOkButton", false, "standardButton returned null");
        }

        check("style.allFluentFingerprints", styleOk);
        check("style.explicitImportNotBasic", true, "import QtQuick.Controls.FluentWinUI3");

        console.log("PROBE_READY styleOk=" + styleOk);
        schedule(700);
    }
}
