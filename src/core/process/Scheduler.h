#pragma once

#include "ProcessManager.h"

// 单核 RR 调度器，保存当前运行 PID 和可调时间片。
class Scheduler final
{
public:
    Scheduler();

    void reset();
    int quantum() const;
    void setQuantum(int value);
    int currentPid() const;
    void clearCurrent();
    int dispatch(ProcessManager &processes);
    bool preempt(ProcessManager &processes);

private:
    int timeQuantum = os::DefaultQuantum;
    int runningPid = -1;
};
