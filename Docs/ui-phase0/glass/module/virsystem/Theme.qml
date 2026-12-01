pragma Singleton
import QtQuick

// 阶段 0 最小 Theme 单例：只验证单例注册、深浅色和玻璃/动效开关。
// 完整设计 token 属于阶段 1，不在这里扩展。
QtObject {
    property bool darkMode: false
    property bool glassEnabled: true
    property bool reduceMotion: false

    readonly property color canvas: darkMode ? "#11181f" : "#eef2f4"
    readonly property color panel: darkMode ? "#202a33" : "#ffffff"
    readonly property color line: darkMode ? "#3a4650" : "#d5dce1"
    readonly property color ink: darkMode ? "#e6edf3" : "#18212b"
    readonly property color muted: darkMode ? "#9ba8b4" : "#66727d"
    readonly property color accent: "#0067c0"
    readonly property int radius: 8
}
