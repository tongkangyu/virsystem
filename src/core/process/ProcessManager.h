#pragma once

#include "../SystemTypes.h"
#include "../memory/MemoryManager.h"

#include <QVariantMap>
#include <deque>

// 固定 10 个 PCB；退出后将结果移入历史，PCB 槽立即归还空白队列。
class ProcessManager final
{
public:
    ProcessManager();
    void reset();
    int create(const os::Program &program, MemoryManager &memory, QString &error);
    void destroy(int pid, MemoryManager &memory);
    bool block(int pid, int tick, const QString &reason);
    bool awake(int pid);

    os::ProcessControlBlock *find(int pid);
    const os::ProcessControlBlock *find(int pid) const;
    int activeCount() const;
    void enqueueReady(int pid);
    int dequeueReady();
    QStringList readyPids() const;
    QStringList blockedPids(int time) const;
    QVariantList rows() const;

private:
    std::array<os::ProcessControlBlock, os::MaxProcesses> processes;
    std::deque<int> blankQueue;
    std::deque<int> readyQueue;
    std::deque<int> blockedQueue;
    // 历史不保存 PCB；仅保留演示结果（计算器仍从结果读取）。
    QVariantList history;
    int nextPid = 1;
};
