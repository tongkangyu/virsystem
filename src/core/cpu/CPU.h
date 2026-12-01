#pragma once

#include "../SystemTypes.h"
#include <optional>

// 单核 CPU 的寄存器组和 PSW。内核在取指之前检查并处理待决中断。
class CPU final
{
public:
    enum Interrupt : quint8 { ProgramEnd = 1, TimeSlice = 2, IoComplete = 4 };

    void reset();
    void restore(const os::CpuRegisters &saved);
    const os::CpuRegisters &registers() const { return live; }
    void raise(Interrupt interrupt) { psw |= interrupt; }
    void acknowledge(Interrupt interrupt) { psw &= ~interrupt; }
    bool pending(Interrupt interrupt) const { return (psw & interrupt) != 0; }
    quint8 status() const { return psw; }
    void executeIdle(); // 执行系统进程 P0 的空操作。
    os::CpuInstructionResult executeOne(int pid, std::optional<quint8> opcode);

private:
    os::CpuRegisters live;
    quint8 psw = 0;
};
