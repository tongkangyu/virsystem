#include "Scheduler.h"

// RR 调度器只改变进程状态和队列顺序，不执行 CPU 指令。

#include <algorithm>

Scheduler::Scheduler()
{
    reset();
}

void Scheduler::reset()
{
    timeQuantum = os::DefaultQuantum;
    runningPid = -1;
}

int Scheduler::quantum() const
{
    return timeQuantum;
}

void Scheduler::setQuantum(int value)
{
    timeQuantum = std::max(1, value);
}

int Scheduler::currentPid() const
{
    return runningPid;
}

void Scheduler::clearCurrent()
{
    runningPid = -1;
}

int Scheduler::dispatch(ProcessManager &processes)
{
    const int pid = processes.dequeueReady();
    if (pid == -1) {
        runningPid = -1;
        return -1;
    }

    os::ProcessControlBlock *process = processes.find(pid);
    if (!process)
        return dispatch(processes);
    process->state = os::ProcessState::Running;
    process->quantum = timeQuantum;
    if (process->pc < process->instructions.size())
        process->currentInstruction = process->instructions.at(process->pc);
    runningPid = pid;
    return pid;
}

bool Scheduler::preempt(ProcessManager &processes)
{
    if (runningPid == -1)
        return false;
    os::ProcessControlBlock *process = processes.find(runningPid);
    if (!process || process->state != os::ProcessState::Running) {
        runningPid = -1;
        return false;
    }
    process->state = os::ProcessState::Ready;
    processes.enqueueReady(runningPid);
    runningPid = -1;
    return true;
}
