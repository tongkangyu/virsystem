import QtQuick

// 阶段 0 玻璃采样背板：独立于 GlassSurface，避免 ShaderEffectSource 自捕获。
// 主 ApplicationWindow 的 background 也必须使用它，确保覆盖 header。
Item {
    id: root

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.darkMode ? "#0b131a" : "#f7fafc" }
            GradientStop { position: 0.45; color: Theme.darkMode ? "#163342" : "#e3f0f4" }
            GradientStop { position: 1.0; color: Theme.darkMode ? "#1c2230" : "#eef2f4" }
        }
    }

    Rectangle {
        width: parent.width * 0.55
        height: parent.height * 0.55
        x: -width * 0.2
        y: -height * 0.25
        radius: width * 0.5
        color: Theme.darkMode ? "#1f5d6b" : "#9ed8df"
        opacity: 0.35
    }

    Rectangle {
        width: parent.width * 0.45
        height: parent.height * 0.45
        x: parent.width - width * 0.55
        y: parent.height - height * 0.45
        radius: width * 0.5
        color: Theme.darkMode ? "#3a2b55" : "#c9d6f2"
        opacity: 0.35
    }
}
