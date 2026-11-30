#pragma once

#include <QString>

#include <limits>

// 有符号 64 位整数表达式解析器，支持括号、四则运算、取模和整数幂。
class CalculatorEngine final
{
public:
    struct Result
    {
        bool success = false;
        qint64 value = 0;
        QString error;
        int workload = 0; // 映射为模拟计算进程需要消耗的 CPU tick 数。
    };

    Result evaluate(const QString &expression) const;

private:
    class Parser;
};
