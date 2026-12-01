#pragma once

#include "../SystemTypes.h"

// 单核 CPU 指令解释器；返回事件，由 KernelSimulator 决定阻塞、调度和日志。
class CPU final
{
public:
    os::CpuInstructionResult executeOne(os::ProcessControlBlock &process) const;
};
