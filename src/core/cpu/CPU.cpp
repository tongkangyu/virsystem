#include "CPU.h"
#include "InstructionCodec.h"

#include <algorithm>

void CPU::reset()
{
    psw = 0;
    live = {};
}

void CPU::restore(const os::CpuRegisters &saved)
{
    live = saved;
}

void CPU::executeIdle()
{
    Q_ASSERT(psw == 0);
    live.instruction = QStringLiteral("idle");
}

os::CpuInstructionResult CPU::executeOne(int pid, std::optional<quint8> fetched)
{
    Q_ASSERT(psw == 0);
    os::CpuInstructionResult result;
    if (!fetched) {
        live.instruction = QStringLiteral("<memory fault>");
        result.message = QStringLiteral("P%1 invalid instruction fetch; memory access denied").arg(pid);
        result.kind = os::CpuInstructionResult::Kind::Exited;
        raise(ProgramEnd);
        return result;
    }

    const quint8 opcode = *fetched;
    live.instruction = isa::mnemonic(opcode);
    ++live.pc;
    if (opcode == isa::End) {
        result.kind = os::CpuInstructionResult::Kind::Exited;
        raise(ProgramEnd);
    } else if (opcode == isa::Increment) {
        live.x = std::min(255, live.x + 1);
    } else if (opcode == isa::Decrement) {
        live.x = std::max(0, live.x - 1);
    } else if (opcode >= isa::FirstAssignment && opcode <= isa::LastAssignment) {
        live.x = opcode - isa::FirstAssignment;
    } else if (opcode >= isa::FirstIo && opcode <= isa::LastIo) {
        result.kind = os::CpuInstructionResult::Kind::DeviceRequest;
        result.device = isa::ioDevice(opcode);
        result.duration = isa::ioDuration(opcode);
    } else if (opcode != isa::Calculate) {
        result.kind = os::CpuInstructionResult::Kind::Exited;
        result.message = QStringLiteral("P%1 invalid opcode; terminated").arg(pid);
        raise(ProgramEnd);
    }
    if (result.kind == os::CpuInstructionResult::Kind::Executed && opcode != isa::Calculate) {
        result.message = QStringLiteral("P%1 executed %2; x=%3").arg(pid).arg(live.instruction).arg(live.x);
    }
    return result;
}
