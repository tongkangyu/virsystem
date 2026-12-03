#pragma once

#include "../core/KernelSimulator.h"

#include <QObject>
#include <QTimer>
#include <QVariantMap>
#include <QVariantList>

// Qt/QML 边界：将 KernelSimulator 的快照与操作暴露成属性和可调用方法。
class KernelBridge final : public QObject
{
    Q_OBJECT
    Q_PROPERTY(int systemTime READ systemTime NOTIFY stateChanged)
    Q_PROPERTY(int currentProcessId READ currentProcessId NOTIFY stateChanged)
    Q_PROPERTY(int currentX READ currentX NOTIFY stateChanged)
    Q_PROPERTY(int currentPc READ currentPc NOTIFY stateChanged)
    Q_PROPERTY(int lastInterrupts READ lastInterrupts NOTIFY stateChanged)
    Q_PROPERTY(QVariantMap lastExecution READ lastExecution NOTIFY stateChanged)
    Q_PROPERTY(int activeProcessCount READ activeProcessCount NOTIFY stateChanged)
    Q_PROPERTY(QStringList readyPids READ readyPids NOTIFY stateChanged)
    Q_PROPERTY(QStringList blockedPids READ blockedPids NOTIFY stateChanged)
    Q_PROPERTY(QStringList memoryWaiters READ memoryWaiters NOTIFY stateChanged)
    Q_PROPERTY(double cpuUtilization READ cpuUtilization NOTIFY stateChanged)
    Q_PROPERTY(int cpuBusyTicks READ cpuBusyTicks NOTIFY stateChanged)
    Q_PROPERTY(int quantumRemaining READ quantumRemaining NOTIFY stateChanged)
    Q_PROPERTY(int quantum READ quantum WRITE setQuantum NOTIFY stateChanged)
    Q_PROPERTY(QString currentInstruction READ currentInstruction NOTIFY stateChanged)
    Q_PROPERTY(QString currentProcessState READ currentProcessState NOTIFY stateChanged)
    Q_PROPERTY(int memoryUsed READ memoryUsed NOTIFY stateChanged)
    Q_PROPERTY(int diskUsed READ diskUsed NOTIFY stateChanged)
    Q_PROPERTY(int diskFree READ diskFree NOTIFY stateChanged)
    Q_PROPERTY(QVariantMap memoryStats READ memoryStats NOTIFY stateChanged)
    Q_PROPERTY(bool running READ running WRITE setRunning NOTIFY runningChanged)
    Q_PROPERTY(bool autoArrival READ autoArrival WRITE setAutoArrival NOTIFY stateChanged)
    Q_PROPERTY(QVariantList processRows READ processRows NOTIFY stateChanged)
    Q_PROPERTY(QVariantList memoryRows READ memoryRows NOTIFY stateChanged)
    Q_PROPERTY(QVariantList deviceRows READ deviceRows NOTIFY stateChanged)
    Q_PROPERTY(QVariantList directoryRows READ directoryRows NOTIFY stateChanged)
    Q_PROPERTY(QVariantList diskRows READ diskRows NOTIFY stateChanged)
    Q_PROPERTY(QVariantList applicationRows READ applicationRows NOTIFY stateChanged)
    Q_PROPERTY(QVariantList cpuTraceRows READ cpuTraceRows NOTIFY stateChanged)
    Q_PROPERTY(QString calculatorStatus READ calculatorStatus NOTIFY stateChanged)
    Q_PROPERTY(QString calculatorResult READ calculatorResult NOTIFY stateChanged)
    Q_PROPERTY(int calculatorProcessId READ calculatorProcessId NOTIFY stateChanged)
    Q_PROPERTY(int calculatorWorkRemaining READ calculatorWorkRemaining NOTIFY stateChanged)
    Q_PROPERTY(int calculatorWorkTotal READ calculatorWorkTotal NOTIFY stateChanged)
    Q_PROPERTY(QString diskAlgorithm READ diskAlgorithm NOTIFY stateChanged)
    Q_PROPERTY(int diskTotalMovement READ diskTotalMovement NOTIFY stateChanged)
    Q_PROPERTY(double diskAverageMovement READ diskAverageMovement NOTIFY stateChanged)
    Q_PROPERTY(double diskAverageWait READ diskAverageWait NOTIFY stateChanged)
    Q_PROPERTY(int diskScheduleStepIndex READ diskScheduleStepIndex NOTIFY stateChanged)
    Q_PROPERTY(QVariantList diskScheduleRows READ diskScheduleRows NOTIFY stateChanged)
    Q_PROPERTY(QVariantList diskTrajectoryRows READ diskTrajectoryRows NOTIFY stateChanged)
    Q_PROPERTY(QVariantList diskComparisonRows READ diskComparisonRows NOTIFY stateChanged)
    Q_PROPERTY(QStringList logRows READ logRows NOTIFY stateChanged)
    Q_PROPERTY(int simulationIntervalMs READ simulationIntervalMs WRITE setSimulationIntervalMs NOTIFY simulationIntervalChanged)

public:
    explicit KernelBridge(QObject *parent = nullptr);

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
    double cpuUtilization() const;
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
    bool running() const;
    void setRunning(bool value);
    bool autoArrival() const;
    void setAutoArrival(bool value);

    QVariantList processRows() const;
    QVariantList memoryRows() const;
    QVariantList deviceRows() const;
    QVariantList directoryRows() const;
    QVariantList diskRows() const;
    QVariantList applicationRows() const;
    QVariantList cpuTraceRows() const;
    QString calculatorStatus() const;
    QString calculatorResult() const;
    int calculatorProcessId() const;
    int calculatorWorkRemaining() const;
    int calculatorWorkTotal() const;
    QString diskAlgorithm() const;
    int diskTotalMovement() const;
    double diskAverageMovement() const;
    double diskAverageWait() const;
    int diskScheduleStepIndex() const;
    QVariantList diskScheduleRows() const;
    QVariantList diskTrajectoryRows() const;
    QVariantList diskComparisonRows() const;
    QStringList logRows() const;
    int simulationIntervalMs() const;
    void setSimulationIntervalMs(int value);

    Q_INVOKABLE void step();
    Q_INVOKABLE void reset();
    Q_INVOKABLE void clearLogs();
    Q_INVOKABLE QString executeCommand(const QString &line);
    Q_INVOKABLE bool openApplication(const QString &id);
    Q_INVOKABLE void closeApplication(const QString &id);
    Q_INVOKABLE QVariantList listDirectory(const QString &path) const;
    Q_INVOKABLE QString readFile(const QString &path) const;
    Q_INVOKABLE QString launchCalculator(const QString &expression);
    Q_INVOKABLE QString launchStressTest();
    Q_INVOKABLE QString stopStressTest();
    Q_INVOKABLE void terminateProcess(int pid);
    Q_INVOKABLE QString runDiskSchedule(const QString &algorithm);
    Q_INVOKABLE QString writeLargeDiskTestFile();
    Q_INVOKABLE QString deleteLargeDiskTestFile();
    Q_INVOKABLE void diskScheduleStep();

signals:
    void stateChanged();
    void runningChanged();
    void simulationIntervalChanged();

private:
    KernelSimulator simulator;
    QTimer timer;
};
