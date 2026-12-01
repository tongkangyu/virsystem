#include "KernelSimulator.h"

// KernelSimulator 是唯一可跨模块改变系统状态的协调层。

#include "SystemTypes.h"
#include "apps/ApplicationManager.h"
#include "apps/CalculatorEngine.h"
#include "cpu/CPU.h"
#include "disk/DiskScheduler.h"
#include "device/DeviceManager.h"
#include "filesystem/FileSystem.h"
#include "memory/MemoryManager.h"
#include "memory/SwapManager.h"
#include "process/ProcessManager.h"
#include "process/Scheduler.h"
#include "storage/DiskImage.h"

#include <QRegularExpression>

#include <random>
#include <deque>

struct KernelSimulator::Impl
{
    // 物理磁盘必须先构造，供文件系统和交换管理器以引用方式共享。
    DiskImage disk;
    FileSystem fileSystem{disk};
    MemoryManager memory;
    SwapManager swap{disk};
    ProcessManager processes;
    Scheduler scheduler;
    CPU cpu;
    DeviceManager devices;
    ApplicationManager applications;
    CalculatorEngine calculator;
    QStringList logs;
    QVariantList cpuTrace;
    DiskScheduleResult diskResult;
    QVariantList diskComparisons;
    int diskPlaybackStep = 0;
    int calculatorPid = -1;
    std::mt19937 random{20260804u};
    int systemTime = 0;
    int cpuBusyTicks = 0;
    int rollingBusyTicks = 0;
    std::deque<bool> cpuSamples;
    int nextAutoArrival = 3;
    bool autoArrival = true;

    void recordCpuSample(bool busy)
    {
        // 利用率使用滑动窗口而非开机以来平均值，使压力开始/停止后的变化可及时观察。
        cpuSamples.push_back(busy);
        if (busy)
            ++rollingBusyTicks;
        if (cpuSamples.size() > 24) {
            if (cpuSamples.front())
                --rollingBusyTicks;
            cpuSamples.pop_front();
        }
    }

    bool swapOutOne(KernelSimulator *owner, int excludedPid = -1)
    {
        // 创建或换入失败时，尝试换出一个符合条件的就绪驻留进程。
        const int candidatePid = processes.swapCandidate(excludedPid);
        if (candidatePid == -1)
            return false;
        os::ProcessControlBlock *candidate = processes.find(candidatePid);
        if (!candidate)
            return false;
        int slot = -1;
        if (!swap.store(*candidate, slot))
            return false;
        memory.release(candidatePid);
        processes.markSwappedOut(candidatePid, slot);
        owner->appendLog(QStringLiteral("P%1 swapped out to slot %2; memory released")
                             .arg(candidatePid)
                             .arg(slot));
        return true;
    }

    bool swapIn(int pid, KernelSimulator *owner)
    {
        os::ProcessControlBlock *process = processes.find(pid);
        if (!process || process->resident || process->swapSlot < 0)
            return process != nullptr;

        int start = -1;
        if (!memory.allocate(process->memorySize, pid, start)) {
            if (!swapOutOne(owner, pid) || !memory.allocate(process->memorySize, pid, start))
                return false;
        }
        if (!swap.restore(process->swapSlot, *process)) {
            memory.release(pid);
            return false;
        }
        processes.markSwappedIn(pid, start);
        owner->appendLog(QStringLiteral("P%1 swapped in from slot; memory start=%2")
                             .arg(pid)
                             .arg(start));
        return true;
    }

    int createProgram(KernelSimulator *owner, const os::Program &program, bool automatic, QString &error)
    {
        int pid = processes.create(program, memory, error);
        if (pid < 0 && error == QStringLiteral("User memory cannot satisfy this process.")) {
            if (swapOutOne(owner))
                pid = processes.create(program, memory, error);
        }
        if (pid < 0)
            return -1;

        owner->appendLog(QStringLiteral("P%1 created from %2 (%3 bytes), New -> Ready")
                             .arg(pid)
                             .arg(program.path)
                             .arg(processes.find(pid)->memorySize));
        if (automatic)
            owner->appendLog(QStringLiteral("Automatic arrival selected %1").arg(program.path));
        return pid;
    }

    int createProcess(KernelSimulator *owner, const QString &path, bool automatic, QString &error)
    {
        os::Program program;
        if (!fileSystem.program(path, program, error))
            return -1;
        return createProgram(owner, program, automatic, error);
    }

    void dispatch(KernelSimulator *owner)
    {
        const int candidate = processes.peekReady();
        if (candidate != -1) {
            const os::ProcessControlBlock *process = processes.find(candidate);
            if (process && !process->resident && !swapIn(candidate, owner))
                return;
        }
        const int pid = scheduler.dispatch(processes);
        if (pid != -1)
            owner->appendLog(QStringLiteral("Scheduler dispatched P%1").arg(pid));
    }

    void recordCpuTrace(const os::ProcessControlBlock &process, const QString &event)
    {
        QVariantMap row;
        row[QStringLiteral("time")] = systemTime;
        row[QStringLiteral("pid")] = process.pid;
        row[QStringLiteral("program")] = process.programPath;
        row[QStringLiteral("instruction")] = process.currentInstruction;
        row[QStringLiteral("event")] = event;
        row[QStringLiteral("pc")] = process.pc;
        row[QStringLiteral("x")] = process.x;
        row[QStringLiteral("quantum")] = process.quantum;
        cpuTrace.append(row);
        while (cpuTrace.size() > 160)
            cpuTrace.removeFirst();
    }

    void handleDeviceEvents(KernelSimulator *owner, const QVector<os::DeviceEvent> &events)
    {
        // 设备模块只报告事件，PCB 状态迁移和 PC 推进统一由内核完成。
        for (const os::DeviceEvent &event : events) {
            os::ProcessControlBlock *process = processes.find(event.pid);
            if (event.kind == os::DeviceEvent::Kind::Completed) {
                if (process) {
                    process->ioActive = false;
                    process->blockedDevice = QChar();
                    process->blockReason.clear();
                    if (process->state == os::ProcessState::Blocked) {
                        process->state = os::ProcessState::Ready;
                        processes.enqueueReady(process->pid);
                    }
                }
                owner->appendLog(QStringLiteral("Device %1 completed for P%2; process awakened")
                                     .arg(event.type)
                                     .arg(event.pid));
                continue;
            }

            if (!process || process->state == os::ProcessState::Exited)
                continue;
            process->ioWaiting = false;
            process->ioActive = true;
            ++process->pc;
            process->blockReason = QStringLiteral("I/O on device %1").arg(event.type);
            owner->appendLog(QStringLiteral("P%1 acquired %2%3 from the wait queue")
                                 .arg(event.pid)
                                 .arg(event.type)
                                 .arg(event.slotNumber));
        }
    }

    void tickDevices(KernelSimulator *owner)
    {
        handleDeviceEvents(owner, devices.tick());
    }

    void tickSleepers(KernelSimulator *owner)
    {
        for (int pid : processes.tickSleepers())
            owner->appendLog(QStringLiteral("P%1 sleep completed; process awakened").arg(pid));
    }

    void requestDevice(KernelSimulator *owner, os::ProcessControlBlock &process, QChar type, int duration)
    {
        process.blockedDevice = type;
        process.blockReason = QStringLiteral("I/O on device %1").arg(type);
        process.state = os::ProcessState::Blocked;

        const DeviceRequestResult request = devices.request(process.pid, type, duration);
        process.ioActive = request.granted;
        process.ioWaiting = !request.granted;
        if (request.granted) {
            ++process.pc;
            owner->appendLog(QStringLiteral("P%1 acquired %2%3 for %4 ticks")
                                 .arg(process.pid)
                                 .arg(type)
                                 .arg(request.slotNumber)
                                 .arg(duration));
        } else {
            owner->appendLog(QStringLiteral("P%1 blocked: waiting for device %2")
                                 .arg(process.pid)
                                 .arg(type));
        }
        scheduler.clearCurrent();
    }

    void destroyProcess(KernelSimulator *owner, int pid)
    {
        os::ProcessControlBlock *process = processes.find(pid);
        if (!process)
            return;
        const int value = process->x;
        const int swapSlot = process->resident ? -1 : process->swapSlot;
        processes.destroy(pid, memory);
        if (swapSlot >= 0)
            swap.release(swapSlot);
        if (scheduler.currentPid() == pid)
            scheduler.clearCurrent();
        owner->appendLog(QStringLiteral("P%1 exited; memory released; x=%2").arg(pid).arg(value));
    }

    void maybeAutoCreate(KernelSimulator *owner)
    {
        if (!autoArrival || systemTime < nextAutoArrival)
            return;
        nextAutoArrival = systemTime + 6 + static_cast<int>(random() % 6);
        const QStringList executables = fileSystem.executablePaths();
        if (processes.activeCount() >= os::MaxProcesses || executables.isEmpty())
            return;
        const int index = static_cast<int>(random() % static_cast<unsigned int>(executables.size()));
        QString error;
        createProcess(owner, executables.at(index), true, error);
    }

    void reset()
    {
        // 先格式化文件系统，再清空 Swap 分区，确保共享磁盘中的两个区域都回到初始状态。
        fileSystem.reset();
        memory.reset();
        swap.reset();
        processes.reset();
        scheduler.reset();
        devices.reset();
        applications.reset();
        logs.clear();
        cpuTrace.clear();
        diskResult = {};
        diskComparisons.clear();
        diskPlaybackStep = 0;
        calculatorPid = -1;
        systemTime = 0;
        cpuBusyTicks = 0;
        rollingBusyTicks = 0;
        cpuSamples.clear();
        nextAutoArrival = 3;
        autoArrival = true;
    }
};

KernelSimulator::KernelSimulator(QObject *parent)
    : QObject(parent)
    , d(std::make_unique<Impl>())
{
    reset();
}

KernelSimulator::~KernelSimulator() = default;

void KernelSimulator::appendLog(const QString &message)
{
    const QString entry = QStringLiteral("[%1] %2").arg(d->systemTime, 4, 10, QChar('0')).arg(message);
    d->logs.append(entry);
    while (d->logs.size() > 240)
        d->logs.removeFirst();
    emit logAdded(entry);
}

int KernelSimulator::systemTime() const
{
    return d->systemTime;
}

int KernelSimulator::currentProcessId() const
{
    return d->scheduler.currentPid();
}

int KernelSimulator::currentX() const
{
    const auto *current = d->processes.find(d->scheduler.currentPid());
    return current ? current->x : 0;
}

double KernelSimulator::cpuUtilization() const
{
    return !d->cpuSamples.empty() ? 100.0 * d->rollingBusyTicks / d->cpuSamples.size() : 0.0;
}

int KernelSimulator::cpuBusyTicks() const
{
    return d->cpuBusyTicks;
}

int KernelSimulator::quantumRemaining() const
{
    const auto *current = d->processes.find(d->scheduler.currentPid());
    return current ? current->quantum : 0;
}

int KernelSimulator::quantum() const
{
    return d->scheduler.quantum();
}

void KernelSimulator::setQuantum(int value)
{
    d->scheduler.setQuantum(value);
    emit stateChanged();
}

QString KernelSimulator::currentInstruction() const
{
    const auto *current = d->processes.find(d->scheduler.currentPid());
    return current ? current->currentInstruction : QStringLiteral("idle");
}

QString KernelSimulator::currentProcessState() const
{
    const auto *current = d->processes.find(d->scheduler.currentPid());
    return current ? os::processStateName(current->state) : QStringLiteral("Idle");
}

int KernelSimulator::memoryUsed() const
{
    return d->memory.used();
}

int KernelSimulator::diskUsed() const
{
    return d->fileSystem.diskUsed();
}

int KernelSimulator::diskFree() const
{
    return d->fileSystem.diskFree();
}

QVariantMap KernelSimulator::memoryStats() const
{
    return d->memory.statsMap();
}

int KernelSimulator::swapUsed() const
{
    return d->swap.used();
}

int KernelSimulator::swapFree() const
{
    return d->swap.free();
}

bool KernelSimulator::autoArrival() const
{
    return d->autoArrival;
}

void KernelSimulator::setAutoArrival(bool enabled)
{
    d->autoArrival = enabled;
    emit stateChanged();
}

QVariantList KernelSimulator::processRows() const
{
    return d->processes.rows();
}

QVariantList KernelSimulator::memoryRows() const
{
    return d->memory.rows();
}

QVariantList KernelSimulator::deviceRows() const
{
    return d->devices.rows();
}

QVariantList KernelSimulator::directoryRows() const
{
    return d->fileSystem.directoryRows();
}

QVariantList KernelSimulator::diskRows() const
{
    // 文件系统提供静态分区状态，已用 Swap 槽在此覆盖为动态状态供 QML 着色。
    QVariantList rows = d->fileSystem.diskRows();
    for (const QVariant &value : d->swap.rows()) {
        const QVariantMap slot = value.toMap();
        if (!slot.value(QStringLiteral("used")).toBool())
            continue;
        const int startBlock = slot.value(QStringLiteral("startBlock")).toInt();
        const int blockCount = slot.value(QStringLiteral("blocks")).toInt();
        const QString owner = QStringLiteral("Swap slot %1: P%2")
                                  .arg(slot.value(QStringLiteral("slot")).toInt())
                                  .arg(slot.value(QStringLiteral("pid")).toInt());
        for (int offset = 0; offset < blockCount; ++offset) {
            QVariantMap row = rows.at(startBlock + offset).toMap();
            row[QStringLiteral("status")] = QStringLiteral("swap-used");
            row[QStringLiteral("owner")] = owner;
            rows[startBlock + offset] = row;
        }
    }
    return rows;
}

QVariantList KernelSimulator::fatRows() const
{
    return d->fileSystem.fatRows();
}

QVariantList KernelSimulator::swapRows() const
{
    return d->swap.rows();
}

QVariantList KernelSimulator::applicationRows() const
{
    QVariantList result = d->applications.rows();
    for (QVariant &value : result) {
        QVariantMap row = value.toMap();
        if (row.value(QStringLiteral("id")).toString() == QStringLiteral("calculator")) {
            row[QStringLiteral("status")] = calculatorStatus();
            row[QStringLiteral("pid")] = calculatorProcessId();
        }
        value = row;
    }
    return result;
}

QVariantList KernelSimulator::cpuTraceRows() const
{
    return d->cpuTrace;
}

QVariantList KernelSimulator::listDirectory(const QString &path) const
{
    return d->fileSystem.listDirectory(path);
}

QString KernelSimulator::readFile(const QString &path) const
{
    return d->fileSystem.readFile(path);
}

QStringList KernelSimulator::logs() const
{
    return d->logs;
}

bool KernelSimulator::openApplication(const QString &id)
{
    const bool opened = d->applications.open(id);
    if (opened)
        appendLog(QStringLiteral("Application opened: %1").arg(id));
    emit stateChanged();
    return opened;
}

void KernelSimulator::closeApplication(const QString &id)
{
    d->applications.close(id);
    emit stateChanged();
}

QString KernelSimulator::launchCalculator(const QString &expression)
{
    const CalculatorEngine::Result calculation = d->calculator.evaluate(expression);
    if (!calculation.success) {
        appendLog(QStringLiteral("Calculator rejected input: %1").arg(calculation.error));
        emit stateChanged();
        return calculation.error;
    }

    os::Program program;
    program.path = QStringLiteral("calculator");
    program.application = os::ApplicationKind::Calculator;
    program.applicationId = QStringLiteral("calculator");
    program.applicationInput = expression;
    program.applicationOutput = QString::number(calculation.value);
    program.workload = calculation.workload;
    program.instructions = QStringList(calculation.workload, QStringLiteral("calculate"));
    program.instructions.append(QStringLiteral("end"));

    QString error;
    const int pid = d->createProgram(this, program, false, error);
    if (pid < 0) {
        appendLog(QStringLiteral("Calculator could not start: %1").arg(error));
        emit stateChanged();
        return error;
    }
    d->calculatorPid = pid;
    d->applications.open(QStringLiteral("calculator"));
    appendLog(QStringLiteral("Calculator P%1 started for %2").arg(pid).arg(expression));
    emit stateChanged();
    return QStringLiteral("Calculator process P%1 started.").arg(pid);
}

QString KernelSimulator::calculatorStatus() const
{
    const os::ProcessControlBlock *process = d->processes.find(d->calculatorPid);
    if (!process)
        return QStringLiteral("Idle");
    if (process->state == os::ProcessState::Exited)
        return QStringLiteral("Completed");
    return os::processStateName(process->state);
}

QString KernelSimulator::calculatorResult() const
{
    const os::ProcessControlBlock *process = d->processes.find(d->calculatorPid);
    return process && process->state == os::ProcessState::Exited ? process->applicationOutput : QString();
}

int KernelSimulator::calculatorProcessId() const
{
    return d->calculatorPid;
}

int KernelSimulator::calculatorWorkRemaining() const
{
    const os::ProcessControlBlock *process = d->processes.find(d->calculatorPid);
    return process ? process->workRemaining : 0;
}

int KernelSimulator::calculatorWorkTotal() const
{
    const os::ProcessControlBlock *process = d->processes.find(d->calculatorPid);
    return process ? process->workTotal : 0;
}

QString KernelSimulator::launchStressTest()
{
    QStringList started;
    d->autoArrival = false;
    for (int index = 0; index < 6; ++index) {
        os::Program program;
        program.path = QStringLiteral("stress-%1").arg(index + 1);
        program.instructions = QStringList(72, QStringLiteral("x++"));
        program.instructions.append(QStringLiteral("end"));
        QString error;
        const int pid = d->createProgram(this, program, false, error);
        if (pid >= 0)
            started << QStringLiteral("P%1").arg(pid);
    }
    emit stateChanged();
    return started.isEmpty() ? QStringLiteral("No stress process could be started.")
                             : QStringLiteral("CPU pressure: %1 long-running processes; automatic arrivals disabled.")
                                   .arg(started.size());
}

QString KernelSimulator::stopStressTest()
{
    QVector<int> stressPids;
    for (const QVariant &value : d->processes.rows()) {
        const QVariantMap row = value.toMap();
        if (row.value(QStringLiteral("program")).toString().startsWith(QStringLiteral("stress-"))
            && row.value(QStringLiteral("state")).toString() != QStringLiteral("Exited")) {
            stressPids.append(row.value(QStringLiteral("pid")).toInt());
        }
    }
    for (int pid : stressPids)
        terminateProcess(pid);

    const QString message = stressPids.isEmpty()
        ? QStringLiteral("No CPU pressure process is running.")
        : QStringLiteral("Stopped %1 CPU pressure processes.").arg(stressPids.size());
    appendLog(message);
    emit stateChanged();
    return message;
}

void KernelSimulator::terminateProcess(int pid)
{
    os::ProcessControlBlock *process = d->processes.find(pid);
    if (!process || process->state == os::ProcessState::Exited)
        return;
    // 所有终止入口共用设备清理，避免 I/O 槽或等待队列残留已退出 PID。
    d->handleDeviceEvents(this, d->devices.cancelProcess(pid));
    const int value = process->x;
    const int swapSlot = process->resident ? -1 : process->swapSlot;
    if (d->scheduler.currentPid() == pid)
        d->scheduler.clearCurrent();
    d->processes.destroy(pid, d->memory);
    if (swapSlot >= 0)
        d->swap.release(swapSlot);
    appendLog(QStringLiteral("P%1 terminated by user; memory released; x=%2").arg(pid).arg(value));
    emit stateChanged();
}

QString KernelSimulator::runDiskSchedule(const QString &algorithm)
{
    const DiskAlgorithm selected = DiskScheduler::algorithmFromName(algorithm);
    const QVector<DiskRequest> requests = DiskScheduler::demoRequests();
    d->diskResult = DiskScheduler::run(selected, requests, 100, true);
    d->diskComparisons.clear();
    for (const DiskAlgorithm candidate : {DiskAlgorithm::FCFS, DiskAlgorithm::SSTF,
                                          DiskAlgorithm::SCAN, DiskAlgorithm::CSCAN}) {
        const DiskScheduleResult comparison = DiskScheduler::run(candidate, requests, 100, true);
        QVariantMap row;
        row[QStringLiteral("algorithm")] = DiskScheduler::algorithmName(candidate);
        row[QStringLiteral("totalMovement")] = comparison.totalMovement;
        row[QStringLiteral("averageMovement")] = comparison.averageMovement;
        row[QStringLiteral("averageWait")] = comparison.averageWait;
        row[QStringLiteral("selected")] = candidate == selected;
        d->diskComparisons.append(row);
    }
    d->diskPlaybackStep = 0;
    appendLog(QStringLiteral("Disk scheduling demo: %1, %2 requests, head=100, upward")
                  .arg(DiskScheduler::algorithmName(selected))
                  .arg(requests.size()));
    emit stateChanged();
    return DiskScheduler::algorithmName(selected);
}

QString KernelSimulator::writeLargeDiskTestFile()
{
    const QString payload(4096, QChar('X'));
    return executeCommand(QStringLiteral("create \\tmp\\big.t %1").arg(payload));
}

QString KernelSimulator::deleteLargeDiskTestFile()
{
    return executeCommand(QStringLiteral("delete \\tmp\\big.t"));
}

void KernelSimulator::diskScheduleStep()
{
    if (d->diskPlaybackStep < d->diskResult.order.size())
        ++d->diskPlaybackStep;
    emit stateChanged();
}

QVariantList KernelSimulator::diskScheduleRows() const
{
    QVariantList result = d->diskResult.rows();
    for (int index = 0; index < result.size(); ++index) {
        QVariantMap row = result.at(index).toMap();
        row[QStringLiteral("played")] = index < d->diskPlaybackStep;
        result[index] = row;
    }
    return result;
}

QVariantList KernelSimulator::diskTrajectoryRows() const
{
    QVariantList result;
    for (int index = 0; index < d->diskResult.trajectory.size(); ++index) {
        QVariantMap row;
        row[QStringLiteral("index")] = index;
        row[QStringLiteral("track")] = d->diskResult.trajectory.at(index);
        row[QStringLiteral("played")] = index <= d->diskPlaybackStep;
        result.append(row);
    }
    return result;
}

QVariantList KernelSimulator::diskComparisonRows() const
{
    return d->diskComparisons;
}

QString KernelSimulator::diskAlgorithm() const
{
    return DiskScheduler::algorithmName(d->diskResult.algorithm);
}

int KernelSimulator::diskTotalMovement() const
{
    return d->diskResult.totalMovement;
}

double KernelSimulator::diskAverageMovement() const
{
    return d->diskResult.averageMovement;
}

double KernelSimulator::diskAverageWait() const
{
    return d->diskResult.averageWait;
}

int KernelSimulator::diskScheduleStepIndex() const
{
    return d->diskPlaybackStep;
}

QString KernelSimulator::executeCommand(const QString &line)
{
    // 内核命令在此处理，文件类命令继续交由 FileSystem 保持模块边界。
    const QStringList tokens = line.trimmed().split(QRegularExpression(QStringLiteral("\\s+")), Qt::SkipEmptyParts);
    if (tokens.isEmpty())
        return {};

    const QString command = tokens.first().toLower();
    auto finish = [this](const QString &message) {
        if (!message.isEmpty())
            appendLog(message);
        emit stateChanged();
        return message;
    };

    if (command == QStringLiteral("help"))
        return finish(QStringLiteral("Commands: create delete type copy move mkdir rmdir dir run kill format help"));
    if (command == QStringLiteral("format")) {
        reset();
        return finish(QStringLiteral("Disk formatted and demo files restored."));
    }
    if (command == QStringLiteral("run")) {
        if (tokens.size() < 2)
            return finish(QStringLiteral("Usage: run \\path.e"));
        QString error;
        const int pid = d->createProcess(this, tokens.at(1), false, error);
        if (pid < 0)
            return finish(error);
        return finish(QStringLiteral("Process P%1 entered the ready queue.").arg(pid));
    }
    if (command == QStringLiteral("kill")) {
        if (tokens.size() != 2)
            return finish(QStringLiteral("Usage: kill P<number>"));
        QString pidText = tokens.at(1).trimmed();
        if (pidText.startsWith('P', Qt::CaseInsensitive))
            pidText.removeFirst();
        bool validPid = false;
        const int pid = pidText.toInt(&validPid);
        if (!validPid || pid <= 0)
            return finish(QStringLiteral("Usage: kill P<number>"));
        const os::ProcessControlBlock *process = d->processes.find(pid);
        if (!process || process->state == os::ProcessState::Exited)
            return finish(QStringLiteral("Process P%1 is not active.").arg(pid));

        terminateProcess(pid);
        return finish(QStringLiteral("Process P%1 killed.").arg(pid));
    }

    return finish(d->fileSystem.executeCommand(line));
}

void KernelSimulator::step()
{
    // 单个离散 tick 的固定顺序，保证同一输入下可复现调度与设备事件。
    ++d->systemTime;
    d->tickSleepers(this);
    d->tickDevices(this);
    d->maybeAutoCreate(this);

    const int currentPid = d->scheduler.currentPid();
    const auto *currentState = d->processes.find(currentPid);
    if (currentPid != -1 && (!currentState || currentState->state != os::ProcessState::Running))
        d->scheduler.clearCurrent();
    if (d->scheduler.currentPid() == -1)
        d->dispatch(this);

    if (d->scheduler.currentPid() == -1) {
        d->recordCpuSample(false);
        if (d->systemTime % 5 == 0)
            appendLog(QStringLiteral("CPU idle; no ready process."));
        emit stateChanged();
        return;
    }

    const int pid = d->scheduler.currentPid();
    os::ProcessControlBlock *process = d->processes.find(pid);
    if (!process) {
        d->recordCpuSample(false);
        d->scheduler.clearCurrent();
        emit stateChanged();
        return;
    }

    ++d->cpuBusyTicks;
    d->recordCpuSample(true);
    const os::CpuInstructionResult result = d->cpu.executeOne(*process);
    QString traceEvent = result.message;
    if (result.kind == os::CpuInstructionResult::Kind::DeviceRequest)
        traceEvent = QStringLiteral("request device %1").arg(result.device);
    else if (result.kind == os::CpuInstructionResult::Kind::ShellCommand)
        traceEvent = QStringLiteral("shell: %1").arg(result.shellCommand);
    else if (result.kind == os::CpuInstructionResult::Kind::Yield)
        traceEvent = QStringLiteral("yield");
    else if (result.kind == os::CpuInstructionResult::Kind::Sleep)
        traceEvent = QStringLiteral("sleep %1").arg(result.duration);
    else if (result.kind == os::CpuInstructionResult::Kind::Exited)
        traceEvent = QStringLiteral("exit");
    d->recordCpuTrace(*process, traceEvent);
    if (!result.message.isEmpty())
        appendLog(result.message);

    if (result.kind == os::CpuInstructionResult::Kind::DeviceRequest) {
        d->requestDevice(this, *process, result.device, result.duration);
    } else if (result.kind == os::CpuInstructionResult::Kind::Exited) {
        if (process->application == os::ApplicationKind::Calculator)
            appendLog(QStringLiteral("Calculator P%1 result: %2").arg(pid).arg(process->applicationOutput));
        d->destroyProcess(this, pid);
    } else if (result.kind == os::CpuInstructionResult::Kind::Yield) {
        d->scheduler.preempt(d->processes);
    } else if (result.kind == os::CpuInstructionResult::Kind::Sleep) {
        process->sleepRemaining = result.duration;
        process->state = os::ProcessState::Blocked;
        process->blockReason = QStringLiteral("Sleeping (%1 ticks)").arg(result.duration);
        d->scheduler.clearCurrent();
    } else if (result.kind == os::CpuInstructionResult::Kind::ShellCommand) {
        const QString command = result.shellCommand.section(QRegularExpression(QStringLiteral("\\s+")), 0, 0).toLower();
        if (command == QStringLiteral("format")) {
            appendLog(QStringLiteral("P%1 script command denied: format is not allowed.").arg(pid));
        } else {
            executeCommand(result.shellCommand);
        }
    }

    // 脚本 run 可扩展 PCB 容器，kill 可终止当前进程；此处必须重新查询 PID。
    if ((result.kind == os::CpuInstructionResult::Kind::Executed
         || result.kind == os::CpuInstructionResult::Kind::ShellCommand)
        && d->scheduler.currentPid() == pid) {
        os::ProcessControlBlock *current = d->processes.find(pid);
        if (current && current->state == os::ProcessState::Running) {
            --current->quantum;
            if (current->quantum <= 0) {
                appendLog(QStringLiteral("Time slice interrupt: P%1 preempted.").arg(pid));
                d->scheduler.preempt(d->processes);
            }
        }
    }

    if (d->scheduler.currentPid() == -1)
        d->dispatch(this);
    emit stateChanged();
}

void KernelSimulator::reset()
{
    d->reset();
    appendLog(QStringLiteral("System reset; FAT disk and demo programs ready."));
    emit stateChanged();
}

void KernelSimulator::clearLogs()
{
    d->logs.clear();
    emit stateChanged();
}
