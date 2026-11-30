#include "CalculatorEngine.h"

// 递归下降解析器按运算符优先级分层，并在每一步检测 qint64 溢出。

#include <QChar>

#include <algorithm>
#include <limits>

class CalculatorEngine::Parser
{
public:
    explicit Parser(const QString &source)
        : text(source)
    {
    }

    CalculatorEngine::Result parse()
    {
        CalculatorEngine::Result result;
        skipSpaces();
        if (text.isEmpty()) {
            result.error = QStringLiteral("Expression is empty.");
            return result;
        }

        qint64 value = 0;
        if (!parseExpression(value))
            return failure;
        skipSpaces();
        if (position != text.size()) {
            failure.error = QStringLiteral("Unexpected token at position %1.").arg(position + 1);
            return failure;
        }

        result.success = true;
        result.value = value;
        const int expressionLength = static_cast<int>(text.size());
        result.workload = std::max(4, std::min(96, expressionLength / 2 + 4));
        return result;
    }

private:
    void skipSpaces()
    {
        while (position < text.size() && text.at(position).isSpace())
            ++position;
    }

    bool parseExpression(qint64 &value)
    {
        if (!parseTerm(value))
            return false;
        while (true) {
            skipSpaces();
            if (position >= text.size() || (text.at(position) != '+' && text.at(position) != '-'))
                return true;
            const QChar operation = text.at(position++);
            qint64 rhs = 0;
            if (!parseTerm(rhs))
                return false;
            qint64 combined = 0;
            if (operation == '+' ? !add(value, rhs, combined) : !subtract(value, rhs, combined)) {
                failure.error = QStringLiteral("Signed 64-bit integer overflow.");
                return false;
            }
            value = combined;
        }
    }

    bool parseTerm(qint64 &value)
    {
        if (!parsePower(value))
            return false;
        while (true) {
            skipSpaces();
            if (position >= text.size() || (text.at(position) != '*' && text.at(position) != '/' && text.at(position) != '%'))
                return true;
            const QChar operation = text.at(position++);
            qint64 rhs = 0;
            if (!parsePower(rhs))
                return false;
            qint64 combined = 0;
            if (operation == '*') {
                if (!multiply(value, rhs, combined)) {
                    failure.error = QStringLiteral("Signed 64-bit integer overflow.");
                    return false;
                }
            } else if (operation == '/') {
                if (rhs == 0) {
                    failure.error = QStringLiteral("Division by zero.");
                    return false;
                }
                if (value == std::numeric_limits<qint64>::min() && rhs == -1) {
                    failure.error = QStringLiteral("Signed 64-bit integer overflow.");
                    return false;
                }
                combined = value / rhs;
            } else {
                if (rhs == 0) {
                    failure.error = QStringLiteral("Modulo by zero.");
                    return false;
                }
                combined = value % rhs;
            }
            value = combined;
        }
    }

    bool parsePower(qint64 &value)
    {
        if (!parseUnary(value))
            return false;
        skipSpaces();
        if (position >= text.size() || text.at(position) != '^')
            return true;

        ++position;
        qint64 exponent = 0;
        // 递归调用使 ^ 右结合：2 ^ 3 ^ 2 被解析为 2 ^ (3 ^ 2)。
        if (!parsePower(exponent))
            return false;
        if (exponent < 0) {
            failure.error = QStringLiteral("Exponent must be a non-negative integer.");
            return false;
        }

        qint64 powered = 0;
        if (!power(value, exponent, powered)) {
            failure.error = QStringLiteral("Signed 64-bit integer overflow.");
            return false;
        }
        value = powered;
        return true;
    }

    bool parseUnary(qint64 &value)
    {
        skipSpaces();
        if (position < text.size() && (text.at(position) == '+' || text.at(position) == '-')) {
            const bool negative = text.at(position++) == '-';

            if (negative) {
                skipSpaces();
                if (position < text.size() && text.at(position).isDigit()) {
                    quint64 magnitude = 0;
                    if (!parseUnsignedInteger(magnitude))
                        return false;

                    const quint64 minimumMagnitude = static_cast<quint64>(std::numeric_limits<qint64>::max()) + 1;
                    if (magnitude > minimumMagnitude) {
                        failure.error = QStringLiteral("Integer is outside the signed 64-bit range.");
                        return false;
                    }
                    if (magnitude == minimumMagnitude)
                        value = std::numeric_limits<qint64>::min();
                    else
                        value = -static_cast<qint64>(magnitude);
                    return true;
                }
            }

            if (!parseUnary(value))
                return false;
            if (negative) {
                if (value == std::numeric_limits<qint64>::min()) {
                    failure.error = QStringLiteral("Signed 64-bit integer overflow.");
                    return false;
                }
                value = -value;
            }
            return true;
        }
        return parsePrimary(value);
    }

    bool parseUnsignedInteger(quint64 &value)
    {
        skipSpaces();
        const int start = position;
        while (position < text.size() && text.at(position).isDigit())
            ++position;
        if (start == position) {
            failure.error = QStringLiteral("Expected an integer at position %1.").arg(position + 1);
            return false;
        }

        bool ok = false;
        value = text.mid(start, position - start).toULongLong(&ok);
        if (!ok)
            failure.error = QStringLiteral("Integer is outside the signed 64-bit range.");
        return ok;
    }

    bool parsePrimary(qint64 &value)
    {
        skipSpaces();
        if (position < text.size() && text.at(position) == '(') {
            ++position;
            if (!parseExpression(value))
                return false;
            skipSpaces();
            if (position >= text.size() || text.at(position) != ')') {
                failure.error = QStringLiteral("Missing closing parenthesis.");
                return false;
            }
            ++position;
            return true;
        }

        quint64 unsignedValue = 0;
        if (!parseUnsignedInteger(unsignedValue))
            return false;
        if (unsignedValue > static_cast<quint64>(std::numeric_limits<qint64>::max())) {
            failure.error = QStringLiteral("Integer is outside the signed 64-bit range.");
            return false;
        }
        value = static_cast<qint64>(unsignedValue);
        return true;
    }

    static bool add(qint64 lhs, qint64 rhs, qint64 &result)
    {
        if ((rhs > 0 && lhs > std::numeric_limits<qint64>::max() - rhs)
            || (rhs < 0 && lhs < std::numeric_limits<qint64>::min() - rhs))
            return false;
        result = lhs + rhs;
        return true;
    }

    static bool subtract(qint64 lhs, qint64 rhs, qint64 &result)
    {
        if ((rhs < 0 && lhs > std::numeric_limits<qint64>::max() + rhs)
            || (rhs > 0 && lhs < std::numeric_limits<qint64>::min() + rhs))
            return false;
        result = lhs - rhs;
        return true;
    }

    static bool multiply(qint64 lhs, qint64 rhs, qint64 &result)
    {
        if (lhs == 0 || rhs == 0) {
            result = 0;
            return true;
        }
        if (lhs == -1 && rhs == std::numeric_limits<qint64>::min())
            return false;
        if (rhs == -1 && lhs == std::numeric_limits<qint64>::min())
            return false;
        if (lhs > 0) {
            if (rhs > 0 && lhs > std::numeric_limits<qint64>::max() / rhs)
                return false;
            if (rhs < 0 && rhs < std::numeric_limits<qint64>::min() / lhs)
                return false;
        } else {
            if (rhs > 0 && lhs < std::numeric_limits<qint64>::min() / rhs)
                return false;
            if (rhs < 0 && lhs < std::numeric_limits<qint64>::max() / rhs)
                return false;
        }
        result = lhs * rhs;
        return true;
    }

    static bool power(qint64 base, qint64 exponent, qint64 &result)
    {
        // 平方求幂将乘法次数从指数级压缩为对数级，同时复用安全乘法检查。
        result = 1;
        while (exponent > 0) {
            if ((exponent & 1) != 0 && !multiply(result, base, result))
                return false;
            exponent >>= 1;
            if (exponent > 0 && !multiply(base, base, base))
                return false;
        }
        return true;
    }

    QString text;
    int position = 0;
    CalculatorEngine::Result failure;
};

CalculatorEngine::Result CalculatorEngine::evaluate(const QString &expression) const
{
    return Parser(expression).parse();
}
