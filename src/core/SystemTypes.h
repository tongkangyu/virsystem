#pragma once

#include <QByteArray>
#include <QChar>
#include <QString>
#include <QStringList>
#include <QVariantList>
#include <QtGlobal>

#include <array>
#include <memory>
#include <vector>

namespace os {

// 指导书要求根目录在块 2；256 字节 FAT 实际需要四块，故在块 3、4 存续表。
constexpr int BlockCount = 256;
constexpr int BlockSize = 64;
constexpr std::array<int, 4> FatBlocks{0, 1, 3, 4};
constexpr int RootBlock = 2;
constexpr int DataStartBlock = 5;
constexpr int DataEndBlock = BlockCount - 1;
// 保留标记和链尾标记使用不可分配的块号，254/255 仍可作为正常块号。
constexpr int ReservedValue = 1;
constexpr int EndOfChain = 2;
constexpr int UserMemorySize = 512;
constexpr int MaxProcesses = 10;
constexpr int DefaultQuantum = 6;

struct CpuRegisters
{
    int pc = 0;
    int x = 0;
    QString instruction;
};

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
    QByteArray code;
    ApplicationKind application = ApplicationKind::Generic;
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

// 系统区 PCB 只保存进程数据与现场，指令字节由用户区内存持有。
struct ProcessControlBlock
{
    int pid = -1;
    QString programPath;
    CpuRegisters registers;
    int quantum = 0;
    ProcessState state = ProcessState::New;
    int memoryStart = -1;
    int memorySize = 0;
    int programSize = 0;
    QString blockReason;
    int blockedAt = 0;
    ApplicationKind application = ApplicationKind::Generic;
    QString applicationOutput;
    int workRemaining = 0;
    int workTotal = 0;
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
        Exited
    };

    Kind kind = Kind::Executed;
    QString message;
    QChar device;
    int duration = 0;
};

} // namespace os
