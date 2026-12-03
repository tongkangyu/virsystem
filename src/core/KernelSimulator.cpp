#include "KernelSimulator.h"

// KernelSimulator 是唯一可跨模块改变系统状态的协调层。

#include "SystemTypes.h"
#include "apps/ApplicationManager.h"
#include "apps/CalculatorEngine.h"
#include "cpu/CPU.h"
#include "cpu/InstructionCodec.h"
#include "disk/DiskScheduler.h"
#include "device/DeviceManager.h"
#include "filesystem/FileSystem.h"
#include "memory/MemoryManager.h"
#include "process/ProcessManager.h"
#include "process/Scheduler.h"
#include "storage/DiskImage.h"

#include <QRegularExpression>

#include <random>
#include <deque>

struct KernelSimulator::Impl
{
    // FileSystem 以引用使用物理磁盘。
    DiskImage disk;
    FileSystem fileSystem{disk};
    MemoryManager memory;
    ProcessManager processes;
    Scheduler scheduler;
    CPU cpu;
    DeviceManager devices;
    ApplicationManager applications;
    CalculatorEngine calculator;
    QStringList logs;
    QVariantList cpuTrace;
    QVariantMap lastExecution;
    DiskScheduleResult diskResult;
    QVariantList diskComparisons;
    int diskPlaybackStep = 0;
    int calculatorPid = -1;
    QVariantMap calculatorCompletion;
    struct Admission { os::Program program; int since; };
    std::deque<Admission> pendingPrograms;
    QVector<os::DeviceEvent> ioEvents;
    quint8 lastInterrupts = 0;
    static constexpr int WaitingForMemory = -2;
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

    int admit(KernelSimulator *owner, const os::Program &program, QString &error)
    {
        const int pid = processes.create(program, memory, error);
        if (pid >= 0) {
            owner->appendLog(QStringLiteral("P%1 created from %2 (%3 bytes), New -> Ready")
                                 .arg(pid).arg(program.path).arg(program.code.size()));
        }
        return pid;
    }

    int createProgram(KernelSimulator *owner, const os::Program &program, bool automatic, QString &error, bool waitForMemory = true)
    {
        if (program.code.isEmpty() || program.code.size() > os::UserMemorySize) {
            error = QStringLiteral("Program must fit in 512 B of user memory.");
            return -1;
        }
        int pid = -1;
        if (pendingPrograms.empty())
            pid = admit(owner, program, error);
        else
            error = QStringLiteral("User memory cannot satisfy this process.");
        if (automatic && pid >= 0)
            owner->appendLog(QStringLiteral("Automatic arrival selected %1").arg(program.path));
        if (pid >= 0 || !waitForMemory || error != QStringLiteral("User memory cannot satisfy this process."))
            return pid;
        if (pendingPrograms.size() >= os::MaxProcesses) {
            error = QStringLiteral("Memory wait queue is full.");
            return -1;
        }
        pendingPrograms.push_back({program, systemTime});
        return WaitingForMemory;
    }

    void admitWaiting(KernelSimulator *owner)
    {
        while (!pendingPrograms.empty()) {
            QString error;
            if (admit(owner, pendingPrograms.front().program, error) < 0)
                break; // 保持先到先装入，不绕过队首。
            pendingPrograms.pop_front();
        }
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
        const int pid = scheduler.dispatch(processes);
        if (const auto *process = processes.find(pid)) {
            cpu.restore(process->registers);
            owner->appendLog(QStringLiteral("Scheduler dispatched P%1").arg(pid));
        } else {
            cpu.restore(scheduler.idleProcess().registers);
        }
    }

    void recordCpuTrace(const os::ProcessControlBlock &process, const QString &event)
    {
        QVariantMap row;
        row[QStringLiteral("time")] = systemTime;
        row[QStringLiteral("pid")] = process.pid;
        row[QStringLiteral("program")] = process.programPath;
        row[QStringLiteral("instruction")] = process.registers.instruction;
        row[QStringLiteral("event")] = event;
        row[QStringLiteral("pc")] = process.registers.pc;
        row[QStringLiteral("x")] = process.registers.x;
        row[QStringLiteral("quantum")] = process.quantum;
        lastExecution = row;
        cpuTrace.append(row);
        while (cpuTrace.size() > 160)
            cpuTrace.removeFirst();
    }

    void handleDeviceEvents(KernelSimulator *owner, const QVector<os::DeviceEvent> &events)
    {
        for (const auto &event : events) {
            auto *process = processes.find(event.pid);
            if (!process)
                continue;
            if (event.kind == os::DeviceEvent::Kind::Completed) {
                if (processes.awake(event.pid)) {
                    owner->appendLog(QStringLiteral("I/O interrupt: device %1 completed for P%2; process awakened")
                                         .arg(event.type).arg(event.pid));
                }
            } else {
                process->blockReason = QStringLiteral("I/O on device %1").arg(event.type);
                owner->appendLog(QStringLiteral("P%1 acquired %2%3 from the wait queue")
                                     .arg(event.pid).arg(event.type).arg(event.slotNumber));
            }
        }
    }

    void requestDevice(KernelSimulator *owner, int pid, QChar type, int duration)
    {
        const auto request = devices.request(pid, type, duration);
        const QString reason = request.granted ? QStringLiteral("I/O on device %1").arg(type)
                                               : QStringLiteral("Waiting for device %1").arg(type);
        processes.block(pid, systemTime, reason);
        if (request.granted) {
            owner->appendLog(QStringLiteral("P%1 acquired %2%3 for %4 ticks")
                                 .arg(pid).arg(type).arg(request.slotNumber).arg(duration));
        } else {
            owner->appendLog(QStringLiteral("P%1 blocked: waiting for device %2").arg(pid).arg(type));
        }
        scheduler.clearCurrent();
    }

    void destroyProcess(KernelSimulator *owner, int pid, bool killed = false)
    {
        const auto *process = processes.find(pid);
        if (!process)
            return;
        const int value = process->registers.x;
        if (pid == calculatorPid) {
            calculatorCompletion = {{QStringLiteral("status"), killed ? QStringLiteral("Terminated") : QStringLiteral("Completed")},
                                    {QStringLiteral("output"), killed ? QString() : process->applicationOutput},
                                    {QStringLiteral("workTotal"), process->workTotal}};
            if (!killed)
                owner->appendLog(QStringLiteral("Calculator P%1 result: %2").arg(pid).arg(process->applicationOutput));
        }
        processes.destroy(pid, memory);
        if (scheduler.currentPid() == pid)
            scheduler.clearCurrent();
        owner->appendLog((killed ? QStringLiteral("P%1 terminated by user; memory released; x=%2")
                                 : QStringLiteral("P%1 exited; memory released; x=%2")).arg(pid).arg(value));
    }

    void serviceInterrupts(KernelSimulator *owner)
    {
        lastInterrupts |= cpu.status();
        if (cpu.pending(CPU::ProgramEnd)) {
            destroyProcess(owner, scheduler.currentPid());
            cpu.acknowledge(CPU::ProgramEnd);
        }
        if (cpu.pending(CPU::TimeSlice)) {
            const int pid = scheduler.currentPid();
            if (auto *process = processes.find(pid)) {
                process->registers = cpu.registers();
                owner->appendLog(QStringLiteral("Time slice interrupt: P%1 preempted.").arg(pid));
                scheduler.preempt(processes);
            } else {
                // 同一 tick 也可能已退出或阻塞，不能把这个进程重新入就绪队列。
                owner->appendLog(QStringLiteral("Time slice interrupt: P%1 already blocked or exited.")
                                     .arg(lastExecution.value(QStringLiteral("pid")).toInt()));
            }
            cpu.acknowledge(CPU::TimeSlice);
        }
        if (cpu.pending(CPU::IoComplete)) {
            handleDeviceEvents(owner, ioEvents);
            ioEvents.clear();
            cpu.acknowledge(CPU::IoComplete);
        }
    }

    void postDeviceEvents(KernelSimulator *owner, const QVector<os::DeviceEvent> &events)
    {
        for (const auto &event : events) {
            if (event.kind == os::DeviceEvent::Kind::Completed) {
                ioEvents = events; // 完成和同次设备授予一起按原顺序处理。
                cpu.raise(CPU::IoComplete);
                return;
            }
        }
        handleDeviceEvents(owner, events);
    }

    void maybeAutoCreate(KernelSimulator *owner)
    {
        if (!autoArrival || systemTime < nextAutoArrival)
            return;
        nextAutoArrival = systemTime + 6 + static_cast<int>(random() % 6);
        const QStringList executables = fileSystem.demoExecutablePaths();
        if (processes.activeCount() >= os::MaxProcesses || executables.isEmpty())
            return;
        const int index = static_cast<int>(random() % static_cast<unsigned int>(executables.size()));
        QString error;
        const QString path = executables.at(index);
        if (createProcess(owner, path, true, error) == WaitingForMemory)
            owner->appendLog(QStringLiteral("Automatic arrival: %1 waiting for user memory").arg(path));
    }

    bool reset(QString &error)
    {
        // 镜像重建成功后再重置其他模块；写盘失败时保留当前系统。
        if (!fileSystem.reset(error))
            return false;
        memory.reset();
        cpu.reset();
        ioEvents.clear();
        pendingPrograms.clear();
        lastInterrupts = 0;
        processes.reset();
        scheduler.reset();
        cpu.restore(scheduler.idleProcess().registers);
        devices.reset();
        applications.reset();
        logs.clear();
        cpuTrace.clear();
        lastExecution.clear();
        diskResult = {};
        diskComparisons.clear();
        diskPlaybackStep = 0;
        calculatorPid = -1;
        calculatorCompletion.clear();
        systemTime = 0;
        cpuBusyTicks = 0;
        rollingBusyTicks = 0;
        cpuSamples.clear();
        random.seed(20260804u);
        nextAutoArrival = 3;
        autoArrival = true;
        return true;
    }
};

KernelSimulator::KernelSimulator(QObject *parent)
    : QObject(parent)
    , d(std::make_unique<Impl>())
{
    d->cpu.restore(d->scheduler.idleProcess().registers);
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
    return d->cpu.registers().x;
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
    return d->cpu.registers().instruction;
}

int KernelSimulator::currentPc() const
{
    return d->cpu.registers().pc;
}

int KernelSimulator::lastInterrupts() const
{
    return d->lastInterrupts;
}

QVariantMap KernelSimulator::lastExecution() const
{
    return d->lastExecution;
}

QStringList KernelSimulator::readyPids() const
{
    return d->processes.readyPids();
}

QStringList KernelSimulator::blockedPids() const
{
    return d->processes.blockedPids(d->systemTime);
}

QStringList KernelSimulator::memoryWaiters() const
{
    QStringList result;
    for (const auto &request : d->pendingPrograms)
        result << QStringLiteral("%1 (%2 B / %3 tick)").arg(request.program.path)
                      .arg(request.program.code.size()).arg(d->systemTime - request.since);
    return result;
}

int KernelSimulator::activeProcessCount() const
{
    return d->processes.activeCount();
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
    return d->fileSystem.diskRows();
}

QVariantList KernelSimulator::fatRows() const
{
    return d->fileSystem.fatRows();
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
    program.applicationOutput = QString::number(calculation.value);
    program.workload = calculation.workload;
    program.code = QByteArray(calculation.workload, static_cast<char>(isa::Calculate));
    program.code.append(static_cast<char>(isa::End));

    QString error;
    const int pid = d->createProgram(this, program, false, error, false);
    if (pid < 0) {
        appendLog(QStringLiteral("Calculator could not start: %1").arg(error));
        emit stateChanged();
        return error;
    }
    d->calculatorCompletion.clear();
    d->calculatorPid = pid;
    d->applications.open(QStringLiteral("calculator"));
    appendLog(QStringLiteral("Calculator P%1 started for %2").arg(pid).arg(expression));
    emit stateChanged();
    return QStringLiteral("Calculator process P%1 started.").arg(pid);
}

QString KernelSimulator::calculatorStatus() const
{
    const os::ProcessControlBlock *process = d->processes.find(d->calculatorPid);
    return process ? os::processStateName(process->state)
                   : d->calculatorCompletion.value(QStringLiteral("status"), QStringLiteral("Idle")).toString();
}

QString KernelSimulator::calculatorResult() const
{
    return d->calculatorCompletion.value(QStringLiteral("output")).toString();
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
    return process ? process->workTotal : d->calculatorCompletion.value(QStringLiteral("workTotal")).toInt();
}

QString KernelSimulator::launchStressTest()
{
    QStringList started;
    d->autoArrival = false;
    for (int index = 0; index < 6; ++index) {
        os::Program program;
        program.path = QStringLiteral("stress-%1").arg(index + 1);
        program.code = QByteArray(72, static_cast<char>(isa::Increment));
        program.code.append(static_cast<char>(isa::End));
        QString error;
        const int pid = d->createProgram(this, program, false, error, false);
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
    if (!d->processes.find(pid))
        return;
    d->handleDeviceEvents(this, d->devices.cancelProcess(pid));
    d->destroyProcess(this, pid, true);
    if (d->scheduler.currentPid() == Scheduler::NoPid)
        d->dispatch(this);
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
        return finish(QStringLiteral("Commands: create delete type copy move mkdir rmdir dir readonly run kill format help"));
    if (command == QStringLiteral("format"))
        return reset();
    if (command == QStringLiteral("run")) {
        if (tokens.size() < 2)
            return finish(QStringLiteral("Usage: run \\path.e"));
        QString error;
        const int pid = d->createProcess(this, tokens.at(1), false, error);
        if (pid == Impl::WaitingForMemory)
            return finish(QStringLiteral("%1 queued: waiting for user memory.").arg(tokens.at(1)));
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
    // 到期 I/O 先设置 PSW 并处理，随后才允许调度与取指。
    ++d->systemTime;
    d->lastInterrupts = 0;
    d->postDeviceEvents(this, d->devices.tick());
    d->serviceInterrupts(this);
    d->admitWaiting(this);
    d->maybeAutoCreate(this);
    if (d->scheduler.currentPid() <= Scheduler::IdlePid)
        d->dispatch(this);

    const int pid = d->scheduler.currentPid();
    if (pid == Scheduler::IdlePid) {
        d->cpu.executeIdle();
        d->lastExecution = {{QStringLiteral("time"), d->systemTime},
                            {QStringLiteral("pid"), pid},
                            {QStringLiteral("instruction"), d->cpu.registers().instruction},
                            {QStringLiteral("x"), d->cpu.registers().x},
                            {QStringLiteral("pc"), d->cpu.registers().pc},
                            {QStringLiteral("quantum"), 0}};
        d->recordCpuSample(false);
        if (d->systemTime % 5 == 0)
            appendLog(QStringLiteral("CPU idle; no ready process."));
        emit stateChanged();
        return;
    }

    auto *process = d->processes.find(pid);
    Q_ASSERT(process);
    ++d->cpuBusyTicks;
    d->recordCpuSample(true);
    const auto opcode = d->memory.fetch(pid, process->memoryStart, d->cpu.registers().pc);
    const auto result = d->cpu.executeOne(pid, opcode);
    if (opcode == isa::Calculate)
        --process->workRemaining;
    process->registers = d->cpu.registers();
    --process->quantum;
    using Kind = os::CpuInstructionResult::Kind;
    QString event = result.message;
    if (result.kind == Kind::DeviceRequest)
        event = QStringLiteral("request device %1").arg(result.device);
    else if (result.kind == Kind::Exited)
        event = QStringLiteral("exit");
    else if (opcode == isa::Calculate)
        event = QStringLiteral("calculate; %1 ticks remaining").arg(process->workRemaining);
    d->recordCpuTrace(*process, event);
    if (!result.message.isEmpty())
        appendLog(result.message);

    if (process->quantum == 0)
        d->cpu.raise(CPU::TimeSlice);
    if (result.kind == Kind::DeviceRequest)
        d->requestDevice(this, pid, result.device, result.duration);
    d->serviceInterrupts(this);
    if (d->scheduler.currentPid() == Scheduler::NoPid)
        d->dispatch(this);
    emit stateChanged();
}

QString KernelSimulator::reset()
{
    QString message;
    if (d->reset(message))
        message = QStringLiteral("System reset; FAT disk and demo programs ready.");
    appendLog(message);
    emit stateChanged();
    return message;
}

void KernelSimulator::clearLogs()
{
    d->logs.clear();
    emit stateChanged();
}
