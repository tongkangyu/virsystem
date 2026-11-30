#include "InstructionCodec.h"

#include <QRegularExpression>
#include <QStringList>
#include <utility>

bool isa::compile(const QString &source, QByteArray &code, QString &error)
{
    static const QRegularExpression tokenSeparator(QStringLiteral(R"([\s;]+)"));
    static const QRegularExpression assignment(QStringLiteral(R"(^x=([0-9]{1,2})$)"));
    static const QRegularExpression io(QStringLiteral(R"(^!([ABC])([1-9])$)"));
    QByteArray compiled;
    const auto tokens = source.split(tokenSeparator, Qt::SkipEmptyParts);
    for (const QString &token : tokens) {
        if (!compiled.isEmpty() && compiled.back() == End) {
            error = QStringLiteral("No instruction is allowed after end.");
            return false;
        }
        const QString instruction = token.toLower();
        const auto matchAssignment = assignment.match(instruction);
        const auto matchIo = io.match(token.toUpper());
        int opcode;
        if (instruction == QStringLiteral("end"))
            opcode = End;
        else if (instruction == QStringLiteral("x++"))
            opcode = Increment;
        else if (instruction == QStringLiteral("x--"))
            opcode = Decrement;
        else if (matchAssignment.hasMatch())
            opcode = FirstAssignment + matchAssignment.captured(1).toInt();
        else if (matchIo.hasMatch())
            opcode = FirstIo + (matchIo.captured(1).at(0).unicode() - 'A') * 9
                + matchIo.captured(2).toInt() - 1;
        else {
            error = QStringLiteral("Invalid instruction '%1': use x=0..99, x++, x--, !A1..C9, or end.").arg(token);
            return false;
        }
        compiled.append(static_cast<char>(opcode));
    }
    if (compiled.isEmpty() || compiled.back() != End) {
        error = QStringLiteral("Executable must finish with end.");
        return false;
    }
    code = std::move(compiled);
    return true;
}

QString isa::disassemble(const QByteArray &code)
{
    QStringList lines;
    for (const char opcode : code)
        lines << mnemonic(static_cast<quint8>(opcode));
    return lines.join('\n');
}

QString isa::mnemonic(quint8 opcode)
{
    if (opcode == End) return QStringLiteral("end");
    if (opcode == Increment) return QStringLiteral("x++");
    if (opcode == Decrement) return QStringLiteral("x--");
    if (opcode >= FirstAssignment && opcode <= LastAssignment)
        return QStringLiteral("x=%1").arg(opcode - FirstAssignment);
    if (opcode >= FirstIo && opcode <= LastIo)
        return QStringLiteral("!%1%2").arg(ioDevice(opcode)).arg(ioDuration(opcode));
    if (opcode == Calculate) return QStringLiteral("calculate");
    return QStringLiteral("<invalid opcode>");
}

QChar isa::ioDevice(quint8 opcode)
{
    return QChar(static_cast<char16_t>(u'A' + (opcode - FirstIo) / 9));
}

int isa::ioDuration(quint8 opcode)
{
    return (opcode - FirstIo) % 9 + 1;
}
