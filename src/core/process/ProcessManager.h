#pragma once

#include "../SystemTypes.h"
#include "../memory/MemoryManager.h"

#include <QVector>

#include <deque>
#include <vector>

// PCB 生命周期和 FIFO 就绪队列的基础管理器，不负责时间片策略。
class ProcessManager final
{
public:
    ProcessManager();

    void reset();
    int create(const os::Program &program, MemoryManager &memory, QString &error);
    void destroy(int pid, MemoryManager &memory);

    os::ProcessControlBlock *find(int pid);
    const os::ProcessControlBlock *find(int pid) const;
    int activeCount() const;
    int peekReady() const;
    int swapCandidate(int excludedPid = -1) const; // 只选择驻留、就绪且未进行 I/O 的进程。
    void markSwappedOut(int pid, int slot);
    void markSwappedIn(int pid, int start);
    QVector<int> tickSleepers(); // 返回本 tick 中睡眠结束并重新就绪的进程。

    void enqueueReady(int pid);
    int dequeueReady();
    QVariantList rows() const;

private:
    std::vector<os::ProcessControlBlock> processes;
    std::deque<int> readyQueue;
    int nextPid = 1;
};
