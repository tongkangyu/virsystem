# 文件管理器浅色样板

用 Qt 6.9.3 的 `qml.exe` 运行 `FluentFileManager.qml`。从仓库根目录执行以下 PowerShell 命令，Qt 安装在其他位置时替换 `qml.exe` 路径。

```powershell
$env:QSG_RENDER_LOOP = 'basic'
& 'C:\Qt\6.9.3\msvc2022_64\bin\qml.exe' (Resolve-Path '.\Docs\ui-preview\FluentFileManager.qml').Path
```

点击「新建」打开弹窗，通过「外观」菜单切换玻璃或减少动态效果。也可以在运行命令末尾加 `-- --dialog` 直接打开弹窗，加 `-- --solid --dialog` 预览纯色弹窗。

样板用内存数据演示目录切换、搜索和新建文件。玻璃默认开启，采样窗口内的静态 QML 背板。Windows 11 深色环境下实测应用仍使用 Fluent 浅色资源。

| 状态 | 文件管理器 | 新建文件 |
| --- | --- | --- |
| 玻璃开启 | [截图](01-file-manager-glass.png) | [截图](02-create-dialog-glass.png) |
| 玻璃关闭 | [截图](03-file-manager-solid.png) | [截图](04-create-dialog-solid.png) |

## 给 UI 执行会话

上面的四张图是已确认的浅色视觉基准。[截图对照页](screenshots.html)适合逐项对比。接手时先运行样板，再在正式文件管理器里接入主窗和「新建文件」弹窗，拿到真实入口的运行证据后再把同一套组件用到其他窗口。样板目前在本地工作目录，独立工作树或仅从 GitHub 拉取的副本需要先拿到 `Docs/ui-preview/`。

| 样板位置 | 接入时复用的做法 |
| --- | --- |
| [FluentFileManager.qml](FluentFileManager.qml) 的 `palette` 和 `Application.styleHints.colorScheme` | 通过正式应用的主题状态统一设置 Fluent 控件资源和调色板。浅色基准用 `#f3f3f3` 窗口底色、`#ffffff` 文件区、`#1b1b1b` 正文和 `#646464` 次级文字。`#0067c0` 用在主要操作、焦点和选中标记。样板在启动时固定浅色，正式版应保留原有主题切换。 |
| [PreviewGlass.qml](PreviewGlass.qml) 及主窗的用法 | 用静态背板采样、模糊和圆角遮罩作为材质实现的参考。默认开启，关闭时用 `Loader` 卸载采样和模糊，保留纯色底。模糊放在窗口装饰和弹窗背景，文件列表始终用不透明表面。保持采样尺寸与源坐标一致，圆角遮罩只应用在材质背景层。 |
| `createDialog` 的 `background` 和 `contentItem` | 一个 8px 圆角外壳统一承载材质、细边框和阴影。自定义外壳时清零控件自带的阴影留边。标题、表单和按钮区靠留白和一条细分隔线组织，内容区和按钮区共用外壳。样板内边距为 28px，可随正式表单内容调整。 |
| `PanelEnter` 和「外观」菜单 | 复用浮层入场的 `scale` 弹簧，从 `0.96` 回到 `1`，`spring: 3.0`、`damping: 0.30`、`epsilon: 0.001`。保留减少动效选项，布局尺寸在动画期间保持稳定。 |

接入生产窗口时，以 [FileManagerWindow.qml](../../qml/virsystem/pages/FileManagerWindow.qml) 现有的目录数据、文件及目录创建、操作回调和窗口生命周期为准。样板中的 `files`、`validName()` 和 `createPreviewFile()` 只服务于演示。按项目重设计计划保留 bridge/kernel 调用语义及核心文件边界。

### 检查接入效果

- 从正式应用打开文件管理器，在同一窗口尺寸和 Windows 缩放下，从相同目录截取主窗和新建弹窗的玻璃开、关四张图，与上面的样板图成对比较。核对连续的浅色表面、单层圆角弹窗、蓝色强调范围、文件列表白底及文字对比度。记录正式数据或控件引起的视觉差异。
- 在 Windows 深色系统下选择应用浅色，核对 Fluent 输入框、主按钮、次按钮和窗口表面一起切到浅色。来回切换玻璃并重复打开弹窗，检查圆角边缘、纯色回退、焦点、输入和取消。
- 用隔离运行目录验证正式应用中的创建文件、创建目录和取消。正常与减少动效各开关一次弹窗，附短录屏或描述实测转场结果。截图用来核对静态外观，操作证据用来核对交互。
- 首次接入的结果用这组正式运行图和操作记录做一次视觉复核。出现浅色外壳配深色输入框、弹窗又套多层底板、列表做成玻璃或新增大面积强调色时，先修正该差异再推广。其余窗口继续使用同一主题、材质和浮层实现。

可以将下面这段直接发给执行会话。

> 先在当前工作区读 `Docs/ui-preview/README.md`，运行 `FluentFileManager.qml` 并对照 `screenshots.html`。以已确认的浅色样板为准，在正式 `FileManagerWindow.qml` 接入主窗材质和「新建文件／目录」弹窗，共用主题、玻璃和浮层动效实现，保留正式数据及 bridge 调用行为。完成后按 README 提供正式入口的四张对照图和交互验证结果，供下一批窗口接入时复用。
