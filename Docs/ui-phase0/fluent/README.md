# U0.2 FluentWinUI3 技术门禁验证记录

- 日期：2026-11-30
- 范围：阶段 0 / U0.2，仅做验证原型，不换肤、不改核心代码。
- 改动边界：只新增 `Docs/ui-phase0/fluent/` 下的文件；未修改任何现有 QML、`CMakeLists.txt`、`main.cpp`、`src/core/**`、`src/qt/KernelBridge.*`。
- 未执行 `git commit` / `git push`。
- 最终结果：**PASS，19/19 检查通过，qml.exe 退出码 0**。

## 1. 结论

Qt 6.9.3 自带的 `QtQuick.Controls.FluentWinUI3` 在本机可用。探针显式 `import QtQuick.Controls.FluentWinUI3`（没有导入 Basic），实际运行时：

- `ApplicationWindow`、`Button`、`TextField`、`Switch`、`ToolButton`、`Dialog` 全部加载成功；
- 控件背景类型为 Fluent 的 `ButtonBackground` / `StyleImage`，不是 Basic 的 `Rectangle`；
- Dialog 的 Ok / Cancel 两条路径都由标准按钮实际触发，`accepted` / `rejected` 信号均已收到；
- 无边框子 `Window` 可打开、可关闭，标题栏 `MouseArea.onPressed` 调用 `startSystemMove()` 返回 `true`，并用真实鼠标拖动把窗口从 `(498,248)` 移到 `(648,348)`（QML 逻辑坐标）；
- 截图和日志均已保存，qml.exe 退出码为 0。

结论可直接用于阶段 1 的门禁判断：**FluentWinUI3 可以作为主样式，不需要退回 Basic**。

## 2. 环境

| 项 | 值 |
| --- | --- |
| OS | Windows 11 专业工作站版 10.0.26300 |
| Qt | 6.9.3，MSVC 2022 64-bit |
| Qt 根目录 | `C:\Qt\6.9.3\msvc2022_64` |
| qml.exe | `C:\Qt\6.9.3\msvc2022_64\bin\qml.exe` |
| 屏幕 | 1920x1080 + 1920x1080，主屏缩放 125% |
| QML 运行时 DPR | 1.25 |
| 颜色方案 | `colorScheme=2`（Dark，跟随系统） |
| 语言环境 | 中文；Dialog 标准按钮显示为“确定/取消” |

## 3. 创建的文件

```text
Docs/ui-phase0/fluent/
├─ FluentProbe.qml          探针（全部被测控件 + 自动触发逻辑）
├─ run-probe.ps1            启动 qml.exe、重定向日志、截图、真实鼠标拖动/点击
├─ run.log                  qml.exe 的 stdout+stderr，末尾为退出码
├─ driver.log               外部驱动日志（窗口句柄、坐标、拖动前后矩形、退出码）
├─ README.md                本记录
└─ screenshots/
   ├─ 01-main.png           主探针窗口（含系统标题栏）
   ├─ 02-dialog-accept.png  Dialog Ok 路径打开中
   ├─ 03-dialog-reject.png  Dialog Cancel 路径打开中
   ├─ 04-child-window.png   无边框子窗口，坐标 x=498 y=248
   ├─ 05-child-after-drag.png 拖动后的无边框子窗口，坐标 x=648 y=348
   ├─ grab-01-main.png      QML grabToImage 保存的主窗口内容（1050x800）
   └─ grab-04-child.png     QML grabToImage 保存的子窗口内容（675x400）
```

## 4. 运行命令

在 `Docs/ui-phase0/fluent` 目录执行：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\run-probe.ps1
```

脚本内部实际执行的核心命令（工作目录为本目录）：

```bat
"C:\Qt\6.9.3\msvc2022_64\bin\qml.exe" "FluentProbe.qml" > "run.log" 2>&1
```

说明：

- `run.log` 是 qml.exe 的 stdout 与 stderr 合并重定向结果；脚本在进程退出后把 `=== QML_EXIT_CODE=0 ===` 追加到文件末尾。
- `driver.log` 记录外部驱动的完整过程，包括 `QML_EXIT_CODE=0`。
- 脚本结束时会清理本探针的 qml.exe 进程；本次运行后没有残留 qml 进程。

本次最终运行的退出码：

```text
=== QML_EXIT_CODE=0 ===
```

## 5. 探针设计

### 5.1 显式样式导入

```qml
import QtQuick
import QtQuick.Controls.FluentWinUI3
import QtQuick.Layouts
```

没有 `import QtQuick.Controls`，没有 `QtQuick.Controls.Basic`，因此不存在“导入 Basic 再回退”的路径。

`ApplicationWindow` 也来自 FluentWinUI3 模块自带的 `ApplicationWindow.qml`。

### 5.2 被测控件

- `ApplicationWindow`
- `Button`：程序触发 `clicked()`，日志 `BUTTON_CLICKED count=1`
- `TextField`：程序写入 `"FluentWinUI3 input"`，日志 `TEXTFIELD_TEXT ...`
- `Switch`：调用 `toggle()`，日志 `SWITCH_SET checked=true`（截图中为蓝色胶囊开关）
- `ToolButton`：程序触发 `clicked()`，日志 `TOOLBUTTON_CLICKED`
- `Dialog`：`standardButtons: Dialog.Ok | Dialog.Cancel`
- 无边框子 `Window`：
  - `flags: Qt.Window | Qt.FramelessWindowHint`
  - 自定义 40px 标题栏
  - 标题栏 `MouseArea.onPressed: childWin.startSystemMove()`
  - 右侧关闭按钮 `onClicked: childWin.close()`
  - 窗口内容中实时显示 `x=` / `y=`，用于截图对比拖动前后位置

### 5.3 自动触发方式（实际采用的调用）

| 动作 | 实际触发方式 | 证据 |
| --- | --- | --- |
| Dialog Ok | `dialog.standardButton(Dialog.Ok).clicked()` | `DIALOG_BUTTON_OK_CLICKED method=standardButton().clicked()` |
| Dialog Cancel | `dialog.standardButton(Dialog.Cancel).clicked()` | `DIALOG_BUTTON_CANCEL_CLICKED method=standardButton().clicked()` |
| 子窗口打开 | `childWin.show(); raise(); requestActivate()` | `CHILD_WINDOW_OPENED visible=true` |
| 标题栏拖动 | 外部 PowerShell 先点击激活，再由 Win32 鼠标事件拖动标题栏 | `CHILD_TITLEBAR_PRESSED startSystemMove=true` ×2；`CHILD_MOVED x=648 y=348` |
| 子窗口关闭 | 外部鼠标实际点击子窗口右上角 X 按钮 | `CHILD_CLOSE_BUTTON_CLICKED`、`CHILD_WINDOW_CLOSED`、`CHILD_CLOSE_CLICK_RESULT PASS` |

没有使用 `dialog.accept()` / `reject()` 代替标准按钮；Ok / Cancel 都是通过标准按钮的 `clicked()` 走完整信号链。

### 5.4 时序

探针由一条 `Timer` 步骤链自动推进：

1. 控件基础操作 → 主窗口截图；
2. 打开 Ok Dialog → 等待外部截图 → 标准 Ok 按钮；
3. 打开 Cancel Dialog → 等待外部截图 → 标准 Cancel 按钮；
4. 打开无边框子窗口 → 外部截图/拖动/点击关闭；
5. 汇总检查，`Qt.exit(checksFailed === 0 ? 0 : 1)`。

子窗口留出约 11 秒，足够外部驱动完成截图、两次拖动尝试和关闭点击。

## 6. 样式验证证据

### 6.1 日志指纹

最终运行的关键样式日志：

```text
qml: FLUENT_STYLE_IMPORT QtQuick.Controls.FluentWinUI3
qml: FLUENT_STYLE_LOADED appWindow=FluentProbe_QMLTYPE_1555(...) colorScheme=2 dpr=1.25
qml: STYLE_CHECK Button __config=true background=ButtonBackground_QMLTYPE_1546(...) bg_accented=true
qml: STYLE_CHECK TextField __config=true background=StyleImage_QMLTYPE_1553(...) bg_accented=false
qml: STYLE_CHECK Switch __config=true background=null bg_accented=false
qml: STYLE_CHECK ToolButton __config=true background=ButtonBackground_QMLTYPE_1546(...) bg_accented=true
qml: STYLE_CHECK DialogOkButton background=ButtonBackground_QMLTYPE_1546(...) accented=true text="???"
```

判断依据：

- `__config` 是 FluentWinUI3 各控件 QML 实现中的内部属性；Basic 控件没有该属性。
- `ButtonBackground_QMLTYPE_*` 是 Fluent 的 `impl/ButtonBackground.qml` 实例；Basic 的按钮背景是普通 `Rectangle`。
- `StyleImage_QMLTYPE_*` 是 Fluent TextField 使用的 `impl/StyleImage.qml`。
- Dialog 的 Ok 按钮背景同样是 Fluent `ButtonBackground`，且 `accented=true`（接受角色高亮）。
- 因此测试到的控件不是静默回退到 Basic。

`Switch` 的 `background=null` 是 Fluent `Switch.qml` 的正常实现：它使用独立的 `SwitchIndicator`，没有 `background` 对象；其 `__config=true` 同样证明来自 Fluent 实现。

### 6.2 视觉证据

- 深色方案下按钮为圆角浅色面，Dialog 为带阴影的圆角浮层，模态遮罩正常；
- Ok 按钮为强调色填充，Cancel 为普通按钮；
- Switch 为 Fluent 风格胶囊滑块，不是 Basic 的方形复选框；
- 子窗口没有系统边框，蓝色自定义标题栏和 X 按钮均正常绘制；
- Dialog 打开/关闭、子窗口打开/拖动/关闭的行为与截图一致。

## 7. 截图说明

| 文件 | 尺寸 | 内容 | 证据类型 |
| --- | --- | --- | --- |
| `screenshots/01-main.png` | 1068x847 | 主窗口，含系统标题栏；Button/TextField/Switch/ToolButton 已经过操作 | OS `PrintWindow` |
| `screenshots/02-dialog-accept.png` | 1068x847 | Ok 路径 Dialog 打开中，模态遮罩、强调色“确定”按钮 | OS `PrintWindow` |
| `screenshots/03-dialog-reject.png` | 1068x847 | Cancel 路径 Dialog 打开中，普通“取消”按钮 | OS `PrintWindow` |
| `screenshots/04-child-window.png` | 675x400 | 无边框子窗口，内容显示 `x=498 y=248` | OS `PrintWindow` |
| `screenshots/05-child-after-drag.png` | 675x400 | 拖动后的同一窗口，内容显示 `x=648 y=348` | OS `PrintWindow` |
| `screenshots/grab-01-main.png` | 1050x800 | QML `grabToImage` 保存的主窗口内容（不含系统标题栏） | QML grab |
| `screenshots/grab-04-child.png` | 675x400 | QML `grabToImage` 保存的子窗口内容 | QML grab |

说明：

- 主窗口/子窗口的 QML 截图使用页面内的 QML `Rectangle` 作为 grab 目标，而不是 `Window.contentItem`。
- 模态 Dialog 是 QML Popup overlay，不在可安全 grab 的 QML 根项内；Dialog 的截图使用 OS 级 `PrintWindow`，视觉上能看到完整遮罩、卡片和按钮。
- 02/03 中标准按钮显示为“确定/取消”，是 Qt 中文翻译的结果；代码使用的是 `Dialog.Ok` / `Dialog.Cancel` 标准角色，不是按文本查找按钮。

## 8. 关键日志

```text
qml: FLUENT_STYLE_LOADED appWindow=FluentProbe_QMLTYPE_1555(...) colorScheme=2 dpr=1.25
qml: PASS style.Button | background=ButtonBackground_QMLTYPE_1546(...)
qml: PASS style.TextField | background=StyleImage_QMLTYPE_1553(...)
qml: PASS style.Switch | background=null
qml: PASS style.ToolButton | background=ButtonBackground_QMLTYPE_1546(...)
qml: PASS style.DialogOkButton | background=ButtonBackground_QMLTYPE_1546(...)
qml: PROBE_READY styleOk=true
qml: BUTTON_CLICKED count=1
qml: TEXTFIELD_TEXT text="FluentWinUI3 input"
qml: SWITCH_SET checked=true
qml: TOOLBUTTON_CLICKED
qml: SCREENSHOT main path=.../screenshots/grab-01-main.png ok=true
qml: DIALOG_OPEN_ACCEPT visible=true
qml: DIALOG_BUTTON_OK text="???" background=ButtonBackground_QMLTYPE_1546(...) accented=true
qml: DIALOG_ACCEPTED count=1
qml: DIALOG_BUTTON_OK_CLICKED method=standardButton().clicked()
qml: PASS dialog.accept.accepted | count=1
qml: PASS dialog.accept.closed
qml: DIALOG_OPEN_REJECT visible=true
qml: DIALOG_BUTTON_CANCEL text="???" background=ButtonBackground_QMLTYPE_1546(...) accented=false
qml: DIALOG_REJECTED count=1
qml: DIALOG_BUTTON_CANCEL_CLICKED method=standardButton().clicked()
qml: PASS dialog.reject.rejected | count=1
qml: PASS dialog.reject.closed
qml: CHILD_WINDOW_OPENED visible=true x=0 y=0 w=540 h=320 dpr=1.25
qml: CHILD_BASELINE x=498 y=248
qml: CHILD_TITLEBAR_PRESSED startSystemMove=true
qml: CHILD_TITLEBAR_PRESSED startSystemMove=true
qml: CHILD_MOVED x=648 y=348 distance=180.3
qml: CHILD_CLOSE_BUTTON_CLICKED
qml: CHILD_WINDOW_CLOSED x=648 y=348
qml: PASS child.movedByDrag | distance=180.3
qml: PASS child.closed
qml: PROBE_DONE passed=19 failed=0
=== QML_EXIT_CODE=0 ===
```

外部驱动日志（`driver.log`）中的关键行：

```text
CHILD_RECT_BEFORE=623,310,1298,710
DRAG_ATTEMPT n=0 method=SetCursor from=1062,335 to=1250,460 scale=1.25 hit=...Fluent Probe Child...
DRAG_ATTEMPT_RESULT n=0 method=SetCursor rect=623,310,1298,710 delta=0,0
DRAG_ATTEMPT n=1 method=SendInput from=1062,335 to=1250,460 scale=1.25 hit=...Fluent Probe Child...
DRAG_ATTEMPT_RESULT n=1 method=SendInput rect=810,435,1485,835 delta=187,125
DRAG_RESULT PASS method=SendInput delta=187,125
CHILD_CLOSE_HIT at=1447,460 hit=...Fluent Probe Child...
CHILD_CLOSE_CLICK_RESULT PASS window no longer visible
QML_EXIT_CODE=0
```

`623,310` 等是 Win32 物理像素坐标；QML 逻辑坐标为 `498,248`，两者正好相差 125% 缩放。拖动量为物理 `(187,125)`，换算到逻辑约 `(150,100)`，与 QML 的 `x=648 y=348`（从 `498,248` 移动 `150,100`）一致。

## 9. PASS / FAIL 清单

| # | 检查项 | 结果 | 依据 |
| --- | --- | --- | --- |
| 1 | `import QtQuick.Controls.FluentWinUI3` 可加载 | PASS | `FLUENT_STYLE_LOADED`，qml.exe 退出 0 |
| 2 | `ApplicationWindow` 使用 Fluent 样式模块 | PASS | 样式模块自带 `ApplicationWindow.qml`，截图正常 |
| 3 | Button 是 Fluent 实现 | PASS | `__config=true`，背景 `ButtonBackground_QMLTYPE` |
| 4 | TextField 是 Fluent 实现 | PASS | `__config=true`，背景 `StyleImage_QMLTYPE` |
| 5 | Switch 是 Fluent 实现 | PASS | `__config=true`，截图胶囊开关 |
| 6 | ToolButton 是 Fluent 实现 | PASS | `__config=true`，背景 `ButtonBackground_QMLTYPE` |
| 7 | Button 点击 | PASS | `BUTTON_CLICKED count=1` |
| 8 | TextField 文本输入 | PASS | `TEXTFIELD_TEXT text="FluentWinUI3 input"` |
| 9 | Switch 状态切换 | PASS | `SWITCH_SET checked=true`，截图 ON |
| 10 | ToolButton 点击 | PASS | `TOOLBUTTON_CLICKED` |
| 11 | Dialog 标准 Ok 按钮 | PASS | `standardButton(Dialog.Ok).clicked()`；`DIALOG_ACCEPTED count=1` |
| 12 | Dialog accepted 后关闭 | PASS | `PASS dialog.accept.accepted`、`PASS dialog.accept.closed` |
| 13 | Dialog 标准 Cancel 按钮 | PASS | `standardButton(Dialog.Cancel).clicked()`；`DIALOG_REJECTED count=1` |
| 14 | Dialog rejected 后关闭 | PASS | `PASS dialog.reject.rejected`、`PASS dialog.reject.closed` |
| 15 | Dialog Ok 按钮也是 Fluent 样式 | PASS | 背景 `ButtonBackground_QMLTYPE`，`accented=true` |
| 16 | 无边框子 Window 打开 | PASS | `CHILD_WINDOW_OPENED visible=true`，截图 04 |
| 17 | `startSystemMove()` 可调用并返回 true | PASS | `CHILD_TITLEBAR_PRESSED startSystemMove=true`（两次） |
| 18 | 窗口可被真实鼠标拖动 | PASS | 物理 `623,310 -> 810,435`；QML `498,248 -> 648,348`；截图 04/05 |
| 19 | 关闭按钮实际触发并关闭窗口 | PASS | 外部鼠标点击；`CHILD_CLOSE_BUTTON_CLICKED`、`CHILD_WINDOW_CLOSED`、`CHILD_CLOSE_CLICK_RESULT PASS` |

**FAIL 项：无。** 最终运行 `PROBE_DONE passed=19 failed=0`，`QML_EXIT_CODE=0`。

## 10. 发现的问题与观察

1. **`Window.contentItem.grabToImage()` 不可用**
   - 在 `ApplicationWindow` 上调用 `root.contentItem.grabToImage(...)` 会报：
     `grabToImage: item has no QML engine`，无法保存。
   - 探针改为抓取页面内 QML `Rectangle`（`mainSurface`）后成功。
   - 模态 Dialog 是 Popup overlay，不在这个 QML 根项里；因此 Dialog 使用 OS 级 `PrintWindow` 截图。阶段 1 的截图测试不要直接 grab `contentItem`。

2. **标准按钮文本被本地化**
   - 代码是 `Dialog.Ok` / `Dialog.Cancel`，实际显示“确定/取消”。
   - 日志中按钮 `text="???"` 是 qml.exe 控制台代码页转换造成的，不是空文本；截图为证。
   - 测试和业务代码必须按标准角色（`standardButton()` / `DialogButtonBox` role）定位，不能按英文 “Ok”/“Cancel” 文本定位。

3. **拖动自动化的第一次按下可能被激活流程吞掉**
   - 最终运行中第 0 次拖动（`SetCursor` 方式）位置没有变化，第 1 次（`SendInput` 绝对坐标）成功移动 `(187,125)` 物理像素。
   - 同一现象也曾在相反顺序出现；可重复的规律是：首次激活点击之后的第一次合成拖动可能不产生 `MouseArea.onPressed`，重试后成功。
   - `SetForegroundWindow` 在当前前台窗口属于其他进程时返回 `false`（前台锁），脚本改用“置顶 + 实际点击标题栏”激活；这不影响真实用户拖动。
   - 结论：`startSystemMove()` 本身可用；自动化拖动测试需要允许重试，不能以一次合成拖动失败判定 Fluent/无边框窗口不可用。

4. **FluentWinUI3 模块没有 `Label.qml`**
   - 该模块的 `qmldir` 写有 `import QtQuick.Controls.Fusion auto`，目录内没有 `Label.qml`；探针自己的文字全部使用 `Text`，避免依赖。
   - Fluent `Dialog.qml` 内部 header 使用 `Label`，视觉上正常，但它可能来自 Fusion fallback。阶段 1 若要严格统一文字控件样式，建议单独验证 Label 的来源，或统一用 `Text`/自定义文字组件。

5. **`ApplicationWindow` 仍使用系统标题栏**
   - 截图中的最小化/最大化/关闭按钮是 Windows 原生标题栏，不是 Fluent 自绘标题栏。
   - 如果阶段 1 要求五个窗口视觉统一，需要另做无边框/自定义标题栏方案；U0.2 没有把这一点当作 Fluent 样式失败。

6. **当前只验证了系统深色方案**
   - `colorScheme=2`（Dark）。浅色方案、系统主题切换未验证。

7. **Fluent 内部属性只用于诊断**
   - `__config` 是样式实现的内部属性，适合在门禁探针中做指纹，不应被阶段 1 业务代码依赖。

## 11. 未验证项

- 浅色主题下的 Fluent 控件外观；
- 125% 以外 DPI、多显示器拖拽/截图；
- 无边框窗口的缩放、最大化/还原、贴边行为；
- Dialog 用真实鼠标点击标准按钮（本次按任务允许的方式使用 `standardButton().clicked()` 触发，信号链完整）；
- Mica/亚克力背景、`WindowBackdrop`、`GlassSurface`（属于 U0.3）；
- 五个业务窗口的整体换肤与性能；
- 真实用户手工拖动（本次用 Win32 鼠标事件真实拖动，不是只调用 API）。

## 12. 失败项复现

最终运行没有 FAIL 项。若要复现本次验证：

```powershell
cd Docs\ui-phase0\fluent
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\run-probe.ps1
```

预期的最终结果：

```text
PROBE_DONE passed=19 failed=0
=== QML_EXIT_CODE=0 ===
```

如果拖动自动化在个别机器上第一次不生效，`driver.log` 会看到：

```text
DRAG_ATTEMPT ... delta=0,0
```

脚本会进行第二次拖动；第二次仍失败时 QML 会输出：

```text
FAIL child.movedByDrag | distance=0.0
PROBE_DONE passed=18 failed=1
=== QML_EXIT_CODE=1 ===
```

这表示自动化没有实际移动窗口，而不是 `startSystemMove()` 不可调用；应先检查前台窗口/置顶状态与鼠标注入权限，再重跑。不要把这种情况伪报为 PASS。

## 13. 对阶段 1 的建议

1. 五个窗口的根 QML 继续显式 `import QtQuick.Controls.FluentWinUI3`；不要导入 Basic，也不要用 `QT_QUICK_CONTROLS_STYLE=Basic` 之类的环境变量回退。
2. 把主题 token 集中到 Theme，但控件内部颜色优先走 `palette` / `Application.styleHints.colorScheme`，避免和 Fluent 自带调色板打架；浅色/深色都要做一次截图门禁。
3. Dialog 统一使用 `standardButtons` + 标准角色，测试用 `standardButton()` 和 `accepted`/`rejected`，不要依赖“确定/取消”文本。
4. 截图测试使用两条路径：QML 内容抓图（抓页面内 QML Item）+ OS `PrintWindow`（抓完整窗口/模态 Popup）；不要直接抓 `Window.contentItem`。
5. 无边框窗口沿用本次结构：40px 自定义标题栏 + `MouseArea.onPressed: startSystemMove()` + Fluent 关闭按钮；自动化测试允许拖动重试，并在测试前置顶/点击激活。
6. 业务代码不要依赖 `__config` 等 Fluent 私有属性；保留本探针作为升级 Qt 或切换系统主题后的回归检查。
7. 若阶段 1 需要统一自绘标题栏，建议先做一个小样验证 Fluent 控件与自定义标题栏的组合，再批量改五个窗口；本次只验证了 Fluent 控件和无边框子窗口本身。
