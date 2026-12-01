#include "CPU.h"

// 指令解释保持无副作用边界：I/O 和退出以事件返回，由内核统一处理。

#include <algorithm>

#include <QRegularExpression>

namespace {

bool parseOperand(const QString &instruction, int prefixLength, int &value)
{
    bool ok = false;
    value = instruction.mid(prefixLength).toInt(&ok);
    return ok;
}

int clampRegister(qint64 value)
{
    return static_cast<int>(std::clamp<qint64>(value, 0, 255));
}

bool isScriptShellCommand(const QString &instruction)
{
    const QString command = instruction.section(QRegularExpression(QStringLiteral("\\s+")), 0, 0).toLower();
    static const QStringList commands = {QStringLiteral("dir"), QStringLiteral("type"), QStringLiteral("create"),
                                         QStringLiteral("delete"), QStringLiteral("mkdir"), QStringLiteral("rmdir"),
                                         QStringLiteral("copy"), QStringLiteral("move"), QStringLiteral("readonly"),
                                         QStringLiteral("run"), QStringLiteral("kill"), QStringLiteral("help"),
                                         QStringLiteral("format")};
    return commands.contains(command);
}

} // namespace

os::CpuInstructionResult CPU::executeOne(os::ProcessControlBlock &process) const
{
    os::CpuInstructionResult result;
    if (process.pc >= process.instructions.size()) {
        process.currentInstruction = QStringLiteral("end");
        result.kind = os::CpuInstructionResult::Kind::Exited;
        return result;
    }

    // 计算器结果已预先求出，workRemaining 用于把计算过程映射为可调度的 CPU 工作量。
    if (process.application == os::ApplicationKind::Calculator && process.workRemaining > 0) {
        --process.workRemaining;
        ++process.pc;
        process.currentInstruction = QStringLiteral("calculate");
        result.message = QStringLiteral("P%1 calculator work; %2 ticks remaining")
                             .arg(process.pid)
                             .arg(process.workRemaining);
        return result;
    }

    const QString instruction = process.instructions.at(process.pc).trimmed();
    process.currentInstruction = instruction;
    if (instruction.startsWith(QStringLiteral("x="))) {
        bool ok = false;
        const int value = instruction.mid(2).toInt(&ok);
        if (ok) {
            process.x = std::clamp(value, 0, 255);
            result.message = QStringLiteral("P%1 executed %2; x=%3").arg(process.pid).arg(instruction).arg(process.x);
        } else {
            result.message = QStringLiteral("P%1 ignored invalid assignment %2").arg(process.pid).arg(instruction);
        }
        ++process.pc;
    } else if (instruction.startsWith(QStringLiteral("x+=")) || instruction.startsWith(QStringLiteral("x-="))
               || instruction.startsWith(QStringLiteral("x*=")) || instruction.startsWith(QStringLiteral("x/="))) {
        int operand = 0;
        if (!parseOperand(instruction, 3, operand)) {
            result.message = QStringLiteral("P%1 ignored invalid arithmetic instruction %2").arg(process.pid).arg(instruction);
        } else if (instruction.startsWith(QStringLiteral("x/=")) && operand == 0) {
            result.message = QStringLiteral("P%1 ignored division by zero").arg(process.pid);
        } else {
            qint64 value = process.x;
            const QChar operation = instruction.at(1);
            if (operation == '+')
                value += operand;
            else if (operation == '-')
                value -= operand;
            else if (operation == '*')
                value *= operand;
            else
                value /= operand;
            process.x = clampRegister(value);
            result.message = QStringLiteral("P%1 executed %2; x=%3").arg(process.pid).arg(instruction).arg(process.x);
        }
        ++process.pc;
    } else if (instruction == QStringLiteral("x++")) {
        process.x = std::min(255, process.x + 1);
        ++process.pc;
        result.message = QStringLiteral("P%1 executed x++; x=%2").arg(process.pid).arg(process.x);
    } else if (instruction == QStringLiteral("x--")) {
        process.x = std::max(0, process.x - 1);
        ++process.pc;
        result.message = QStringLiteral("P%1 executed x--; x=%2").arg(process.pid).arg(process.x);
    } else if (instruction.startsWith('!') && instruction.size() == 3) {
        const QChar type = instruction.at(1).toUpper();
        bool ok = false;
        const int duration = instruction.mid(2, 1).toInt(&ok);
        if ((type == 'A' || type == 'B' || type == 'C') && ok && duration > 0) {
            result.kind = os::CpuInstructionResult::Kind::DeviceRequest;
            result.device = type;
            result.duration = duration;
        } else {
            ++process.pc;
            result.message = QStringLiteral("P%1 ignored invalid I/O instruction %2").arg(process.pid).arg(instruction);
        }
    } else if (instruction == QStringLiteral("print")) {
        ++process.pc;
        result.message = QStringLiteral("P%1 print: pc=%2 x=%3").arg(process.pid).arg(process.pc).arg(process.x);
    } else if (instruction == QStringLiteral("yield")) {
        ++process.pc;
        result.kind = os::CpuInstructionResult::Kind::Yield;
        result.message = QStringLiteral("P%1 yielded the CPU").arg(process.pid);
    } else if (instruction.startsWith(QStringLiteral("sleep"))) {
        int duration = 0;
        if (parseOperand(instruction, 5, duration) && duration > 0) {
            ++process.pc;
            result.kind = os::CpuInstructionResult::Kind::Sleep;
            result.duration = duration;
            result.message = QStringLiteral("P%1 sleeping for %2 ticks").arg(process.pid).arg(duration);
        } else {
            ++process.pc;
            result.message = QStringLiteral("P%1 ignored invalid sleep instruction %2").arg(process.pid).arg(instruction);
        }
    } else if (instruction.compare(QStringLiteral("end"), Qt::CaseInsensitive) == 0) {
        ++process.pc;
        result.kind = os::CpuInstructionResult::Kind::Exited;
    } else if (isScriptShellCommand(instruction)) {
        ++process.pc;
        result.kind = os::CpuInstructionResult::Kind::ShellCommand;
        result.shellCommand = instruction;
    } else {
        ++process.pc;
        result.message = QStringLiteral("P%1 ignored unknown instruction %2").arg(process.pid).arg(instruction);
    }
    return result;
}
