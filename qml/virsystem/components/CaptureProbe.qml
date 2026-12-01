import QtQuick

// 验收专用抓图组件：仅当传入 --capture-dir=... 时启用，默认不创建任何可见内容。
Item {
    id: root

    property Item target: null
    property string fileName: ""
    property bool active: true

    readonly property string outputDir: {
        var args = Qt.application.arguments
        for (var i = 0; i < args.length; ++i) {
            var arg = String(args[i])
            if (arg.indexOf("--capture-dir=") === 0)
                return arg.substring("--capture-dir=".length)
        }
        return ""
    }

    width: 0
    height: 0
    visible: false

    function grab() {
        if (!target || fileName.length === 0 || outputDir.length === 0)
            return
        target.grabToImage(function(result) {
            var path = outputDir + "/" + fileName
            if (result.saveToFile(path))
                console.log("CAPTURE_SAVED " + fileName)
            else
                console.log("CAPTURE_FAIL " + fileName)
        })
    }

    Timer {
        interval: 1200
        repeat: false
        running: root.active && root.target !== null && root.outputDir.length > 0
        onTriggered: root.grab()
    }
}
