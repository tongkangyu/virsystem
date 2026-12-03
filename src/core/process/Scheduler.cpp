#include "Scheduler.h"

#include <algorithm>

// RR 调度器只改变进程状态和队列顺序，不执行 CPU 指令。

Scheduler::Scheduler()
{
    reset();
}

void Scheduler::reset()
{
    timeQuantum = os::DefaultQuantum;
    idle = {};
    idle.pid = IdlePid;
    idle.state = os::ProcessState::Running;
    idle.registers.instruction = QStringLiteral("idle");
    runningPid = IdlePid;
}

int Scheduler::quantum() const
{
    return timeQuantum;
}

void Scheduler::setQuantum(int value)
{
    timeQuantum = std::clamp(value, 1, 32);
}

int Scheduler::currentPid() const
{
    return runningPid;
}

const os::ProcessControlBlock &Scheduler::idleProcess() const
{
    return idle;
}

void Scheduler::clearCurrent()
{
    runningPid = NoPid;
}

int Scheduler::dispatch(ProcessManager &processes)
{
    const int pid = processes.dequeueReady();
    if (pid == NoPid) {
        idle.state = os::ProcessState::Running;
        runningPid = IdlePid;
        return runningPid;
    }

    os::ProcessControlBlock *process = processes.find(pid);
    if (!process)
        return dispatch(processes);
    idle.state = os::ProcessState::Ready;
    process->state = os::ProcessState::Running;
    process->quantum = quantum();
    runningPid = pid;
    return pid;
}

bool Scheduler::preempt(ProcessManager &processes)
{
    if (runningPid <= IdlePid)
        return false;
    os::ProcessControlBlock *process = processes.find(runningPid);
    if (!process || process->state != os::ProcessState::Running) {
        runningPid = NoPid;
        return false;
    }
    processes.enqueueReady(runningPid);
    runningPid = NoPid;
    return true;
}
