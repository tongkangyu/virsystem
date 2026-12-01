#pragma once

#include <QByteArray>
#include <QChar>
#include <QString>
#include <QStringList>
#include <QVariantList>
#include <QtGlobal>

#include <memory>
#include <vector>

namespace os {

// 物理磁盘布局：FAT 文件区与 Swap 分区共用 disk.img，但分配边界严格隔离。
constexpr int BlockCount = 256;
constexpr int BlockSize = 64;
constexpr int FatStartBlock = 0;
constexpr int RootBlock = 4;
constexpr int DataStartBlock = 5;
constexpr int DataEndBlock = 125;
constexpr int SwapStartBlock = 126;
constexpr int SwapEndBlock = 253;
constexpr int ReservedValue = 254;
constexpr int EndOfChain = 255;
constexpr int UserMemorySize = 512;
constexpr int MaxProcesses = 16;
constexpr int DefaultQuantum = 6;

enum class ApplicationKind {
    Generic,
    Calculator
};

enum class ProcessState {
    New,
    Ready,
    Running,
    Blocked,
    Exited
};

inline QString processStateName(ProcessState state)
{
    switch (state) {
    case ProcessState::New:
        return QStringLiteral("New");
    case ProcessState::Ready:
        return QStringLiteral("Ready");
    case ProcessState::Running:
        return QStringLiteral("Running");
    case ProcessState::Blocked:
        return QStringLiteral("Blocked");
    case ProcessState::Exited:
        return QStringLiteral("Exited");
    }
    return QStringLiteral("Unknown");
}

// 文件系统向进程管理器交付的程序描述，避免进程模块直接访问目录树。
struct Program
{
    QString path;
    QStringList instructions;
    ApplicationKind application = ApplicationKind::Generic;
    QString applicationId;
    QString applicationInput;
    QString applicationOutput;
    int workload = 0;
};

// 内存中的目录树节点；持久化时转换为教学 FAT 的 8 字节目录项。
struct FileNode
{
    QString name;
    QString extension;
    bool directory = false;
    bool readOnly = false;
    int startBlock = -1;
    int length = 0;
    QByteArray content;
    FileNode *parent = nullptr;
    std::vector<std::unique_ptr<FileNode>> children;
};

// 动态分区表项，pid 为 -1 表示空闲分区。
struct MemoryPartition
{
    int start = 0;
    int size = UserMemorySize;
    int pid = -1;
};

// PCB 保存调度、CPU、I/O 与交换恢复所需的全部进程状态。
struct ProcessControlBlock
{
    int pid = -1;
    QString programPath;
    QStringList instructions;
    int pc = 0;
    int x = 0;
    int quantum = 0;
    ProcessState state = ProcessState::New;
    int memoryStart = -1;
    int memorySize = 0;
    QString currentInstruction;
    QString blockReason;
    QChar blockedDevice;
    bool ioActive = false;
    bool ioWaiting = false;
    int sleepRemaining = 0;
    ApplicationKind application = ApplicationKind::Generic;
    QString applicationId;
    QString applicationInput;
    QString applicationOutput;
    int workRemaining = 0;
    int workTotal = 0;
    bool resident = true;
    int swapSlot = -1;
    int swapInCount = 0;
    int swapOutCount = 0;
};

struct DeviceSlot
{
    QChar type;
    int number = 0;
    int pid = -1;
    int remaining = 0;
};

struct DeviceRequest
{
    int pid = -1;
    QChar type;
    int duration = 0;
};

struct DeviceEvent
{
    enum class Kind {
        Completed,
        Granted
    };

    Kind kind = Kind::Completed;
    int pid = -1;
    QChar type;
    int slotNumber = 0;
    int duration = 0;
};

struct CpuInstructionResult
{
    enum class Kind {
        Executed,
        DeviceRequest,
        ShellCommand,
        Yield,
        Sleep,
        Exited
    };

    Kind kind = Kind::Executed;
    QString message;
    QChar device;
    int duration = 0;
    QString shellCommand;
};

} // namespace os
