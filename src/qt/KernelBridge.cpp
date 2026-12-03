#include "KernelBridge.h"

// Bridge 不实现操作系统规则，只负责 QML 属性转发和真实时间定时器。

#include <algorithm>

KernelBridge::KernelBridge(QObject *parent)
    : QObject(parent)
    , simulator(this)
{
    timer.setInterval(420);
    connect(&timer, &QTimer::timeout, this, &KernelBridge::step);
    connect(&simulator, &KernelSimulator::stateChanged, this, &KernelBridge::stateChanged);
}

int KernelBridge::systemTime() const
{
    return simulator.systemTime();
}

int KernelBridge::currentProcessId() const
{
    return simulator.currentProcessId();
}

int KernelBridge::currentX() const
{
    return simulator.currentX();
}

int KernelBridge::currentPc() const
{
    return simulator.currentPc();
}

int KernelBridge::lastInterrupts() const
{
    return simulator.lastInterrupts();
}

QVariantMap KernelBridge::lastExecution() const
{
    return simulator.lastExecution();
}

int KernelBridge::activeProcessCount() const
{
    return simulator.activeProcessCount();
}

QStringList KernelBridge::readyPids() const
{
    return simulator.readyPids();
}

QStringList KernelBridge::blockedPids() const
{
    return simulator.blockedPids();
}

QStringList KernelBridge::memoryWaiters() const
{
    return simulator.memoryWaiters();
}

double KernelBridge::cpuUtilization() const
{
    return simulator.cpuUtilization();
}

int KernelBridge::cpuBusyTicks() const
{
    return simulator.cpuBusyTicks();
}

int KernelBridge::quantumRemaining() const
{
    return simulator.quantumRemaining();
}

int KernelBridge::quantum() const
{
    return simulator.quantum();
}

void KernelBridge::setQuantum(int value)
{
    simulator.setQuantum(value);
}

QString KernelBridge::currentInstruction() const
{
    return simulator.currentInstruction();
}

QString KernelBridge::currentProcessState() const
{
    return simulator.currentProcessState();
}

int KernelBridge::memoryUsed() const
{
    return simulator.memoryUsed();
}

int KernelBridge::diskUsed() const
{
    return simulator.diskUsed();
}

int KernelBridge::diskFree() const
{
    return simulator.diskFree();
}

QVariantMap KernelBridge::memoryStats() const
{
    return simulator.memoryStats();
}

bool KernelBridge::running() const
{
    return timer.isActive();
}

void KernelBridge::setRunning(bool value)
{
    if (value == running())
        return;
    if (value)
        timer.start();
    else
        timer.stop();
    emit runningChanged();
}

bool KernelBridge::autoArrival() const
{
    return simulator.autoArrival();
}

void KernelBridge::setAutoArrival(bool value)
{
    simulator.setAutoArrival(value);
}

QVariantList KernelBridge::processRows() const
{
    return simulator.processRows();
}

QVariantList KernelBridge::memoryRows() const
{
    return simulator.memoryRows();
}

QVariantList KernelBridge::deviceRows() const
{
    return simulator.deviceRows();
}

QVariantList KernelBridge::directoryRows() const
{
    return simulator.directoryRows();
}

QVariantList KernelBridge::diskRows() const
{
    return simulator.diskRows();
}

QVariantList KernelBridge::applicationRows() const
{
    return simulator.applicationRows();
}

QVariantList KernelBridge::cpuTraceRows() const
{
    return simulator.cpuTraceRows();
}

QString KernelBridge::calculatorStatus() const
{
    return simulator.calculatorStatus();
}

QString KernelBridge::calculatorResult() const
{
    return simulator.calculatorResult();
}

int KernelBridge::calculatorProcessId() const
{
    return simulator.calculatorProcessId();
}

int KernelBridge::calculatorWorkRemaining() const
{
    return simulator.calculatorWorkRemaining();
}

int KernelBridge::calculatorWorkTotal() const
{
    return simulator.calculatorWorkTotal();
}

QString KernelBridge::diskAlgorithm() const
{
    return simulator.diskAlgorithm();
}

int KernelBridge::diskTotalMovement() const
{
    return simulator.diskTotalMovement();
}

double KernelBridge::diskAverageMovement() const
{
    return simulator.diskAverageMovement();
}

double KernelBridge::diskAverageWait() const
{
    return simulator.diskAverageWait();
}

int KernelBridge::diskScheduleStepIndex() const
{
    return simulator.diskScheduleStepIndex();
}

QVariantList KernelBridge::diskScheduleRows() const
{
    return simulator.diskScheduleRows();
}

QVariantList KernelBridge::diskTrajectoryRows() const
{
    return simulator.diskTrajectoryRows();
}

QVariantList KernelBridge::diskComparisonRows() const
{
    return simulator.diskComparisonRows();
}

QStringList KernelBridge::logRows() const
{
    return simulator.logs();
}

int KernelBridge::simulationIntervalMs() const
{
    return timer.interval();
}

void KernelBridge::setSimulationIntervalMs(int value)
{
    const int clamped = std::clamp(value, 80, 2000);
    if (clamped == timer.interval())
        return;
    timer.setInterval(clamped);
    emit simulationIntervalChanged();
}

void KernelBridge::step()
{
    simulator.step();
}

void KernelBridge::reset()
{
    // 重置必须停止定时器，避免刚恢复初始状态就被后台 tick 立即推进。
    const bool wasRunning = running();
    timer.stop();
    simulator.reset();
    if (wasRunning)
        emit runningChanged();
}

void KernelBridge::clearLogs()
{
    simulator.clearLogs();
}

QString KernelBridge::executeCommand(const QString &line)
{
    return simulator.executeCommand(line);
}

bool KernelBridge::openApplication(const QString &id)
{
    return simulator.openApplication(id);
}

void KernelBridge::closeApplication(const QString &id)
{
    simulator.closeApplication(id);
}

QVariantList KernelBridge::listDirectory(const QString &path) const
{
    return simulator.listDirectory(path);
}

QString KernelBridge::readFile(const QString &path) const
{
    return simulator.readFile(path);
}

QString KernelBridge::launchCalculator(const QString &expression)
{
    return simulator.launchCalculator(expression);
}

QString KernelBridge::launchStressTest()
{
    return simulator.launchStressTest();
}

QString KernelBridge::stopStressTest()
{
    return simulator.stopStressTest();
}

void KernelBridge::terminateProcess(int pid)
{
    simulator.terminateProcess(pid);
}

QString KernelBridge::runDiskSchedule(const QString &algorithm)
{
    return simulator.runDiskSchedule(algorithm);
}

QString KernelBridge::writeLargeDiskTestFile()
{
    return simulator.writeLargeDiskTestFile();
}

QString KernelBridge::deleteLargeDiskTestFile()
{
    return simulator.deleteLargeDiskTestFile();
}

void KernelBridge::diskScheduleStep()
{
    simulator.diskScheduleStep();
}
