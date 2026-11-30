# virsystem 交接记录（旧版历史）

> 此文档记录旧实现，不是实验六现行规格。当前实现请看 `README.md`、`ARCHITECTURE.md` 和 `TEST_OPERATIONS.md`；已取消 Swap，采用固定 10 个 PCB 和 6 tick 时间片。

更新时间：2026-08-04

## 1. 项目目标

- 题目：指导书中的内容 6，模拟一个操作系统。
- 技术栈：C++17、Qt 6.9.3、QML、MSVC 2022 64-bit、CMake。
- 核心范围：FAT 文件系统、动态分区内存、进程管理、CPU 指令执行、设备 I/O、中断和 GUI 监控。
- 课程模型：进程采用五状态模型：新建、就绪、运行、阻塞、退出。

## 2. 当前工程

- 工程目录：`C:\Users\19370\Desktop\cache\virsystem`
- 当前工程包含分层 C++ 核心、`KernelBridge`、主监控界面和四个应用窗口：文件管理器、计算器、CPU 控制台、磁盘调度实验。
- C++ 核心目录：`src/core/storage`、`src/core/filesystem`、`src/core/memory`、`src/core/process`、`src/core/cpu`、`src/core/device`、`src/core/apps`、`src/core/disk`。
- 运行时生成的 `disk.img` 同时保存 FAT 文件区和独立 Swap 分区；它不是源码资源。
- 指导书副本：`Docs\《操作系统分析与设计实习》指导书（第二版）.pdf`
- Qt Creator：20.0.1
- Qt Kit：Desktop Qt 6.9.3 MSVC 2022 64-bit

## 3. 已冻结参数

- 磁盘：256 个块，每块 64 字节。
- FAT：块 0-3；根目录：块 4；FAT 数据区：块 5-125；Swap 分区：块 126-253；块 254-255 保留。
- FAT 项大小：1 字节；空闲为 0，链尾为 255，保留为 254。
- 用户内存：512 字节。
- 设备：A 设备 2 个，B 设备 3 个，C 设备 3 个。
- 时间片轮转量子：6。
- 基础命令：`create`、`delete`、`type`、`copy`、`mkdir`、`rmdir`、`dir`、`run`。
- 可执行指令示例：`x=3`、`x++`、`!A3`、`x--`、`end`。
- 不开进程线程；使用一个离散时钟驱动内核 `step()`，每次执行一条 CPU 指令。

## 4. 推荐模块

核心 C++ 模块按职责拆分：

`DiskImage`、`FAT`、`FileSystem`、`MemoryManager`、`SwapManager`、`ProcessManager`、`Scheduler`、`CPU`、`DeviceManager`、`ApplicationManager`、`CalculatorEngine`、`DiskScheduler`、`KernelSimulator`。

QML 只负责显示和交互，通过 Qt Bridge 或 `QAbstractListModel` 读取内核状态，不在 QML 中实现操作系统规则。

## 5. 当前阻塞点

- 没有已知的功能阻塞点。
- 旧的 `build\Desktop_Qt_6_9_3_MSVC2022_64bit_Debug` 缓存仍可能使用旧生成器或旧路径；不要依据它判断当前源码状态。
- 当前验证使用 `build\codex-debug`，生成器为 Visual Studio 17 2022，Qt 前缀为 `C:\Qt\6.9.3\msvc2022_64`。

## 6. 下一步

1. 使用 `Docs\TEST_OPERATIONS.md` 完成界面演示和截图。
2. 如需继续扩展，优先把 QML 的未限定访问警告改为限定访问，再增加单元测试目标。
3. 保持 Swap 分区与 FAT 数据区隔离，不让 FAT 向 `126-253` 块分配普通文件。

## 7. 后续顺序

1. 运行基线烟测和 QML 检查。
2. 按测试操作集演示文件系统、CPU、设备、应用、交换和磁盘调度。
3. 整理截图、实验报告和模块说明。

每次修改核心规则后，都应重新运行 `--smoke-test`，并确认独立交换文件没有改变 FAT 磁盘布局。
