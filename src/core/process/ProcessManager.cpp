#include "ProcessManager.h"
#include "../cpu/InstructionCodec.h"

#include <algorithm>

namespace {
QVariantMap snapshot(const os::ProcessControlBlock &process)
{
    return {{QStringLiteral("pid"), process.pid},
            {QStringLiteral("program"), process.programPath},
            {QStringLiteral("state"), os::processStateName(process.state)},
            {QStringLiteral("pc"), process.registers.pc},
            {QStringLiteral("total"), process.programSize},
            {QStringLiteral("x"), process.registers.x},
            {QStringLiteral("quantum"), process.quantum},
            {QStringLiteral("memory"), process.memorySize},
            {QStringLiteral("reason"), process.blockReason},
            {QStringLiteral("instruction"), process.registers.instruction},
            {QStringLiteral("memoryStart"), process.memoryStart},
            {QStringLiteral("output"), process.applicationOutput},
            {QStringLiteral("workRemaining"), process.workRemaining},
            {QStringLiteral("workTotal"), process.workTotal}};
}

void removePid(std::deque<int> &queue, int pid)
{
    queue.erase(std::remove(queue.begin(), queue.end(), pid), queue.end());
}
}

ProcessManager::ProcessManager()
{
    reset();
}

void ProcessManager::reset()
{
    processes = {};
    blankQueue.clear();
    for (int slot = 0; slot < os::MaxProcesses; ++slot)
        blankQueue.push_back(slot);
    readyQueue.clear();
    blockedQueue.clear();
    history.clear();
    nextPid = 1;
}

int ProcessManager::create(const os::Program &program, MemoryManager &memory, QString &error)
{
    if (blankQueue.empty()) {
        error = QStringLiteral("PCB area is full.");
        return -1;
    }
    int start = -1;
    if (!memory.load(program.code, nextPid, start)) {
        error = QStringLiteral("User memory cannot satisfy this process.");
        return -1;
    }

    auto &process = processes[blankQueue.front()];
    blankQueue.pop_front();
    process.pid = nextPid++;
    process.programPath = program.path;
    process.memoryStart = start;
    process.memorySize = process.programSize = static_cast<int>(program.code.size());
    process.application = program.application;
    process.applicationOutput = program.applicationOutput;
    process.workRemaining = process.workTotal = program.workload;
    process.registers.instruction = isa::mnemonic(static_cast<quint8>(program.code.front()));
    enqueueReady(process.pid);
    return process.pid;
}

void ProcessManager::destroy(int pid, MemoryManager &memory)
{
    auto *process = find(pid);
    if (!process)
        return;
    memory.release(pid);
    removePid(readyQueue, pid);
    removePid(blockedQueue, pid);
    process->state = os::ProcessState::Exited;
    process->memoryStart = -1;
    process->memorySize = 0;
    process->blockReason.clear();
    process->quantum = 0;
    history.append(snapshot(*process));
    if (history.size() > 32)
        history.removeFirst();
    const int slot = static_cast<int>(process - processes.data());
    *process = {};
    blankQueue.push_back(slot);
}

bool ProcessManager::block(int pid, int tick, const QString &reason)
{
    auto *process = find(pid);
    if (!process || process->state != os::ProcessState::Running)
        return false;
    process->state = os::ProcessState::Blocked;
    process->blockReason = reason;
    process->blockedAt = tick;
    blockedQueue.push_back(pid);
    return true;
}

bool ProcessManager::awake(int pid)
{
    auto *process = find(pid);
    if (!process || process->state != os::ProcessState::Blocked)
        return false;
    removePid(blockedQueue, pid);
    process->blockReason.clear();
    enqueueReady(pid);
    return true;
}

os::ProcessControlBlock *ProcessManager::find(int pid)
{
    if (pid > 0) {
        for (auto &process : processes)
            if (process.pid == pid)
                return &process;
    }
    return nullptr;
}

const os::ProcessControlBlock *ProcessManager::find(int pid) const
{
    if (pid > 0) {
        for (const auto &process : processes)
            if (process.pid == pid)
                return &process;
    }
    return nullptr;
}

int ProcessManager::activeCount() const
{
    return os::MaxProcesses - static_cast<int>(blankQueue.size());
}

void ProcessManager::enqueueReady(int pid)
{
    if (auto *process = find(pid)) {
        process->state = os::ProcessState::Ready;
        if (std::find(readyQueue.begin(), readyQueue.end(), pid) == readyQueue.end())
            readyQueue.push_back(pid);
    }
}

int ProcessManager::dequeueReady()
{
    if (readyQueue.empty())
        return -1;
    const int pid = readyQueue.front();
    readyQueue.pop_front();
    return pid;
}

QStringList ProcessManager::readyPids() const
{
    QStringList result;
    for (const int pid : readyQueue)
        result << QStringLiteral("P%1").arg(pid);
    return result;
}

QStringList ProcessManager::blockedPids(int time) const
{
    QStringList result;
    for (const int pid : blockedQueue) {
        const auto *process = find(pid);
        if (process)
            result << QStringLiteral("P%1 (%2 tick)").arg(pid).arg(time - process->blockedAt);
    }
    return result;
}

QVariantList ProcessManager::rows() const
{
    QVariantList result;
    for (const auto &process : processes)
        if (process.pid > 0)
            result.append(snapshot(process));
    for (auto it = history.crbegin(); it != history.crend(); ++it)
        result.append(*it);
    return result;
}
