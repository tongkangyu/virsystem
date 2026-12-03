#pragma once

#include <QObject>
#include <QStringList>
#include <QVariantMap>
#include <QVariantList>

#include <memory>

// 内核协调层：固定 tick 顺序推进各模块，并只向 QML 输出只读快照。
class KernelSimulator final : public QObject
{
    Q_OBJECT

public:
    explicit KernelSimulator(QObject *parent = nullptr);
    ~KernelSimulator() override;

    int systemTime() const;
    int currentProcessId() const;
    int currentX() const;
    int currentPc() const;
    int lastInterrupts() const;
    QVariantMap lastExecution() const;
    int activeProcessCount() const;
    QStringList readyPids() const;
    QStringList blockedPids() const;
    QStringList memoryWaiters() const;
    double cpuUtilization() const; // 最近 24 个 tick 的单核忙碌比例。
    int cpuBusyTicks() const;
    int quantumRemaining() const;
    int quantum() const;
    void setQuantum(int value);
    QString currentInstruction() const;
    QString currentProcessState() const;
    int memoryUsed() const;
    int diskUsed() const;
    int diskFree() const;
    QVariantMap memoryStats() const;
    bool autoArrival() const;
    void setAutoArrival(bool enabled);

    QVariantList processRows() const;
    QVariantList memoryRows() const;
    QVariantList deviceRows() const;
    QVariantList directoryRows() const;
    QVariantList diskRows() const;
    QVariantList fatRows() const;
    QVariantList applicationRows() const;
    QVariantList cpuTraceRows() const;
    QVariantList listDirectory(const QString &path) const;
    QString readFile(const QString &path) const;
    QStringList logs() const;

    bool openApplication(const QString &id);
    void closeApplication(const QString &id);
    QString launchCalculator(const QString &expression);
    QString calculatorStatus() const;
    QString calculatorResult() const;
    int calculatorProcessId() const;
    int calculatorWorkRemaining() const;
    int calculatorWorkTotal() const;
    QString launchStressTest();
    QString stopStressTest();
    void terminateProcess(int pid);

    QString runDiskSchedule(const QString &algorithm);
    QString writeLargeDiskTestFile();
    QString deleteLargeDiskTestFile();
    void diskScheduleStep();
    QVariantList diskScheduleRows() const;
    QVariantList diskTrajectoryRows() const;
    QVariantList diskComparisonRows() const;
    QString diskAlgorithm() const;
    int diskTotalMovement() const;
    double diskAverageMovement() const;
    double diskAverageWait() const;
    int diskScheduleStepIndex() const;

    QString executeCommand(const QString &line); // Shell 命令入口，内核命令与文件命令在此分流。
    void step();
    QString reset();
    void clearLogs();

signals:
    void stateChanged();
    void logAdded(const QString &message);

private:
    struct Impl;
    std::unique_ptr<Impl> d;

    void appendLog(const QString &message);
};
