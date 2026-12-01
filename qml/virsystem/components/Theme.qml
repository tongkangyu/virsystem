pragma Singleton
import QtQuick

// 阶段 1 设计系统唯一状态源。五个窗口只读这里的颜色、间距、字体和动效 token；
// Application.styleHints.colorScheme 由主入口根据 darkMode 单向同步。
QtObject {
    property bool darkMode: false
    property bool glassEnabled: true
    property bool reduceMotion: false

    // 中性表面按层级提亮；深色窗口底为炭黑，不使用大面积蓝紫。
    readonly property color headerSurface: darkMode ? "#171717" : "#f3f3f3"
    readonly property color canvas: darkMode ? "#181818" : "#f3f3f3"
    readonly property color panel: darkMode ? "#202020" : "#fafafa"
    readonly property color surface: darkMode ? "#242424" : "#ffffff"
    readonly property color surfaceAlt: darkMode ? "#2a2a2a" : "#f1f1f1"
    readonly property color buttonSurface: darkMode ? "#323232" : "#dedede"
    readonly property color fileList: darkMode ? "#1d1d1d" : "#ffffff"
    readonly property color rowAlt: darkMode ? "#252525" : "#f7f7f7"
    readonly property color dialogSurface: darkMode ? "#2d2d2d" : "#fafafa"
    readonly property color line: darkMode ? "#3a3a3a" : "#e5e5e5"
    readonly property color ink: darkMode ? "#f2f2f2" : "#1b1b1b"
    readonly property color muted: darkMode ? "#b8b8b8" : "#646464"
    readonly property color secondary: muted

    readonly property color accent: darkMode ? "#4cc2ff" : "#0067c0"
    readonly property color accentFill: "#0067c0"
    readonly property color accentText: "#ffffff"
    readonly property color success: darkMode ? "#6ccb8f" : "#146c3f"
    readonly property color warning: darkMode ? "#f0b45e" : "#8a4f00"
    readonly property color danger: darkMode ? "#ff8a80" : "#a11a12"
    readonly property color info: darkMode ? "#5cc8d7" : "#066a75"

    readonly property color selection: darkMode ? "#363636" : "#eaf3fc"
    readonly property color selectionText: darkMode ? "#ffffff" : "#1b1b1b"
    readonly property color focusRing: darkMode ? "#7fd4ff" : "#0067c0"
    readonly property color focusRingOnAccent: "#ffffff"
    readonly property color focusRingOnDanger: "#ffffff"

    readonly property color windowGradientTop: darkMode ? "#181818" : "#eef4fb"
    readonly property color windowGradientBottom: darkMode ? "#1d1d1d" : "#f3f3f3"

    readonly property int spacing4: 4
    readonly property int spacing8: 8
    readonly property int spacing12: 12
    readonly property int spacing16: 16
    readonly property int spacing24: 24

    readonly property int radiusSmall: 4
    readonly property int radius: 8
    readonly property int radiusLarge: 12
    readonly property int titleBarHeight: 46
    readonly property int controlHeight: 32
    readonly property int blurMargin: 32

    readonly property string fontFamily: "Microsoft YaHei UI"
    readonly property string numericFontFamily: "Consolas"
    readonly property int fontWindowTitle: 17
    readonly property int fontTitle: 20
    readonly property int fontHeading: 15
    readonly property int fontBody: 13
    readonly property int fontCaption: 11
    readonly property int fontNumeric: 13

    readonly property int durationFast: 120
    readonly property int durationNormal: 180
    readonly property int durationSlow: 260
    readonly property int durationPanel: 320
    readonly property int motionFast: durationFast
    readonly property int motionNormal: durationNormal
    readonly property int easeStandard: Easing.OutCubic
    readonly property int easeEmphasized: Easing.OutQuart
    readonly property int easeExit: Easing.InCubic
    readonly property int easeBack: Easing.OutBack

    readonly property real springSpring: 3.0
    readonly property real springDamping: 0.30
    readonly property real springEpsilon: 0.001
}
