#pragma once

#include "ProcessManager.h"

// 单核 RR 调度器，保存当前运行 PID 和可调时间片。
class Scheduler final
{
public:
    static constexpr int IdlePid = 0;
    static constexpr int NoPid = -1;
    Scheduler();

    void reset();
    int quantum() const;
    void setQuantum(int value);
    int currentPid() const;
    const os::ProcessControlBlock &idleProcess() const;
    void clearCurrent();
    int dispatch(ProcessManager &processes);
    bool preempt(ProcessManager &processes);

private:
    os::ProcessControlBlock idle; // 系统常驻 P0，独立于 10 个用户 PCB 槽。
    int timeQuantum = os::DefaultQuantum;
    int runningPid = IdlePid;
};
