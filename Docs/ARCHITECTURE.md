# 模拟操作系统模块结构

## 分层关系

```text
KernelSimulator
  -> DiskImage -> FileSystem + SwapManager
  -> ProcessManager -> MemoryManager
  -> Scheduler -> ProcessManager
  -> CPU -> ProcessControlBlock
  -> DeviceManager -> ProcessControlBlock events
  -> ApplicationManager + CalculatorEngine
  -> DiskScheduler -> independent 1500-track model
  -> KernelBridge -> QML
```

`KernelSimulator` 是系统时钟和事件协调层。它按每个 tick 的固定顺序推进设备、自动到达、调度和 CPU 执行，并负责生成日志和通知 QML 刷新。它不直接修改目录节点、FAT 表、内存分区、PCB 或设备槽位。

## 模块职责

- `SystemTypes.h`：保存系统常量、PCB、目录节点、内存分区、设备事件和 CPU 结果等共享数据结构。
- `storage/DiskImage`：负责 256 个磁盘块的原始读写和 `disk.img` 同步；文件系统与交换管理器共享该对象。
- `storage/FAT`：负责 FAT 表、链表遍历、数据块分配/回收和 FAT 快照。
- `filesystem/FileSystem`：负责路径解析、目录树、文件内容、目录表持久化、文件命令和文件系统快照。
- `memory/MemoryManager`：负责 512 B 动态分区、首次适配、分割、释放和相邻空闲区合并。
- `memory/SwapManager`：负责 8 个固定交换槽和 PCB 快照；槽位映射到 `disk.img` 的独立 `126-253` 块 Swap 分区。
- `process/ProcessManager`：负责 PCB 生命周期、PID、内存申请/释放和就绪队列的基础操作。
- `process/Scheduler`：负责时间片轮转、派发、抢占和当前运行进程。
- `cpu/CPU`：解释 `x=数字`、`x++`、`x--`、`!A/B/C时间` 和 `end`，返回 CPU 事件，不负责调度或日志。
- `device/DeviceManager`：负责 A/B/C 设备槽位、等待队列、倒计时和完成/授予事件。
- `apps/ApplicationManager`：负责应用注册、打开状态和应用区列表。
- `apps/CalculatorEngine`：解析带括号、四则运算和取模的有符号 `qint64` 表达式，并拒绝除零和溢出。
- `disk/DiskScheduler`：在独立的 1500 道模型上生成固定种子的 400 个请求，执行 FCFS、SSTF、SCAN 和 C-SCAN。
- `qt/KernelBridge`：只负责把 `KernelSimulator` 状态暴露给 QML。

## Tick 顺序

1. 系统时钟增加 1。
2. 设备倒计时，处理完成事件和等待队列授予事件。
3. 根据自动到达开关创建新进程。
4. 当前进程无效时从就绪队列派发进程；非驻留进程先从交换槽换入，必要时换出一个就绪进程。
5. CPU 执行一条指令。
6. 根据 CPU 结果执行设备阻塞、进程退出或时间片抢占。
7. 没有当前进程时再次派发，并通知界面刷新。

## 数据边界

- 文件系统只通过 `Program` 向进程管理器提供可执行程序路径和指令列表。
- CPU 只改变传入 PCB 的指令位置和寄存器值，并通过 `CpuInstructionResult` 请求设备或报告退出。
- 设备管理器只产生 `DeviceEvent`，进程状态、PC 和就绪队列由协调层更新。
- 交换管理器只保存非驻留 PCB 快照；Swap 分区不由 FAT 分配，交换槽在进程退出或换入后释放。
- 磁盘调度实验不读取 FAT 磁盘，避免把实验轨迹和文件系统块布局混在一起。
- QML 只读取 `QVariantList` 快照和调用 `KernelSimulator` 命令，不持有核心对象指针。

## 当前验证

- Debug 构建：通过。
- `appvirsystem.exe --smoke-test`：`SMOKE TEST PASS`。
- `all_qmllint`：通过；QML 仍有未限定访问风格警告，但没有语法或类型错误。
