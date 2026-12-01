# UI 阶段 0 完成报告（技术门禁）

- 日期：2026-11-30
- 范围：`Docs/UI_REDESIGN_BACKLOG.md` 的 U0.1–U0.5
- 结论：**阶段 0 通过（第 3 轮审核）；允许进入阶段 1**
- 未开始阶段 1 及之后的 UI 重构
- 未 commit、未 push

## 1. 环境

| 项目 | 值 |
| --- | --- |
| OS | Windows 11 专业版 10.0.26300 |
| 显示器 | 1920×1080，系统缩放 125% |
| Qt | Qt 6.9.3 MSVC 2022 64-bit |
| Qt 路径 | `C:\Qt\6.9.3\msvc2022_64` |
| CMake | 3.30.5 |
| 编译器 | MSVC 19.44.35230.0 |
| 构建目录 | `C:\Users\19370\AppData\Local\Temp\opencode\virsystem-phase0-build` |
| 隔离运行目录 | `C:\Users\19370\AppData\Local\Temp\opencode\virsystem-phase0-run` |

构建命令：

```powershell
& C:\Qt\Tools\CMake_64\bin\cmake.exe -S . -B C:\Users\19370\AppData\Local\Temp\opencode\virsystem-phase0-build `
  -G "Visual Studio 17 2022" -A x64 -DCMAKE_PREFIX_PATH="C:\Qt\6.9.3\msvc2022_64"
& C:\Qt\Tools\CMake_64\bin\cmake.exe --build C:\Users\19370\AppData\Local\Temp\opencode\virsystem-phase0-build --config Debug
```

构建结果：**exit 0**。

## 2. U0.1 基线截图 — PASS

- 运行当前程序（未改 UI）并截取 5 个界面：
  - `baseline/01-main.png`
  - `baseline/01-main-full.png`（放大窗口补充截图）
  - `baseline/02-file-manager.png`
  - `baseline/03-calculator.png`
  - `baseline/04-cpu-control.png`
  - `baseline/05-disk-scheduler.png`
- 截图脚本：`baseline/capture-baseline.ps1`
- 运行工作目录为临时目录；项目 `disk.img` 未改变。
- 子目录说明：`baseline/README.md`。
- 基线窗口：主窗口物理 1493×897（QML 1180×680，125% DPI）；四个子窗口分别为 950×650、575×488、900×775、1025×850。

记录的视觉问题：

- 三栏密度高，应用按钮和卡片形成多个大色块；
- 青/橙/红/绿装饰色同时出现，语义色与装饰色混用；
- 主界面在 125% 缩放下工作区需要纵向滚动，默认截图底部被截断；
- 原生标题栏与子窗口无边框标题栏风格不统一；
- 字体层级、间距、焦点提示不统一。

## 3. U0.2 FluentWinUI3 技术门禁 — PASS

证据目录：`fluent/`

- qml.exe 退出码：**0**
- 检查结果：`PROBE_DONE passed=19 failed=0`
- 关键日志：`fluent/run.log`、`fluent/driver.log`
- 说明：`fluent/README.md`

验证内容：

- 显式 `import QtQuick.Controls.FluentWinUI3`，没有 Basic import；
- ApplicationWindow、Button、TextField、Switch、ToolButton、Dialog 全部加载并实际触发；
- Button/TextField/Switch/ToolButton/Dialog 的背景类型命中 Fluent 实现（`ButtonBackground_QMLTYPE`、`StyleImage_QMLTYPE` 等），不是 Basic；
- Dialog 通过 `standardButton(Dialog.Ok).clicked()` 和 `standardButton(Dialog.Cancel).clicked()` 实际触发 accepted/rejected；
- 无边框子 Window 打开、`startSystemMove()`、鼠标拖动、关闭按钮均实际验证：
  - 拖动前 `x=498 y=248`，拖动后 `x=648 y=348`；
  - Windows 物理坐标 `623,310 → 810,435`；
- 截图：`screenshots/01-main.png`、`02-dialog-accept.png`、`03-dialog-reject.png`、`04-child-window.png`、`05-child-after-drag.png`。

结论：FluentWinUI3 可作为阶段 1 的基础风格，不需要回退 Basic。

## 4. U0.3 Theme 与玻璃最小原型 — PASS（原型）

证据目录：`glass/`

### 4.1 Theme 单例与构建

- 新增 `Theme.qml`，`pragma Singleton`；
- `CMakeLists.txt` 在 `qt_add_qml_module` 前设置：

```cmake
set_source_files_properties(qml/virsystem/components/Theme.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
```

- 构建输出 `virsystem/qmldir` 包含：

```text
singleton Theme 254.0 Theme.qml
Phase0Backdrop 254.0 Phase0Backdrop.qml
Phase0GlassSurface 254.0 Phase0GlassSurface.qml
```

### 4.2 GlassSurface 实现

- `Phase0Backdrop.qml`：独立、不可交互的静态 QML 背板；
- `Phase0GlassSurface.qml`：`ShaderEffectSource` + `MultiEffect` 真实模糊；
- `recursive: false`；
- `live: false`，通过 `refreshRequested` 信号触发 `scheduleUpdate()`；
- `sourceRect` 用 `mapToItem()` 映射到背板坐标，并扩展模糊边距；
- 扩展区域钳制到 `sourceItem` 边界内；空交集返回 0×0 并停用 Loader；
- 监听 `sourceItem.width/height` 变化并触发刷新；Dialog 在 `onOpened` 时调用 `Qt.callLater(dialogGlass.refresh)`；
- 效果层按 `sourceRect` 的真实尺寸绘制，再用 `sourceOffset` 偏移、由目标 `clip` 裁回标题栏；不再用 `anchors.fill` 把 88px 采样压进 56px；
- 玻璃关闭后 `Loader.active=false`，不创建效果对象；
- 纯色 fallback 始终可用。

### 4.3 运行证据

运行命令（使用构建输出模块的运行时副本，因为 `qml.exe` 无法直接加载 `prefer :/qt/qml/...` 资源路径）：

```powershell
qml.exe -I Docs/ui-phase0/glass/runtime-module Docs/ui-phase0/glass/GlassProbe.qml
```

- qml.exe 退出码：**0**
- 日志：`glass/stderr-builtmodule.log`
- 子目录说明：`glass/README.md`
- 主头部 `sourceRect = QRectF(0, 0, 960, 88)`（960×56 目标 + 32px 下侧 overscan）；目标区 `QRectF(0, 0, 960, 56)`，offset `0,0`，`captureValid=true`；
- 子窗口 `sourceRect = QRectF(0, 0, 460, 80)`（460×48 目标 + 32px 下侧 overscan）；目标区 `QRectF(0, 0, 460, 48)`，offset `0,0`，`captureValid=true`；
- 窗口尚未显示时子窗口采样区为 `QRectF(0, 0, 0, 0)`、`captureValid=false`，Loader 不创建效果对象；
- `HEADER_REFRESH_COUNT=9`、`CHILD_REFRESH_COUNT=7`，证明 `scheduleUpdate()` 被多次触发；
- 刷新探针 `GlassRefreshProbe.qml`（RefreshCount 为“刷新请求数”，不是捕获完成信号）：
  - 初始 `target=(0,0,800,56)`、`source=(0,0,800,88)`、valid=true；
  - 非零目标完全移出背板：`source=(0,0,0,0)`、`captureValid=false`、`effectActive=false`；
  - 主题变化：refreshCount=10，头部像素 70000/70000 变化；
  - 仅改高度（520→620，宽度/采样矩形不变）：refreshCount=11，`refresh-after-theme` vs `refresh-after-height` 仍为 52572/70000 像素变化；
  - 再改宽度（800→900）：refreshCount=15，采样图 `1000×70→1125×70`；
  - Dialog 首次打开：目标 `(24,63,372,93)`、采样 `(0,31,428,157)`、valid=true、refreshCount=15；
  - Dialog 重开：累计 refreshCount=25，`refresh-dialog.png` vs `refresh-dialog-reopen.png` 53940/53940 像素变化；这次对比同时改变了主题和 Dialog tint，见 `glass/refresh-check.log`。
- `GLASS_OFF_EFFECT_ACTIVE=false`，`GLASS_ON_EFFECT_ACTIVE=true`，证明 Loader 关闭/启用；
- 无递归捕获、无 ReferenceError、无 QML 属性错误；
- 边缘透明度检查：`header-glass.png` 和 `child-glass.png` 采样边缘 `minAlpha=255`、`nonOpaqueEdge=0`；`header-fallback.png` 为半透明纯色回退（`alpha=235`，视觉可读）。结果见 `glass/edge-check.log`。

截图：

- 主顶部栏玻璃：`glass/header-glass.png`
- 纯色 fallback：`glass/header-fallback.png`
- 无边框子窗口标题栏：`glass/child-glass.png`
- 文件管理器风格“新建文件”Dialog：`glass/dialog-glass.png`、`glass/file-manager-dialog.png`
- Dialog 打开时的主窗口叠加截图：`glass/probe-dialog-overlay.png`

### 4.4 交互验证

`glass/test-interactions.ps1` 使用 Win32 真实鼠标事件：

- 子窗口拖动：
  - 物理坐标 `673,348 → 743,388`（+70,+40）；
  - QML 日志 `CHILD_DRAG_PRESSED x=372 y=24`；
  - `CHILD_TITLE_HOVER` 出现，说明玻璃层未拦截标题栏输入。
- 关闭按钮：`close-button=closed-window`。
- Dialog：`DIALOG_ACCEPTED` / `DIALOG_REJECTED` 均触发；Dialog 是当前窗口内的 Popup overlay，不是独立顶层窗口，因此用主窗口叠加截图记录。
- 另用 `FileManagerDialogProbe.qml` 验证文件管理器“新建文件”Dialog 结构：`file-manager-dialog.png`、`fm-dialog-overlay.png`、`FM_DIALOG_GRAB ok=true`、`FM_DIALOG_ACCEPTED`；实际 `FileManagerWindow.qml` 的 Dialog 接入留到阶段 3，不在阶段 0 修改。
- 文件管理器 Dialog 实际输入：`test-fm-dialog-input.ps1` 通过真实鼠标点击输入框、键盘输入和 UIA 标准按钮调用，日志出现 `FM_DIALOG_NAME_FOCUS=true`、`FM_DIALOG_TEXT` 非空（实际日志 `a'b'c`，SendKeys 的键盘映射）、`FM_DIALOG_ACCEPTED`；记录见 `glass/fm-dialog-input.log`。

### 4.5 说明与限制

- 真实模糊是 **QML WindowBackdrop 静态背板**的真实 `MultiEffect` 模糊，不是对实际滚动内容或 Windows 桌面的实时模糊；
- Dialog 玻璃只覆盖内容区，完整 Dialog 外观和 FileManagerWindow 实际 Dialog 要留到阶段 3；
- 顶部/侧边截图未发现透明缝或异常裁切；效果层按扩展采样区尺寸绘制并偏移，`sourceRect` 日志和 `refresh-check.log` 显示 overscan、边界钳制、主题/尺寸/Dialog 刷新生效。

## 5. U0.4 动画 API 探针 — PASS

证据目录：`spring/`

运行命令：

```powershell
qml.exe -I Docs/ui-phase0/glass/runtime-module Docs/ui-phase0/spring/SpringProbe.qml
```

- qml.exe 退出码：**0**
- 日志：`spring/stderr.log`
- 子目录说明：`spring/README.md`
- `SpringAnimation` 只使用：

```qml
spring: 3.0
damping: 0.30
epsilon: 0.001
```

- 未使用 `mass` 或 `SpringAnimation.enabled`；
- 通过 `Behavior.enabled: !Theme.reduceMotion` 控制；
- 关键结果：

```text
SPRING_SCALE_MID=0.970
SPRING_SCALE_AFTER_EXPAND=1.000
REDUCE_MOTION_IMMEDIATE_SCALE=0.920
REDUCE_MOTION_AFTER_TOGGLE_SCALE=0.920
REDUCE_MOTION_EXPAND_SCALE=1.000
SPRING_PROBE_DONE
```

- 中间帧 0.970 证明弹簧动画实际运行，不是瞬间跳变；
- 减少动效开启后，scale 立即变为目标值；
- 截图：`spring/panel.png`。

## 6. U0.5 磁盘镜像隔离 — PASS

证据目录：`isolation/`

脚本：`isolation/verify-isolation.ps1`
子目录说明：`isolation/README.md`

结果：

```text
smokeExitCode=0
projectDiskBefore=431BDD583453F993004E1F3A4BC1762B691E2F66E1F94F57D6562038DCAA3DDA
projectDiskAfter=431BDD583453F993004E1F3A4BC1762B691E2F66E1F94F57D6562038DCAA3DDA
projectDiskUnchanged=True
tempDiskExists=True
tempDiskBytes=16384
```

- 烟测从临时工作目录启动；
- 项目目录 `disk.img` 哈希前后一致；
- 临时目录生成了自己的 16 KiB `disk.img`；
- 所有有副作用测试均未直接操作项目目录镜像。

## 7. 构建、lint 与边界检查

### 7.1 构建

- `cmake --build ... --config Debug`：**exit 0**
- 完整日志：`Docs/ui-phase0/build.log`
- 构建包含：
  - `Theme.qml` 单例；
  - `Phase0Backdrop.qml`；
  - `Phase0GlassSurface.qml`。

### 7.2 qmllint

- `cmake --build ... --target all_qmllint`：**exit 0**
- 完整日志：`Docs/ui-phase0/qmllint.log`
- 构建/lint/烟测退出码记录：`Docs/ui-phase0/checks.log`（buildExit=0、lintExit=0、smokeExit=0）
- 总 warning：325（项目历史 QML 的 `unqualified`/layout 警告；其中 `Phase0GlassSurface.qml` 新增 13 条 `unqualified`，无 missing-property/type/syntax 错误）；
- 新文件没有 missing-property / missing-type / syntax error；
- `Phase0GlassSurface.qml` 仍有 `unqualified access` 风格警告，属于阶段 1 可清理项，不阻塞门禁。

### 7.3 主程序启动回归

在加入 Theme/Phase0 原型后，从隔离目录启动构建产物：

```text
LaunchExitRunning=True
MainWindowHandle=3345660
Title=模拟操作系统
```

主程序仍能正常创建主窗口，未因 QML 模块新增单例/原型而启动失败。项目 `disk.img` 哈希保持
`431BDD583453F993004E1F3A4BC1762B691E2F66E1F94F57D6562038DCAA3DDA`。

### 7.4 改动边界

`git status`：

```text
 M CMakeLists.txt
?? Docs/UI_REDESIGN_BACKLOG.md      # 阶段 0 之前已存在的文档，本阶段未修改
?? Docs/ui-phase0/
?? Phase0Backdrop.qml
?? Phase0GlassSurface.qml
?? Theme.qml
```

确认：

- 未修改 `main.cpp`；
- 未修改 `src/core/**`；
- 未修改 `src/qt/KernelBridge.*`；
- 未修改任何 bridge/kernel 契约或命令语义；
- 未 commit、未 push。

## 8. 阶段 1 前置条件

1. 阶段 1 可以使用 FluentWinUI3，但必须保持 `import QtQuick.Controls.FluentWinUI3`，不要再混用 Basic。
2. `Theme.qml` 单例注册方式已验证，可以扩展颜色/间距/字体/动效 token。
3. `Phase0GlassSurface` 的 `mapToItem` + clamp + `scheduleUpdate` 方案可复用，但标题栏最终仍需按窗口完整背板结构接入。
4. Dialog 实际接入 `FileManagerWindow.qml` 前，需要先确认 Fluent Dialog 的 Popup 归属；当前原型是窗口内 overlay，真实模糊内容区可用，完整 Dialog 外观留到阶段 3。
5. `all_qmllint` 有历史 unqualified 警告；阶段 1 不应把“清零历史警告”作为目标，只要求不新增错误。
6. 性能验证尚未做 Qt Quick Profiler；阶段 5 必须补玻璃开/关帧时间对比。

## 9. 未覆盖项（不是阶段 0 失败）

- 四个应用窗口标题栏的完整真实玻璃接入（阶段 3）；
- 全部文件管理器 Dialog 的实际接入（阶段 3）；
- 完整动效系统和弹簧面板清单（阶段 4）；
- 性能 Profiler 门槛（阶段 5）；
- 10 张最终验收截图（阶段 6）；
- 核心逻辑缺陷修复（其他伙伴负责）。

## 10. 审核记录

| 轮次 | 结论 | 主要问题 | 处理 |
| --- | --- | --- | --- |
| Round 1 | 不通过 | overscan 被 anchors.fill 压扁、空交集产生 1×1、刷新与 Dialog 输入证据不足 | 改为按采样区真实尺寸绘制/偏移，空交集 0×0；补刷新和输入探针 |
| Round 2 | 不通过 | 仅改高度未证明刷新、Dialog 重开未重新捕获、新版边界证据不足 | 监听 sourceItem 尺寸；Dialog onOpened 刷新；补高度/重开/越界证据 |
| Round 3 | **通过** | 无 Must | 阶段 0 通过，允许进入阶段 1 |

当前有效日志以 `glass/stderr-builtmodule.log`、`glass/refresh-stderr.log`、`glass/interaction.log`、`glass/fm-dialog-input.log` 为准；`glass/history/stderr-pre-overscan-1x1.log` 是旧版历史记录。
