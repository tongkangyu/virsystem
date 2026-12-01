import QtQuick

// 应用内静态采样背板。调用方用 anchors.margins: -Theme.blurMargin 向窗口外扩，
// 让贴边标题栏也有真实 overscan；窗口可见区域仍由内容层裁切。
Item {
    id: root

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.darkMode ? "#181818" : "#dedede" }
            GradientStop { position: 0.55; color: Theme.darkMode ? Theme.surface : "#f4f4f4" }
            GradientStop { position: 1.0; color: Theme.darkMode ? Theme.fileList : "#e8e8e8" }
        }
    }

    Rectangle {
        width: Math.max(parent.width * 0.55, 420)
        height: width
        x: -width * 0.28
        y: -height * 0.55
        radius: width / 2
        color: Theme.darkMode ? "#626262" : "#9e9e9e"
        opacity: 0.58
        rotation: -20
    }

    // Keep one low-contrast shape in the titlebar sampling band so glass has
    // visible material variation without turning the data surface decorative.
    Rectangle {
        width: Math.max(parent.width * 0.42, 360)
        height: 96
        x: parent.width * 0.18
        y: Theme.blurMargin + 6
        radius: 48
        rotation: -12
        color: Theme.darkMode ? "#686868" : "#a4a4a4"
        opacity: 0.60
    }

    Rectangle {
        width: Math.max(parent.width * 0.65, 520)
        height: parent.height * 0.55
        x: parent.width - width * 0.72
        y: -height * 0.55
        radius: height / 2
        color: Theme.darkMode ? "#4a4a4a" : "#b4b4b4"
        opacity: 0.62
    }

    Rectangle {
        width: Math.max(parent.width * 0.7, 560)
        height: 180
        x: 40
        y: parent.height * 0.32
        radius: 90
        rotation: -32
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.darkMode ? "#383838" : "#c9c9c9" }
            GradientStop { position: 1.0; color: Theme.darkMode ? Theme.surfaceAlt : "#eeeeee" }
        }
        opacity: 0.5
    }
}
