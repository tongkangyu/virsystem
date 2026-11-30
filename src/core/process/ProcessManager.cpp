#include "ProcessManager.h"

// ProcessManager 维护 PCB 与就绪队列，具体派发和抢占由 Scheduler 完成。

#include <algorithm>

ProcessManager::ProcessManager()
{
    reset();
}

void ProcessManager::reset()
{
    processes.clear();
    readyQueue.clear();
    nextPid = 1;
}

int ProcessManager::create(const os::Program &program, MemoryManager &memory, QString &error)
{
    if (activeCount() >= os::MaxProcesses) {
        error = QStringLiteral("PCB area is full.");
        return -1;
    }

    const int pid = nextPid++;
    const int requestedMemory = std::max(1, static_cast<int>(program.instructions.size()));
    int memoryStart = -1;
    if (!memory.allocate(requestedMemory, pid, memoryStart)) {
        error = QStringLiteral("User memory cannot satisfy this process.");
        return -1;
    }

    os::ProcessControlBlock process;
    process.pid = pid;
    process.programPath = program.path;
    process.instructions = program.instructions;
    process.state = os::ProcessState::New;
    process.memoryStart = memoryStart;
    process.memorySize = requestedMemory;
    process.application = program.application;
    process.applicationId = program.applicationId;
    process.applicationInput = program.applicationInput;
    process.applicationOutput = program.applicationOutput;
    process.workRemaining = program.workload;
    process.workTotal = program.workload;
    process.currentInstruction = process.instructions.isEmpty() ? QStringLiteral("end") : process.instructions.first();
    processes.push_back(std::move(process));
    enqueueReady(pid);
    find(pid)->state = os::ProcessState::Ready;
    return pid;
}

void ProcessManager::destroy(int pid, MemoryManager &memory)
{
    os::ProcessControlBlock *target = find(pid);
    if (!target)
        return;
    memory.release(pid);
    target->state = os::ProcessState::Exited;
    target->memoryStart = -1;
    target->memorySize = 0;
    target->blockReason.clear();
    target->ioActive = false;
    target->ioWaiting = false;
    target->sleepRemaining = 0;
    target->currentInstruction = QStringLiteral("end");
    target->resident = true;
    target->swapSlot = -1;
}

os::ProcessControlBlock *ProcessManager::find(int pid)
{
    for (auto &process : processes) {
        if (process.pid == pid)
            return &process;
    }
    return nullptr;
}

const os::ProcessControlBlock *ProcessManager::find(int pid) const
{
    for (const auto &process : processes) {
        if (process.pid == pid)
            return &process;
    }
    return nullptr;
}

int ProcessManager::activeCount() const
{
    int count = 0;
    for (const auto &process : processes) {
        if (process.state != os::ProcessState::Exited)
            ++count;
    }
    return count;
}

int ProcessManager::peekReady() const
{
    for (const int pid : readyQueue) {
        const os::ProcessControlBlock *process = find(pid);
        if (process && process->state == os::ProcessState::Ready)
            return pid;
    }
    return -1;
}

int ProcessManager::swapCandidate(int excludedPid) const
{
    // 只换出可安全停止的就绪进程，避免打断正在运行或进行 I/O 的进程。
    for (const auto &process : processes) {
        if (process.pid == excludedPid || process.state != os::ProcessState::Ready || !process.resident)
            continue;
        if (!process.ioActive && !process.ioWaiting)
            return process.pid;
    }
    return -1;
}

void ProcessManager::markSwappedOut(int pid, int slot)
{
    os::ProcessControlBlock *process = find(pid);
    if (!process)
        return;
    process->resident = false;
    process->memoryStart = -1;
    process->swapSlot = slot;
    process->blockReason = QStringLiteral("Swapped out");
    ++process->swapOutCount;
}

void ProcessManager::markSwappedIn(int pid, int start)
{
    os::ProcessControlBlock *process = find(pid);
    if (!process)
        return;
    process->resident = true;
    process->memoryStart = start;
    process->swapSlot = -1;
    process->blockReason.clear();
    ++process->swapInCount;
}

QVector<int> ProcessManager::tickSleepers()
{
    QVector<int> awakened;
    for (auto &process : processes) {
        if (process.state != os::ProcessState::Blocked || process.sleepRemaining <= 0)
            continue;
        --process.sleepRemaining;
        if (process.sleepRemaining > 0)
            continue;
        process.blockReason.clear();
        process.state = os::ProcessState::Ready;
        enqueueReady(process.pid);
        awakened.append(process.pid);
    }
    return awakened;
}

void ProcessManager::enqueueReady(int pid)
{
    if (std::find(readyQueue.cbegin(), readyQueue.cend(), pid) != readyQueue.cend())
        return;
    readyQueue.push_back(pid);
}

int ProcessManager::dequeueReady()
{
    while (!readyQueue.empty()) {
        const int pid = readyQueue.front();
        readyQueue.pop_front();
        const os::ProcessControlBlock *process = find(pid);
        if (process && process->state == os::ProcessState::Ready)
            return pid;
    }
    return -1;
}

QVariantList ProcessManager::rows() const
{
    QVariantList result;
    for (const auto &process : processes) {
        QVariantMap row;
        row[QStringLiteral("pid")] = process.pid;
        row[QStringLiteral("program")] = process.programPath;
        row[QStringLiteral("state")] = os::processStateName(process.state);
        row[QStringLiteral("pc")] = process.pc;
        row[QStringLiteral("total")] = process.instructions.size();
        row[QStringLiteral("x")] = process.x;
        row[QStringLiteral("quantum")] = process.quantum;
        row[QStringLiteral("memory")] = process.memorySize;
        row[QStringLiteral("reason")] = process.blockReason;
        row[QStringLiteral("instruction")] = process.currentInstruction;
        row[QStringLiteral("memoryStart")] = process.memoryStart;
        row[QStringLiteral("resident")] = process.resident;
        row[QStringLiteral("swapSlot")] = process.swapSlot;
        row[QStringLiteral("swapInCount")] = process.swapInCount;
        row[QStringLiteral("swapOutCount")] = process.swapOutCount;
        row[QStringLiteral("sleepRemaining")] = process.sleepRemaining;
        row[QStringLiteral("application")] = process.applicationId;
        row[QStringLiteral("output")] = process.applicationOutput;
        row[QStringLiteral("workRemaining")] = process.workRemaining;
        row[QStringLiteral("workTotal")] = process.workTotal;
        result.append(row);
    }
    return result;
}
