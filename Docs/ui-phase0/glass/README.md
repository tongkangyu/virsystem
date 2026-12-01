# U0.3 Theme / 玻璃原型记录

- 结论：**PASS（阶段 0 原型）**
- 构建模块：`virsystem`，`Theme.qml` 单例已注册
- 运行时模块：`runtime-module/virsystem`，由构建输出复制并去掉 `prefer :/qt/qml/...`，供 `qml.exe` 加载
- 探针：`GlassProbe.qml`
- 交互脚本：`test-interactions.ps1`
- 边缘检查：`check-edges.ps1` / `edge-check.log`
- 刷新检查：`GlassRefreshProbe.qml` / `check-refresh.ps1` / `refresh-check.log`
- 文件管理器 Dialog 输入：`FileManagerDialogProbe.qml` / `test-fm-dialog-input.ps1` / `fm-dialog-input.log`

## 验证结果

- 主顶部栏采样区：`QRectF(0, 0, 960, 88)`（56px header + 32px overscan）；目标区 `QRectF(0, 0, 960, 56)`，offset `0,0`，`captureValid=true`
- 子窗口标题栏采样区：`QRectF(0, 0, 460, 80)`（48px title bar + 32px overscan）；目标区 `QRectF(0, 0, 460, 48)`，offset `0,0`，`captureValid=true`
- 窗口尚未显示时子窗口采样区为 `QRectF(0, 0, 0, 0)`、`captureValid=false`，Loader 不创建效果对象
- `HEADER_REFRESH_COUNT=9`、`CHILD_REFRESH_COUNT=7`（刷新请求数）：`scheduleUpdate()` 生效
- 刷新探针：主题变化后 `refreshCount=10`，整张头部像素变化 70000/70000；**仅改高度**（520→620，宽度/采样矩形不变）后 `refreshCount=11`，仍为 52572/70000 像素变化；再改宽度 `800→900` 后 `refreshCount=15`，采样图 `1000×70→1125×70`；Dialog 首次打开目标 `(24,63,372,93)`、采样 `(0,31,428,157)`、valid=true；Dialog 重开后 `refreshCount=25`，图像 53940/53940 像素变化
- 非零目标完全移出背板：`source=(0,0,0,0)`、`captureValid=false`、`effectActive=false`
- 玻璃关闭：`GLASS_OFF_EFFECT_ACTIVE=false`
- 玻璃开启：`GLASS_ON_EFFECT_ACTIVE=true`
- 子窗口拖动：物理 `673,348 → 743,388`（+70,+40）
- 子窗口关闭按钮：`close-button=closed-window`
- Dialog：`DIALOG_ACCEPTED` / `DIALOG_REJECTED`，为窗口内 Popup overlay；主窗口叠加截图 `probe-dialog-overlay.png`
- 文件管理器 Dialog 输入：`FM_DIALOG_NAME_FOCUS=true`、`FM_DIALOG_TEXT` 非空、`FM_DIALOG_ACCEPTED`；标准按钮通过 UIA Invoke 实际触发
- 边缘透明度：`header-glass.png` 和 `child-glass.png` 的采样边缘 `minAlpha=255`，无透明缝；`header-fallback.png` 为半透明纯色回退，`alpha=235`，视觉可读
- 效果层按扩展采样区真实尺寸绘制并偏移，不再用 `anchors.fill` 把 88px 采样压进 56px 目标；空交集返回 0×0 并停用捕获

## 截图

- `header-glass.png`：主顶部栏玻璃
- `header-fallback.png`：玻璃关闭回退
- `child-glass.png`：无边框子窗口标题栏玻璃
- `dialog-glass.png`：Dialog 内容区玻璃
- `file-manager-dialog.png`：文件管理器“新建文件”Dialog 结构玻璃
- `fm-dialog-overlay.png`：文件管理器 Dialog 完整窗口叠加
- `probe-dialog-overlay.png`：文件管理器风格“新建文件”Dialog 打开状态
- `refresh-before.png` / `refresh-after-theme.png` / `refresh-after-height.png` / `refresh-after-width.png` / `refresh-dialog.png` / `refresh-dialog-reopen.png`：刷新验证
- `probe-child-before.png` / `probe-child-after.png`：拖动前后

## 限制

- 真实模糊是 QML `WindowBackdrop` 静态背板的 `MultiEffect` 模糊，不是实际滚动内容/桌面模糊。
- 当前 Dialog 是文件管理器风格原型；实际 `FileManagerWindow.qml` 的 Dialog 接入留到阶段 3。
- `Phase0GlassSurface.qml` 仍有 `unqualified access` lint 风格警告，无 missing-property/type/syntax 错误。
