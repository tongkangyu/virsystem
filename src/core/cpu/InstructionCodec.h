#pragma once

#include <QByteArray>
#include <QChar>
#include <QString>

namespace isa {
constexpr quint8 End = 0;
constexpr quint8 Increment = 1;
constexpr quint8 Decrement = 2;
constexpr quint8 FirstAssignment = 3; // x=0..99
constexpr quint8 LastAssignment = 102;
constexpr quint8 FirstIo = 103; // !A1.. !C9
constexpr quint8 LastIo = 129;
constexpr quint8 Calculate = 130; // 内建计算器专用，不可通过 .e 源码输入。

bool compile(const QString &source, QByteArray &code, QString &error);
QString disassemble(const QByteArray &code);
QString mnemonic(quint8 opcode);
QChar ioDevice(quint8 opcode);
int ioDuration(quint8 opcode);
}
