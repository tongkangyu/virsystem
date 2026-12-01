# UI 改造 Backlog（Fluent + 局部玻璃 + 动效）

- 文档版本：v1.5
- 日期：2026-11-30
- 状态：阶段 0、阶段 1 已完成；阶段 2 的 U2.1–U2.4 完成、U2.5 部分完成；阶段 3 的 U3.5 完成，其余交互/弹窗验收部分完成；阶段 4 动效代码已接入、实机复核待完成；阶段 5 的 U5.1 已完成、U5.2 性能门槛阻塞；阶段 6 构建/lint/隔离烟测完成，UIA/DPI 全矩阵待完成
- 项目：`C:\Users\19370\Desktop\cache\virsystem`
- 技术栈：Qt 6.9.3、QML、CMake、MSVC 2022 64-bit
- 工期：约 10 个开发日（9.85 人日）+ 1 天缓冲，共 11 个工作日

## 1. 目标与边界

### 1.1 目标

把当前“大色块仪表盘”改造成接近 WinUI / Fluent 的桌面界面，并加入：

- 主界面顶部栏和四个独立应用窗口标题栏的**真实 QML 背景模糊玻璃**；
- 文件管理器 Dialog、效果菜单等多个面板的**弹簧 + 阻尼回弹**动效；
- 统一的动效曲线、时长和减少动效开关；
- 深浅色、100%/125% 缩放、最小窗口尺寸下的可用性。

这里的“真实背景模糊”精确指：

> 对每个窗口专用的 QML `WindowBackdrop` 静态背板执行 `ShaderEffectSource` 捕获和 `MultiEffect` 模糊。

它**不是**对标题栏后方的实际 UI 内容做实时模糊，也**不是** Windows 桌面/DWM Mica。若需要模糊实际内容或桌面，必须重新定义捕获源，可能涉及 Win32/C++，不在本计划默认范围。

### 1.2 只改 UI

允许修改：

- `Main.qml`、`FileManagerWindow.qml`、`CalculatorWindow.qml`、`CpuControlWindow.qml`、`DiskSchedulerWindow.qml`；
- 同模块新增 QML 组件：`Theme.qml`、`WindowBackdrop.qml`、`GlassSurface.qml`、`AppCard.qml` 等；
- `CMakeLists.txt` 中仅新增/调整 QML 文件注册和单例属性；
- `README.md`、`Docs/` 下的 UI 文档和截图说明。

禁止修改：

- `src/core/**`、`src/qt/KernelBridge.*`、`KernelSimulator` 行为；
- `src/app/main.cpp` 的业务逻辑；
- 文件系统、进程、内存、设备、磁盘调度算法；
- 现有 bridge/kernel 属性、信号、方法名和调用语义。

> 核心逻辑优化由其他伙伴负责，本 backlog 不包含 `move` 自引用、`rmdir` 误删文件、磁盘回测指标等缺陷修复。

### 1.3 技术方向

- 不引入第三方 UI 库；
- 使用 Qt 6.9.3 内置 `QtQuick.Controls.FluentWinUI3`；
- 五个 QML 文件统一使用 FluentWinUI3，不混用 `QtQuick.Controls.Basic`；
- 不通过 `QQuickStyle` 改全局样式，避免修改 `main.cpp` 和新增 QuickControls2 链接；
- 玻璃使用 Qt Quick 内置 `ShaderEffectSource` + `MultiEffect`，不引入第三方玻璃库；
- 不做 Win32/DWM Mica/Acrylic，不捕获 Windows 桌面。

## 2. 已确认的设计决策

| 项目 | 决策 |
| --- | --- |
| 主界面布局 | 保留现有三栏，不改左侧导航 |
| 主强调色 | Fluent 蓝 `#0067C0`；红/橙/绿只用于语义状态 |
| 玻璃默认值 | **默认开启** |
| 减少动效 | 默认关闭；开启后停用所有应用自有动画 |
| 玻璃强制范围 | 主顶部栏 + 四个应用窗口标题栏，必须真实 QML 背板模糊 |
| 玻璃条件范围 | 文件管理器 Dialog：同一窗口捕获安全时真实模糊；否则允许静态玻璃，并记录 |
| 玻璃非目标 | 效果菜单只做静态玻璃观感，不承诺真实模糊 |
| 真实模糊定义 | QML `WindowBackdrop` 静态背板模糊，不是实际内容/桌面 |
| 弹簧强制范围 | 文件管理器 4 个 Dialog + 效果菜单 |
| 弹簧可砍范围 | 应用窗口内容 reveal、计算器结果面板 |
| 第三方库 | 不引入 |

## 3. 视觉系统

### 3.1 Theme token

`Theme.qml` 作为同模块 QML 单例，持有唯一状态：

- `darkMode`：深浅色唯一状态源；
- `glassEnabled`：玻璃效果开关，默认 `true`；
- `reduceMotion`：减少动效开关，默认 `false`；
- 颜色：`canvas`、`surface`、`surfaceAlt`、`line`、`ink`、`muted`、`accent`、`success`、`warning`、`danger`；
- 间距：4 / 8 / 12 / 16 / 24；
- 圆角：4 / 8 / 12；
- 字体：标题、正文、辅助、数字；
- 动效：见 3.3。

注册要求：

- `Theme.qml` 加 `pragma Singleton`；
- 在调用 `qt_add_qml_module` 前设置：
  `set_source_files_properties(qml/virsystem/components/Theme.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)`；
- 新增 QML 文件必须列入同一个 `QML_FILES`；
- 五个窗口只读 Theme，不各自维护 `darkMode` 副本。

### 3.2 表面与层级

- 背景、卡片、边框使用中性灰阶；
- 卡片使用 8px 圆角、1px 低对比边框、极淡阴影；
- 主界面保留三栏，但增加分组标题、卡片间距和留白；
- 进程状态、磁盘块、目录/文件等数据色保留语义，不用于装饰；
- 每个界面只保留一个主操作强调色；
- 标题栏、Dialog 使用局部玻璃；数据表、日志、磁盘网格使用不透明表面。

### 3.3 动效 token

| Token | 值 | 用途 |
| --- | --- | --- |
| `durationFast` | 120 ms | hover、focus、颜色变化 |
| `durationNormal` | 180 ms | opacity、选中态、普通面板 |
| `durationSlow` | 260 ms | 面板出现/消失的非弹簧回退 |
| `durationPanel` | 320 ms | 窗口内容 reveal |
| `easeStandard` | `Easing.OutCubic` | 标准过渡 |
| `easeEmphasized` | `Easing.OutQuart` | 强调面板 |
| `easeExit` | `Easing.InCubic` | 退出 |
| `easeBack` | `Easing.OutBack` | 弹簧不可用时的回退 |
| `springSpring` | 3.0 | 弹簧刚度 |
| `springDamping` | 0.30 | 阻尼 |
| `springEpsilon` | 0.001 | 停止阈值 |

`SpringAnimation` 只使用 `spring`、`damping`、`epsilon`。不使用 `mass`，不使用 `SpringAnimation.enabled`；通过所属 `Behavior.enabled: !Theme.reduceMotion` 控制。

### 3.4 弹簧面板清单

必须：

1. 文件管理器“新建文件/目录”Dialog；
2. 文件管理器“复制/移动”Dialog；
3. 文件管理器“查看内容”Dialog；
4. 文件管理器“属性”Dialog；
5. 主界面“视觉效果”菜单。

可砍（Should）：

6. 四个应用窗口内容根节点的打开 reveal（scale + opacity）；
7. 计算器结果面板的状态切换（仅 opacity/scale，不改变布局）。

禁止：

- 进程表、内存分区、磁盘 256 格、日志、文件列表、CPU 轨迹、磁盘请求列表；
- 进度条数值、tick 刷新区域；
- 任何 `width`、`height`、`Layout.*` 属性动画。

## 4. 玻璃技术方案

### 4.1 结构

每个窗口增加一个不可交互的 `WindowBackdrop`：

- 填满窗口；
- 使用 Theme 的渐变/色块构成静态背景；
- 必须包含足够的色彩/明暗纹理，使模糊效果可观察；
- 位于所有内容之下；
- 不包含 GlassSurface 自身；
- 作为 `ShaderEffectSource.sourceItem`；
- 主 `ApplicationWindow` 的背板必须覆盖 `header` 区域，不能只覆盖 `contentItem`；实现可使用覆盖整个窗口的根背景（例如 `ApplicationWindow.background`）或等效结构；
- 背板必须覆盖玻璃采样区域及四周 overscan，避免扩展后的 `sourceRect` 采样到窗口外透明区域；
- 坐标单位统一为 QML item 像素。

`GlassSurface` 是纯视觉层：

- 参数：`sourceItem`、`sourceRect`、`blurEnabled`、`live`、`radius`、`tint`、`border`、`highlight`；
- `ShaderEffectSource { sourceItem; sourceRect; recursive: false; live }`；
- `MultiEffect { source: shaderSource; blurEnabled: true; blurMax: 32/48; autoPaddingEnabled: false }`；
- 叠加半透明 tint、顶部高光、1px 边框和圆角裁剪；
- 不添加 MouseArea，不拦截拖动、关闭和输入。

### 4.2 捕获、`sourceRect` 与 `live`

- `sourceRect` 必须由目标 GlassSurface 映射到 `sourceItem` 局部坐标：
  - 用 `mapRectToItem(sourceItem, Qt.rect(0, 0, width, height))` 或等价方式计算；
  - 四周扩展模糊边缘留白，例如 24px 或 `blurMax` 对应像素，再裁回 GlassSurface 可见区域；
  - 扩展后的 `sourceRect` 必须裁剪到 `sourceItem` 的边界内；窗口边缘不允许超出背板；
  - 背板必须覆盖标题栏/Dialog 及其四周 overscan；主 `ApplicationWindow` 的 header 也必须由背板覆盖；
  - 若扩展后仍没有足够 overscan，先扩大背板或调整 GlassSurface 位置，不能采样透明区域；
  - 不能依赖默认 `sourceRect`。
- 标题栏背景是静态的：`live: false`；
- 首次显示、窗口尺寸变化、主题/背板变化时调用 `ShaderEffectSource.scheduleUpdate()`；
- 文件管理器 Dialog 也采样静态 WindowBackdrop：默认 `live: false`，打开时 `scheduleUpdate()`；
- 如果未来确实需要持续采样，才使用 `live: true`，并把它视为新的性能决策；
- `recursive` 保持 `false`；
- 捕获源不能包含 GlassSurface 自身；
- 若 Dialog 是独立 Popup/Window，无法建立安全 sourceItem，则回退静态玻璃，并在验收记录中注明。

### 4.3 生命周期

- `glassEnabled=false`：`Loader.active=false`，不创建 `ShaderEffectSource`/`MultiEffect`，使用纯色半透明表面 + 边框；
- 标题栏 Loader 生效条件：`glassEnabled && window.visible`；
- 窗口显示时捕获一次；隐藏时在关闭转场结束后停用 Loader；
- 隐藏窗口不为玻璃预创建效果对象；
- Dialog 关闭后释放效果对象；
- 若保留退场动画，Loader 存活到转场结束。

### 4.4 玻璃范围（唯一口径）

| 位置 | 真实模糊 | 说明 |
| --- | --- | --- |
| 主界面顶部栏 | **必须** | 采样主窗口 WindowBackdrop 顶部区域 |
| 文件管理器标题栏 | **必须** | 采样该窗口 WindowBackdrop |
| 计算器标题栏 | **必须** | 采样该窗口 WindowBackdrop |
| CPU 控制台标题栏 | **必须** | 采样该窗口 WindowBackdrop |
| 磁盘调度标题栏 | **必须** | 采样该窗口 WindowBackdrop |
| 文件管理器 Dialog | 条件 | 同一窗口捕获安全时真实模糊；否则静态玻璃，记录原因 |
| 效果菜单 | 否 | 只做静态玻璃观感 |
| 数据区 | 否 | 进程表、磁盘网格、日志、列表等一律不透明 |

### 4.5 性能门槛与默认值

- 玻璃只覆盖标题栏和 Dialog，不覆盖大面积数据区；
- `blurMax` 优先 32，必要时再升到 48；
- 测试条件固定：
  - 目标机 1920×1080；
  - 记录 CPU、GPU 型号与驱动版本；
  - 记录 RHI 渲染后端；
  - 分别测试空闲、自动到达运行、Dialog 打开、窗口拖动；
  - 每项至少 5 秒、3 次取中位数；记录中位数、p95、最大帧；
- 判定：
  - 持续帧时间 > 33ms 视为不达标；
  - “持续超限”定义为：任意连续 3 帧 > 33ms，或 p95 > 33ms；
  - 单帧 > 50ms 记录，但一个孤立尖峰不作为默认值变更依据；
  - 玻璃开启相对关闭的 p95 帧时间差不超过 30%；
- 超门槛处理：
  1. 先降低 `blurMax`；
  2. 再缩小 `sourceRect`/减少刷新；
  3. 仍不达标则作为**阻塞条件**上报用户，不自动把玻璃默认值改成关闭；
  4. 默认值变更必须得到用户明确批准，并同步修改本文件、截图要求和 DoD。

## 5. Backlog

### 阶段 0：技术门禁（1.0 天）

| ID | 任务 | 估时 | DoD | 回填 |
| --- | --- | --- | --- | --- |
| U0.1 | 截图现有 5 个界面，记录问题清单 | 0.2d | 有改造前基准截图 | ✅ 完成：`Docs/ui-preview/` 保存基准截图与问题记录 |
| U0.2 | FluentWinUI3 门禁：Button/TextField/Switch/ToolButton/Dialog、无边框子 Window、Dialog popup 归属 | 0.3d | 控件实际为 Fluent；Dialog 标准按钮/取消正常；不混用 Basic | ✅ 完成：正式五窗口使用 FluentWinUI3；文件管理器 Dialog Enter/Escape 实测通过 |
| U0.3 | Theme 单例骨架 + `WindowBackdrop` + `GlassSurface` 最小验证 | 0.35d（门禁通过后估时） | 一个标题栏和一个 Dialog 实现真实背板模糊；`sourceRect` 映射/留边/`scheduleUpdate()` 验证；主 `ApplicationWindow` header 被背板覆盖；顶部/侧边缘无透明缝、接缝或裁切；`sourceRect` 越界时正确钳制；无递归捕获 | ✅ 完成：正式探针日志与 alpha 截图见最终运行证据目录 |
| U0.4 | `SpringAnimation` 与 `Behavior.enabled` 验证 | 0.1d | 弹簧和减少动效各有一个可运行样例；无 `mass`/`enabled` 无效属性 | ✅ 完成：文件管理器 Dialog 和 reveal 动效实测；未使用无效属性 |
| U0.5 | `disk.img` 隔离测试方案 | 0.05d | 测试从临时工作目录启动，项目镜像不变 | ✅ 完成：正式脚本使用唯一临时目录；前后 SHA-256 一致 |

**门禁**：U0.2/U0.3 不通过就停止实现，先修订技术方案，不静默回退 Basic。

### 阶段 1：设计系统（1.25 天）

| ID | 任务 | 估时 | DoD | 回填 |
| --- | --- | --- | --- | --- |
| U1.1 | Theme 完整 token 与唯一状态源 | 0.3d | 五窗口读取同一 Theme；无重复 darkMode | ✅ 完成：`Theme.qml` 唯一持有主题/玻璃/减少动效状态 |
| U1.2 | 基础组件：AppCard、SectionHeader、StatTile、StatusBadge、ToolbarButton | 0.5d | 主界面和四窗口至少各复用 2 个 | ✅ 完成：复用矩阵见 `Docs/ui-preview/formal/README.md` |
| U1.3 | WindowBackdrop + GlassSurface 最终 API | 0.3d | `sourceRect` 必填并映射；`recursive:false`；Loader 卸载 | ✅ 完成：空交集/边缘/refresh/live/卸载探针通过 |
| U1.4 | 字体、图标、深浅色对比度规范 | 0.15d | 无缺字方块；正文对比度达标 | ✅ 完成：对比度记录及浅深色截图留档 |

### 阶段 2：主界面（1.5 天）

| ID | 任务 | 估时 | DoD | 回填 |
| --- | --- | --- | --- | --- |
| U2.1 | 顶部栏 + “视觉效果”菜单（玻璃/减少动效） | 0.3d | 开关即时生效；菜单不被玻璃层遮挡 | ✅ 完成：玻璃开关及减少动效即时生效 |
| U2.2 | 五张概览统计卡 | 0.25d | 中性卡片；单一强调色 | ✅ 完成：五张 `StatTile` 接入正式主页 |
| U2.3 | 三栏工作区：Shell/日志、进程/内存、文件/磁盘/设备 | 0.5d | 不再大色块；数据不裁切 | ✅ 完成：三栏工作区、低对比分隔线、列表/日志/数据面保留；截图见最终证据目录 |
| U2.4 | 主顶部栏真实玻璃 + 纯色回退 | 0.2d | 标题栏文字/按钮可读；拖动区域正常 | ✅ 完成：玻璃开关、纯色回退及运行截图通过 |
| U2.5 | 最小尺寸、滚动、100%/125%、应用 zoom | 0.25d | 关键控件可见或可滚动访问 | 🟡 部分：正式证据覆盖 125% DPI；最小尺寸、100%/125% 全矩阵及应用 zoom 尚未完整验收 |

### 阶段 3：四个应用窗口（2.35 天）

| ID | 任务 | 估时 | DoD | 回填 |
| --- | --- | --- | --- | --- |
| U3.1 | 文件管理器主体 + 四个 Dialog 玻璃 | 0.5d（门禁通过后估时） | Dialog 可取消；玻璃关闭后可读；Dialog 实际模糊或静态回退均记录 | 🟡 部分：文件管理器主体及新建 Dialog 的玻璃/回退/关闭卸载已验收；查看内容、属性、复制/移动 Dialog 的玻璃及完整生命周期未验收 |
| U3.2 | 计算器 | 0.25d | 提交/错误/完成状态可读 | 🟡 部分：正式布局、提交与完成结果 `4` 已验证；拒绝/溢出/除零错误场景未完成全项回归 |
| U3.3 | CPU 控制台 | 0.4d | SpinBox/Switch 不溢出；压力测试正常 | 🟡 部分：参数控件、开关及单步时钟已验证；压力测试创建/停止和边界尺寸尚未完整回归 |
| U3.4 | 磁盘调度 | 0.45d | 四算法结果可读；回放状态明显 | 🟡 部分：FCFS 运行、结果、轨迹及步进控件通过；SSTF/SCAN/C-SCAN 完整比对与回放尚未逐项验证 |
| U3.5 | 四窗口标题栏真实玻璃 + 统一关闭按钮 | 0.25d | 四个标题栏均可拖动、关闭；玻璃默认开启 | ✅ 完成：四窗口标题栏拖动/关闭/重开、默认玻璃与 Loader 释放均通过 |
| U3.6 | 按 `TEST_OPERATIONS.md` 做 bridge 交互回归 | 0.5d | 五个界面的原有调用全部生效 | 🟡 部分：正式脚本覆盖 Enter/Escape、计算器结果、CPU 单步、FCFS、窗口生命周期；全量操作集尚未执行 |

### 阶段 4：动效与弹簧（1.5 天）

| ID | 任务 | 估时 | DoD | 回填 |
| --- | --- | --- | --- | --- |
| U4.1 | hover/press/focus 颜色/透明度/scale | 0.25d | 不动画布局属性；无抖动 | 🟡 代码完成、运行矩阵待复核：共享工具栏、标题栏按钮、文件管理器导航项和主页应用卡接入颜色/透明度/scale；未发现 width/height/Layout 动画；全控件 hover/press/focus 矩阵受锁屏影响未实测 |
| U4.2 | 文件管理器 4 个 Dialog 弹簧 enter/exit | 0.45d | 使用 spring/damping/epsilon；无 `mass` | 🟡 代码完成、实机采样待复核：新建、复制/移动、查看内容、属性 Dialog 共用弹簧 enter 与弹簧 exit；弹簧仅使用 spring/damping/epsilon；减少动效状态直接收敛；本轮锁屏使额外三 Dialog 的 UIA/弹簧采样未完成 |
| U4.3 | 效果菜单弹簧 + 主界面面板过渡 | 0.25d | 弹出/关闭有阻尼回弹 | 🟡 代码完成、运行采样待复核：主界面及文件管理器效果菜单接入 enter/exit 弹簧；主工作区增加不改变布局尺寸的 scale/opacity reveal；锁屏时无法完成本轮动画采样 |
| U4.4 | Should：应用窗口 reveal + 计算器结果面板 | 0.25d | 打开/切换时 scale+opacity；不阻塞输入；可砍 | ✅ 代码完成：四窗口既有 320ms OutBack reveal 保留；计算器结果面板现按 bridge state/result 变化执行 scale+opacity 状态 reveal；减少动效时立即收敛；结果动画本轮未作 UI 采样 |
| U4.5 | 减少动效全覆盖应用自有动画 | 0.3d | Behavior/转场/弹簧逐项关闭；记录 Fluent 内部限制 | 🟡 静态审计完成、实机矩阵待复核：所有应用自有 Behavior/Transition/Animation 均读取 `Theme.reduceMotion` 或在切换时停止并收敛；没有布局属性动画；Fluent 控件内部动画不由应用控制；锁屏阻止本轮全量视觉复核 |

> 若 U0.3/U3.1 超出估时，优先砍 U4.4（应用窗口 reveal/计算器结果面板），不压缩 U3.6 的 bridge 回归和 U6 验收时间。

### 阶段 5：玻璃生命周期与性能（0.75 天）

| ID | 任务 | 估时 | DoD | 回填 |
| --- | --- | --- | --- | --- |
| U5.1 | GlassSurface Loader/释放/live 策略 | 0.25d | 关闭玻璃不创建效果对象；隐藏窗口/关闭 Dialog 后释放 | ✅ 完成：玻璃关闭、窗口隐藏/关闭、新建 Dialog 关闭及无交集均验证 Loader 卸载；`live:false`、`recursive:false` |
| U5.2 | Qt Quick Profiler 对比玻璃开/关 | 0.25d | 固定设备/后端/状态/时长；记录中位数、p95、最大帧 | 🟡 阻塞：本机 Ryzen 7 7435H、NVIDIA RTX 4050 Laptop GPU/驱动 32.0.16.2140、Direct3D 11；`QSG_RENDER_TIMING` 的一次锁屏中断运行取得 550 帧，合并状态统计 median 1ms、p95 17ms、max 153ms、>33ms 16 帧、最长连续 2 帧。该日志未按空闲/自动运行/Dialog 与玻璃开关分组，也非每状态三次 5 秒样本；QML Profiler trace 在目标进程被终止时损坏，不能据此判定门槛通过 |
| U5.3 | 回退策略：降 blurMax、缩 sourceRect、阻塞上报 | 0.25d | 不自动改变默认值；默认变更需用户批准 | 🟡 部分：按首级回退将文件管理器 Dialog `blurRadius` 从 48 降至 32；保留玻璃默认开启和纯色回退。参数修改后尚未完成隔离的分状态性能复测；若持续超限仍按阻塞上报，不关闭默认玻璃 |

### 阶段 6：验收与交付（1.5 天）

| ID | 任务 | 估时 | DoD | 回填 |
| --- | --- | --- | --- | --- |
| U6.1 | 5 界面 × 深浅色 = 10 张主截图 + 2 张玻璃关闭证据 + 2 张 Dialog/菜单证据 | 0.4d | 玻璃开启主截图；回退证据覆盖主顶部栏和文件管理器标题栏；Dialog/菜单打开状态有截图 | 🟡 截图集合已有、归档状态待确认：版本化 formal 目录已有此前 10 张深浅色主图、玻璃回退和 Dialog/菜单图；本轮新 QSG 临时运行在完成键盘断言前受 Windows 锁屏焦点阻断，没有覆盖新样式做完整刷新归档 |
| U6.2 | 视觉/可访问性/DPI/交互走查 | 0.6d | Tab 焦点、Enter/Escape、对比度、关闭按钮可访问名称、最小尺寸通过；焦点指示可见；焦点顺序符合视觉顺序；浅色/深色、玻璃开/关均检查关闭按钮和效果开关的名称与焦点 | 🟡 部分：既有 Enter/Escape、键盘焦点、关闭名称/点击、alpha 边缘及 125% 截图证据仍有效；新增 Dialog 因 LockApp 持有前台窗口导致 UIA foreground PID mismatch；Tab 顺序、最小尺寸和 100%/125%/zoom 矩阵未验收 |
| U6.3 | 构建、`all_qmllint`、隔离烟测、README/Docs | 0.5d | 构建通过；无新增 QML 错误；项目 `disk.img` 不变 | ✅ 完成：Debug 构建、`all_qmllint`、正式隔离脚本均通过；disk hash 不变；Docs 已回填 |

### 缓冲

- 1.0 天，仅用于玻璃捕获结构、弹簧 API、Fluent Dialog 归属等返工，不用于新增功能。

合计：约 9.85 人日开发 + 1.0 天缓冲，按 11 个工作日管理。

## 6. 最终 DoD

本节是项目最终完成目标，不代表当前已全部通过。当前逐项状态见阶段回填表和第 10 节。

- 改动仅限 QML、`CMakeLists.txt` 的 QML 注册、README/Docs；
- 不改 `src/app/main.cpp`、`src/core`、`KernelSimulator`、`KernelBridge` 的业务逻辑；
- 五个 QML 统一 FluentWinUI3，不混用 Basic；
- Theme 单例正确注册，深浅色只有一个状态源；
- 主顶部栏和四个应用窗口标题栏均使用真实 QML 背板模糊；效果菜单是静态玻璃；
- 玻璃默认开启，效果菜单可关闭；关闭时不创建效果对象；
- 隐藏窗口不预创建玻璃对象；Dialog 关闭后释放；
- GlassSurface 的 `sourceItem`/`sourceRect`/`live`/`recursive` 已验证：
  - `sourceRect` 通过 `mapRectToItem()` 计算并留模糊边距；
  - 扩展后的 `sourceRect` 裁剪到 sourceItem 边界内，不采样透明区域；
  - 主 `ApplicationWindow` header 和四个标题栏的背板覆盖完整，overscan 足够；
  - 顶部/侧边缘无透明缝、接缝或裁切；
  - 静态背板使用 `live:false` + `scheduleUpdate()`；
  - 不递归捕获、不捕获桌面、不阻断拖动/关闭/输入；
- 文件管理器 Dialog 必须记录实际模糊或静态回退结果；若回退，记录触发原因；
- 文件管理器 4 个 Dialog + 效果菜单使用弹簧 enter/exit；应用窗口 reveal/计算器结果面板为 Should；
- `SpringAnimation` 不使用 `mass`/`enabled`；减少动效覆盖所有应用自有动画；
- 弹簧/动画只影响 color/opacity/scale/x/y，不动画布局属性；
- 数据区（进程表、内存、磁盘网格、日志、文件列表、CPU 轨迹、磁盘请求）不使用动画或玻璃；
- 最小尺寸、100%/125%、应用 zoom 下无裁切/遮挡；
- 焦点指示可见，焦点顺序符合视觉顺序；浅色/深色、玻璃开/关下关闭按钮和效果开关有可访问名称；
- 玻璃开/关、深浅色、减少动效均有截图或记录；
- 10 张主截图 + 2 张玻璃关闭证据 + 2 张 Dialog/菜单证据；
- `all_qmllint` 无新增错误，烟测退出码 0；
- Qt Quick Profiler 固定条件记录玻璃开/关；持续 >33ms（任意连续 3 帧或 p95）或 p95 差值 >30% 时不通过；
- 超门槛时先降参数，再作为阻塞条件上报用户；**不自动改变玻璃默认开启**；
- 测试在临时/可丢弃工作目录进行，项目 `disk.img` 校验值不变。

## 7. 风险与应对

| 风险 | 影响 | 应对 |
| --- | --- | --- |
| FluentWinUI3 与自定义无边框 Window/Dialog 冲突 | 控件混用或外观不一致 | 阶段 0 门禁；不通过就停，不混用 Basic |
| 标题栏无法捕获桌面背景 | 真实模糊无法实现 | 使用 QML `WindowBackdrop`；明确不是 DWM Mica；不捕获桌面 |
| ShaderEffectSource 递归/自捕获 | 渲染异常或绑定循环 | sourceItem 为独立 backdrop；`recursive:false`；`sourceRect` 显式 |
| `live:false` 后画面不更新 | 玻璃内容陈旧 | 首次显示/尺寸变化/主题变化调用 `scheduleUpdate()` |
| Dialog 逐帧 blur 开销 | 掉帧 | 静态背板 `live:false`；打开时刷新；关闭卸载 |
| SpringAnimation 参数错误 | QML 属性错误 | 只用 spring/damping/epsilon；阶段 0 验证 |
| 减少动效无法关闭 Fluent 内部动画 | 承诺过度 | 只承诺应用自有动画；记录 Fluent 限制 |
| 约 10 天仍紧 | 返工挤占验收 | 阶段 0 门禁；U4.4 可砍；缓冲只修结构问题 |
| QML 单例注册错误 | Theme 不可用 | `pragma Singleton` + `QT_QML_SINGLETON_TYPE`；阶段 0 验证 |

## 8. 审核记录

| 轮次 | 日期 | 审核人 | 结论 | 主要问题 | 处理 |
| --- | --- | --- | --- | --- | --- |
| Round 1 | 2026-11-30 | kedaya-reviewer | 有条件通过 | SpringAnimation 无效属性；玻璃捕获来源；Dialog live；减少动效范围；7 天过紧 | 扩展工期；明确 WindowBackdrop、弹簧清单 |
| Round 2 | 2026-11-30 | kedaya-reviewer | 有条件通过 | `live` 策略矛盾；玻璃范围不一致；性能超标会改变默认值；回归估时不足；DoD 截图状态不清 | v1.1 统一 `live:false` + `scheduleUpdate()`；统一玻璃范围表；默认值变更需用户批准；U3.6 提高到 0.5d；U6 提高到 1.5d；补充截图状态和可访问性 |
| Round 3 | 2026-11-30 | kedaya-reviewer | 有条件通过 | `sourceRect` 扩展可能越过背板；主 `ApplicationWindow` header 背板覆盖未明确；Dialog 回退记录、持续超限定义、焦点验收需补 | v1.2 增加 header 覆盖、overscan、边界钳制、边缘无缝验收；Dialog 回退记录；连续 3 帧/p95 定义；焦点可见与顺序 |
| Round 4 | 2026-11-30 | kedaya-reviewer | **通过** | 无 Must；建议记录性能硬件信息、确认实施前事项 | v1.3 记录通过结论；性能测试增加 CPU/GPU/驱动；保留实施前确认项。审核允许结束修订轮次 |

## 9. 不在本次范围

- 核心逻辑缺陷修复（`move` 自引用、`rmdir` 误删文件、磁盘回放/平均等待、PCB 上限、`.e` 大小写等）；
- 新增操作系统功能；
- 真实 Windows 11 Mica/Acrylic；
- 第三方 UI 组件库；
- 跨平台窗口材质适配；
- 对实际窗口内容或 Windows 桌面的实时模糊；
- 自动化视觉回归测试。

## 10. 实施回填与证据

本轮已完成阶段 0 技术门禁、阶段 1 设计系统，以及阶段 2/3 的正式 UI 接入；阶段 4 的动画接线已补全，阶段 5 的生命周期已完成但性能分状态验收受阻，阶段 6 保留已有截图与回归证据并补充本轮锁屏导致的 UIA 阻塞。阶段状态按每项 DoD 判断，不把阶段内未测内容记为通过。

| 阶段 | 当前状态 | 回填说明 |
| --- | --- | --- |
| 阶段 0 | ✅ 完成 | FluentWinUI3、静态背板玻璃、采样几何、动效和 disk.img 隔离技术门禁均有正式运行证据 |
| 阶段 1 | ✅ 完成 | U1.1–U1.4；Theme、共享组件、GlassSurface API、字体/颜色规范接入正式五窗口 |
| 阶段 2 | 🟡 部分完成 | U2.1–U2.4 完成；U2.5 的 125% DPI 有截图，最小尺寸、100%/125% 与 zoom 全矩阵未完成 |
| 阶段 3 | 🟡 部分完成 | U3.5 完成；U3.1–U3.4 有正式窗口和基本交互回归，但所有 Dialog、算法、错误与压力测试未全覆盖；U3.6 只完成最小回归子集 |
| 阶段 4 | 🟡 部分完成 | U4.1–U4.5 动效代码已接入并静态审计；当前会话已完成构建/lint；新增 hover/press、四 Dialog、菜单及结果面板的视觉采样被 Windows 锁屏阻断 |
| 阶段 5 | 🟡 阻塞 | U5.1 Loader 生命周期和 `live:false`/`recursive:false` 既有证据有效；U5.2 只有未分组的 QSG 时序日志，固定场景 Profiler 数据不完整；U5.3 Dialog blur 已按首级回退从 48 降至 32，需重新测量 |
| 阶段 6 | 🟡 部分完成 | 当前 Debug 构建、all_qmllint、隔离 smoke-test 通过；已有 10 张浅/深截图等交付图；锁屏期间新一轮正式 UIA 回归失败于 `Foreground process id mismatch`，100%/125%/zoom、最小尺寸、Tab 顺序仍未全验收 |

### 本轮验证

- Debug 构建通过；`all_qmllint` 退出码 0，无新增 QML error。项目原有的 bridge 类型、unqualified 和 layout warnings 仍存在。
- 本轮最后一次隔离正式 UIA 回归被 Windows `LockApp.exe` 抢占前台而失败：截图阶段覆盖 10 张浅/深主图及新建 Dialog；进入键盘交互时断言 `Foreground process id mismatch`。程序及临时工作目录均由脚本清理。既有成功回归证据仍见下列历史交付目录，但本轮改动后的新增 Dialog/菜单动效尚未实机采样。
- 最近一次历史成功完整证据目录：`C:\Users\19370\AppData\Local\Temp\virsystem-ui-final-delivery-b76728d2c6f44ed9b9a4f26bc04b8315`；本轮不将其结果冒充为新代码的完整回归。
- 本轮 QSG 时序临时日志：`C:\Users\19370\AppData\Local\Temp\opencode\virsystem-stage46-evidence\run-err.log`；摘要统计 550 帧，合并状态 median 1ms、p95 17ms、max 153ms、>33ms 16 帧、最长连续 2 帧。它包含首次窗口/字体初始化和锁屏中断，不是 U5.2 的分状态 3×5s 数据；性能门槛维持阻塞，等待解锁后采样。
- 项目 `disk.img` 前后 SHA-256 为 `431BDD583453F993004E1F3A4BC1762B691E2F66E1F94F57D6562038DCAA3DDA`。一次先前从项目根目录运行烟测令其改变；随后从 `Docs/ui-phase0` 隔离运行目录中的同哈希基线恢复，当前哈希核对一致。
- 本轮正式运行环境为 Windows PowerShell 5.1。PowerShell 7 的 `System.Drawing.Common` 编译器程序集解析与现有 UI Automation 截图脚本不兼容。
- 未修改 `src/app/main.cpp`、`src/core/**`、`src/qt/KernelBridge.*` 的业务逻辑；仅为目录整理调整入口 include；未 commit / push。

### 已确认边界与后续验收

1. 玻璃按 backlog 定义为每个窗口的 QML `WindowBackdrop` 静态采样模糊，不捕获实际内容、其他窗口或 Windows 桌面；如需 DWM/Mica，须另立技术方案。
2. 剩余验收集中在 U2.5、U3.1–U3.4/U3.6、U4 新增动效的解锁后实测、U5.2/U5.3 分状态性能测量、U6.2 的 DPI/最小尺寸/Tab 顺序。
3. 完整 `Docs/TEST_OPERATIONS.md` 操作集、全部四种磁盘算法与 CPU 压力测试、100%/125%/zoom 和最小尺寸矩阵、Tab 顺序审查、固定场景 3×5s Qt Profiler 尚未完成。
4. 最终截图/日志目前留在上述临时目录；若需作为长期交付物，应在后续验收轮归档到 `Docs/ui-preview/formal/`。
