# virsystem 阶段 1「设计系统」交付

- 日期：2026-11-30
- 范围：`Docs/UI_REDESIGN_BACKLOG.md` 阶段 1–3，U1.1–U3.6（阶段 4–6 的部分验收）
- 基线：`Docs/ui-preview/screenshots.html` 浅色样板；`Docs/ui-preview/charcoal/screenshots.html` 深色炭黑灰阶
- 结论：阶段 1–3 已接入正式入口并通过本轮构建、QML 检查和隔离交互回归
- 提交：未 commit、未 push

## 1. U1.1–U1.4 验收

| 项目 | 结果 | 证据 |
| --- | --- | --- |
| U1.1 Theme 唯一状态源 | 通过 | 五窗口不再声明 `darkMode`；`Theme.qml` 持有 `darkMode`/`glassEnabled`/`reduceMotion`；`Main.qml` 在启动和 `onDarkModeChanged` 时统一写 `Application.styleHints.colorScheme` |
| U1.2 五个共享组件 | 通过 | `AppCard.qml`、`SectionHeader.qml`、`StatTile.qml`、`StatusBadge.qml`、`ToolbarButton.qml` 已注册并接入五窗口；每窗至少复用 2 个 |
| U1.3 玻璃 API 与生命周期 | 通过 | `GlassSurface` 使用同窗四点映射、正面积交集、32px 实际 overscan、`live:false`、`recursive:false`；关闭/隐藏/弹窗关闭/无交集时 Loader 卸载 |
| U1.4 字体、图标、对比度、焦点 | 通过 | 五窗口统一 FluentWinUI3 和 Theme 字体；对比度见 `contrast.log`；焦点环、真实键盘和 alpha 边沿检查通过 |

### 组件复用矩阵

| 窗口 | 共享组件 |
| --- | --- |
| 主界面 `Main.qml` | `StatTile` ×5、`SectionHeader` ×5、`AppCard` ×5、`ToolbarButton`（缩放/主题） |
| 文件管理器 `FileManagerWindow.qml` | `ToolbarButton`（新建/新建目录/外观）、`SectionHeader`（标题/列头）、`StatusBadge`（FAT 状态） |
| 计算器 `CalculatorWindow.qml` | `SectionHeader`、`StatusBadge`、`AppCard`（结果区） |
| CPU 控制台 `CpuControlWindow.qml` | `AppCard`（利用率/轨迹）、`SectionHeader`、`StatusBadge` |
| 磁盘调度 `DiskSchedulerWindow.qml` | `AppCard`（对比/负载/轨迹/请求）、`SectionHeader`、`StatusBadge` |

## 2. Theme 与 Fluent

`Theme.qml` 现在是唯一可变状态源：

- `darkMode`、`glassEnabled`（默认开）、`reduceMotion`（默认关）；
- 表面色：`canvas #181818/#f3f3f3`、`panel #202020/#fafafa`、`surface #242424/#ffffff`、`surfaceAlt #2a2a2a/#f1f1f1`、`dialogSurface #2d2d2d/#fafafa`；
- 语义色：`success`、`warning`、`danger`、`info`；强调色 `accent` 深色为 `#4cc2ff`、浅色为 `#0067c0`；
- 焦点与选区分离：`focusRing #7fd4ff/#0067c0`、`selection #363636/#eaf3fc`、`selectionText`；
- 间距 4/8/12/16/24、圆角 4/8/12、字体 token、120/180/260/320ms 时长与 easing/spring token。

五个窗口统一 `import QtQuick.Controls.FluentWinUI3`，没有 `QtQuick.Controls.Basic`。Windows 深色系统下应用启动为浅色，`APP_THEME_DARK=false colorScheme=1`；切深色 `true colorScheme=2`；切回浅色 `false colorScheme=1`。

## 3. 玻璃 API 与生命周期

`GlassSurface.qml`：

- `sourceItem` 必填；`targetRect` 用 `mapToItem` 四点计算，要求同窗、轴对齐、无镜像/旋转/缩放；
- 先求未扩边目标与背板的正面积交集，再扩 `blurRadius` 并裁剪到背板；
- `sourceRect` 是最终采样矩形，`ShaderEffectSource.sourceRect` 使用它；`sourceOffsetX=targetRect.x-sourceRect.x`，`drawX=sourceRect.x-targetRect.x`；
- 外层按目标形状做 per-corner 圆角遮罩，内层按 `sourceRect` 真实尺寸绘制；部分越界时未命中区域保留纯色回退；
- `live:false`、`recursive:false`；宽度/高度/位置/父项/背板尺寸/主题/首显时刷新；
- `glassEnabled`、有效采样、宿主可见任一不满足时 Loader 卸载；`effectLoaded` 可检查 `Loader.item !== null`。

`WindowBackdrop.qml` 在五窗口都用 `anchors.margins: -Theme.blurMargin` 向窗口外扩 32px，标题栏贴边时仍有实际 overscan。文件管理器只在标题栏和新建弹窗做真实模糊；工具栏/侧栏为静态灰阶渐变，文件列表保持不透明。

## 4. 截图

五窗口浅/深色主图：

- `01-main-light.png` / `06-main-dark.png`
- `02-file-manager-light.png` / `07-file-manager-dark.png`
- `03-calculator-light.png` / `08-calculator-dark.png`
- `04-cpu-light.png` / `09-cpu-dark.png`
- `05-disk-light.png` / `10-disk-dark.png`

文件管理器浅色四态（同尺寸 1040×700 QML，125% 后 1300×875，同目录 `\usr`）：

- `sample-file-manager-glass.png`
- `sample-file-manager-solid.png`
- `sample-dialog-glass.png`
- `sample-dialog-solid.png`

补充证据：

- `11-main-glass-off.png`：主顶部栏玻璃关闭回退
- `12-appearance-menu.png`：外观菜单
- `13-create-dialog-reduce-motion.png`：减少动效下弹窗
- `14-create-dialog-dark.png`：深色弹窗
- `15-window-reopened.png`：关闭后重开

玻璃/像素证据：

- `glass-probe-blur-on.png`、`glass-probe-blur-off.png`：同一探针只切换模糊
- `glass-probe-refresh-after.png`：背板改色后刷新
- `edge-main-header.png`、`edge-file-manager-titlebar.png`、`edge-file-surface.png`、`edge-dialog-glass.png`、`edge-calculator.png`、`edge-cpu.png`、`edge-disk.png`：QML `grabToImage` 带 alpha 抓图

`probe-err.log` 中：

```text
GLASS_PROBE_NONE active=false sourceW=0 targetW=100
GLASS_PROBE_EDGE active=false sourceW=0 targetW=100
GLASS_PROBE_PARTIAL active=true targetX=250 targetW=100 sourceX=238 sourceW=62 sourceOffsetX=12 drawX=-12
```

脚本对 `glass-probe-blur-on/off` 的 (10,50)/(22,50)/(28,50)/(40,50)/(75,50) 做取色；模糊开时 22/28 为过渡色，模糊关时 22/28 为纯蓝/纯橙；刷新后 10/40 变为新背板色。

## 5. 运行验证

脚本：`run-and-capture.ps1`。只启动并清理自己创建的 `Start-Process` 进程；每次在用户传入目录（默认 `%TEMP%`）下创建唯一 GUID 根目录，normal/probe 各一个子目录，只删除本次自建目录。证据目录在清理范围外。

运行结果：`run.log` 中 `exitCode=0`。

- 隔离目录：`%TEMP%\virsystem-phase1-<guid>`，结束后 `normalDirRemoved=true`、`probeDirRemoved=true`、`runRootRemoved=true`
- 进程：`processCleaned=True`、`probeProcessCleaned=True`
- 键盘（前台 HWND/PID/nameInput 断言 + SendInput Unicode，绕过 IME）：
  - `keyboard.normal.type=n1.t`、`enterCreated=true`
  - 重开 `n2.t` + Esc：`escapeClosed=true`、`escapeNoCreate=true`
  - 减少动效 `r1.t` + Enter：`enterCreated=true`
  - 减少动效重开 `r2.t` + Esc：`escapeClosed=true`、`escapeNoCreate=true`
  - 新建目录 `d1`：`enterCreated=true`
- 最小回归：`regression.calculatorResult=4`、`regression.cpuClock=18->24`、磁盘状态包含“已完成”
- 四次真实拖动/关闭/重开：`file-manager`、`calculator`、`cpu-control`、`disk-scheduler` 均通过；关闭后 `active=false loaded=false`，重开后 `active=true loaded=true`
- 动效：`motion.normal min=0.9619 max=1.0012 last=1.0000`；`motion.reduce min=1.0000 max=1.0000 last=1.0000`
- alpha：`alpha.edges=true`、`alpha.corners=true`
- 弹窗：`FM_NAME_FOCUS=true` 在每次重开；`FM_DIALOG_CLOSED ... active=false loaded=false`。重开焦点丢失已修复：`onOpened` 使用 open serial、宿主 active/visible 和弹窗内焦点检查后重试 `forceActiveFocus/selectAll`；日志中所有重开均出现 `FM_NAME_FOCUS=true`。

项目 `disk.img`：

- before `431BDD583453F993004E1F3A4BC1762B691E2F66E1F94F57D6562038DCAA3DDA`
- after normal `431BDD583453F993004E1F3A4BC1762B691E2F66E1F94F57D6562038DCAA3DDA`
- after probe `431BDD583453F993004E1F3A4BC1762B691E2F66E1F94F57D6562038DCAA3DDA`
- unchanged

## 6. 构建与 QML 检查

- 构建：`BuildExit=0`，日志 `build.log`
- `all_qmllint`：`LintExit=0`，实际 `error:` 0
- 总 warning：274（阶段 0 为 334；本轮减少 60）
- 主要剩余 warning：`property QtObject bridge` 无法被静态解析的 `missing-property`，以及未绑定 id 的 `unqualified` 静态噪声；实际运行日志无 `ReferenceError`/`TypeError`
- 完整日志：`qmllint.log`、`run-err.log`、`probe-err.log`；汇总 `checks.log`
- 对照页：`screenshots.html`

## 7. 对比度

`contrast.log` 记录 WCAG 比值。正文/辅助文字均 ≥4.5:1；焦点环对 canvas/panel/surface/dialog/header ≥3:1；白字/accentFill ≥5.6:1；selectionText/selection ≥12:1。浅色 `muted/canvas=5.33`，深色 `muted/panel=8.21`。

## 8. 与样板的差异与未做项

本轮阶段 1–3 范围内无交互回归未通过项。以下为明确未做/后续项：

- 文件管理器真实模糊按 backlog 收敛到标题栏和新建弹窗；工具栏/侧栏使用静态渐变，不再整窗模糊。
- 文件管理器底部状态仍显示 `FAT 文件系统`，尚未接入样板中的 `FAT · 99 个空闲块` 文案。
- 新建按钮仍只禁止空名称；完整文件名/重名/长度规则继续由 bridge/FileSystem 校验。
- 深色表面采用 `#181818` 炭黑和逐层提亮灰阶；浅色文件列表保持白底。
- 主界面已改为 Fluent 工作台：顶部栏、统计卡、应用入口卡、无大卡片三栏工作区、竖向分隔线和视觉效果菜单已接入正式入口。
- 计算器、CPU 控制台和磁盘调度窗口已统一使用共享窗口壳、标题栏、圆角裁剪、灰阶背板和不透明数据面；四窗口均加入非线性 reveal。
- 文件管理器其余 3 个 Dialog 的弹簧现已接入；本轮新增转场仍需在交互桌面解锁后复测。全量 `TEST_OPERATIONS.md` bridge 回归、100%/125%/zoom 全矩阵及按场景 Qt Quick Profiler 门槛仍未验收。
- 顶层窗口圆角由无边框 QML 内容形状和 alpha 证据实现；Windows 原生 DWM/Mica/Acrylic 仍不在本 UI-only 范围内。
- 未修改 `src/app/main.cpp`、`src/core/**`、`src/qt/KernelBridge.*` 的业务逻辑；仅为目录整理调整入口 include；未 commit / push。

## 10. 本轮最终验证

- 构建：`C:\Users\19370\AppData\Local\Temp\opencode\virsystem-phase1-build\Debug\appvirsystem.exe`，`BuildExit=0`。
- `all_qmllint`：`LintExit=0`；保留项目原有 bridge 类型和 unqualified/layout warnings，无新增 QML error。
- 正式隔离证据目录：`C:\Users\19370\AppData\Local\Temp\virsystem-ui-final-delivery-b76728d2c6f44ed9b9a4f26bc04b8315`。
- 最终日志：同一目录下 `run.log`；`exitCode=0`，包含 10 张主截图、玻璃开关、Dialog、菜单、动效、圆角 alpha 和四窗口拖动/关闭/重开证据。
- 最终 `disk.img` SHA-256：`431BDD583453F993004E1F3A4BC1762B691E2F66E1F94F57D6562038DCAA3DDA`，normal/probe 前后相同。
- 验收脚本使用 Windows PowerShell 5.1 执行；PowerShell 7 的 `System.Drawing.Common` 编译器引用不兼容该旧 UI Automation 截图辅助代码。

## 11. 阶段 4–6 后续实现记录

- 四个文件管理器 Dialog 与主页效果菜单现使用共享 `PanelEnter`/`PanelExit` 转场；enter 使用 `SpringAnimation` 的 `spring`、`damping`、`epsilon`，exit 对 scale 使用弹簧，opacity 使用定时 easing。
- `ToolbarButton`、标题栏系统按钮、文件管理器目录入口及主页应用卡只动画颜色、opacity 或 scale。主工作区 reveal 及计算器结果状态动画也只影响 scale/opacity，不改变布局尺寸。静态审计未发现 width/height/Layout 动画。
- `Theme.reduceMotion` 为所有新增 Behavior/Transition 提供零时长/停动画后收敛路径。Fluent 控件内部动画仍由 Fluent 实现控制，不列为应用自有动画。
- 文件管理器 Dialog 的 `blurRadius` 按 backlog 首级性能回退从 48 调至 32；默认玻璃开关保持开启。
- 可在隔离目录配置 `-DVIRSYSTEM_ENABLE_QML_DEBUG=ON` 构建以连接 Qt Profiler；选项默认关闭。该次 trace 在运行进程被终止时损坏，未作为验收证据。
- 一次 `QSG_RENDER_TIMING=1` 的未分组运行记录 550 帧：median 1ms、p95 17ms、max 153ms、16 帧 >33ms、最长连续 2 帧。运行包含初始化、窗口切换和锁屏中断，不能用于 U5.2 的按场景通过判定。日志：`C:\Users\19370\AppData\Local\Temp\opencode\virsystem-stage46-evidence\run-err.log`。
- 本轮最后一次 UI 自动化因 Windows `LockApp.exe` 占用前台，在新建 Dialog 键盘输入前以 `Foreground process id mismatch` 结束。已有版本化 125% 浅/深截图仍在本目录；新增转场、最小尺寸、100%/125%/zoom、Tab 顺序需在解锁后复核。
- 本轮 Debug build、`all_qmllint` 和隔离 smoke-test 通过；没有新增 QML error。当前项目 `disk.img` SHA-256 为 `431BDD583453F993004E1F3A4BC1762B691E2F66E1F94F57D6562038DCAA3DDA`。

## 9. 审核

`ziwu-reviewer` 共 8 轮只读审核，最终通过。前七轮依次修正了 Theme 接线、sourceRect 映射、overscan、焦点 token、弹窗退场重开、像素/alpha/真实点击关闭等阻塞项；最终代码审计再次通过。
