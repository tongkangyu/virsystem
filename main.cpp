#include <QGuiApplication>
#include <QQmlContext>
#include <QQmlApplicationEngine>
#include <QTextStream>

#include "src/core/apps/CalculatorEngine.h"
#include "src/core/disk/DiskScheduler.h"
#include "src/qt/KernelBridge.h"

// --smoke-test 在无人工界面的情况下验证关键教学场景和边界条件。

#include <limits>

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);

    if (app.arguments().contains(QStringLiteral("--smoke-test"))) {
        KernelSimulator simulator;
        QStringList failures;
        const auto check = [&failures](bool condition, const QString &message) {
            if (!condition)
                failures.append(message);
        };

        check(simulator.diskFree() > 90, QStringLiteral("disk should have free FAT data blocks"));
        check(simulator.directoryRows().size() >= 20, QStringLiteral("demo directory tree should be populated"));
        check(simulator.executeCommand(QStringLiteral("create \\tmp\\new.t hello"))
                  .contains(QStringLiteral("created"), Qt::CaseInsensitive),
              QStringLiteral("create command"));
        check(simulator.executeCommand(QStringLiteral("copy \\tmp\\new.t \\tmp\\cpy.t"))
                  .contains(QStringLiteral("Copied")),
              QStringLiteral("copy command"));
        check(simulator.executeCommand(QStringLiteral("type \\tmp\\cpy.t"))
                  .contains(QStringLiteral("hello")),
              QStringLiteral("type command"));
        check(simulator.executeCommand(QStringLiteral("mkdir \\new"))
                  .contains(QStringLiteral("created"), Qt::CaseInsensitive),
              QStringLiteral("mkdir command"));
        check(simulator.executeCommand(QStringLiteral("rmdir \\new"))
                  .contains(QStringLiteral("removed"), Qt::CaseInsensitive),
              QStringLiteral("rmdir command"));
        check(simulator.executeCommand(QStringLiteral("move \\tmp\\new.t \\usr"))
                  .contains(QStringLiteral("Moved"), Qt::CaseInsensitive),
              QStringLiteral("move command"));
        check(simulator.readFile(QStringLiteral("\\usr\\new.t")) == QStringLiteral("hello"),
              QStringLiteral("moved file content"));
        check(simulator.applicationRows().size() == 4, QStringLiteral("application registry"));

        simulator.setAutoArrival(false);
        check(simulator.executeCommand(QStringLiteral("run \\bin\\ioa.e"))
                  .contains(QStringLiteral("Process")),
              QStringLiteral("run command"));
        for (int i = 0; i < 32; ++i)
            simulator.step();

        bool exited = false;
        for (const QVariant &value : simulator.processRows()) {
            if (value.toMap().value(QStringLiteral("state")).toString() == QStringLiteral("Exited")) {
                exited = true;
                break;
            }
        }
        check(exited, QStringLiteral("process should reach exited state"));

        check(simulator.launchCalculator(QStringLiteral("(4 + 5) * 2"))
                  .contains(QStringLiteral("started"), Qt::CaseInsensitive),
              QStringLiteral("calculator launch"));
        for (int i = 0; i < 32; ++i)
            simulator.step();
        check(simulator.calculatorStatus() == QStringLiteral("Completed"), QStringLiteral("calculator completion"));
        check(simulator.calculatorResult() == QStringLiteral("18"), QStringLiteral("calculator result"));
        check(simulator.cpuBusyTicks() > 0 && simulator.cpuUtilization() > 0.0,
              QStringLiteral("CPU utilization accounting"));

        const CalculatorEngine calculator;
        check(calculator.evaluate(QStringLiteral("9223372036854775807")).success,
              QStringLiteral("calculator qint64 max"));
        check(!calculator.evaluate(QStringLiteral("9223372036854775807 + 1")).success,
              QStringLiteral("calculator overflow rejection"));
        check(calculator.evaluate(QStringLiteral("-9223372036854775808")).success
                  && calculator.evaluate(QStringLiteral("-9223372036854775808")).value
                         == std::numeric_limits<qint64>::min(),
              QStringLiteral("calculator qint64 min"));
        check(!calculator.evaluate(QStringLiteral("1 / 0")).success,
              QStringLiteral("calculator division by zero rejection"));
        check(calculator.evaluate(QStringLiteral("2 ^ 10")).success
                  && calculator.evaluate(QStringLiteral("2 ^ 10")).value == 1024,
              QStringLiteral("calculator integer power"));
        check(calculator.evaluate(QStringLiteral("2 ^ 3 ^ 2")).value == 512,
              QStringLiteral("calculator right-associative power"));
        check(!calculator.evaluate(QStringLiteral("2 ^ -1")).success,
              QStringLiteral("calculator negative exponent rejection"));
        check(!calculator.evaluate(QStringLiteral("2 ^ 63")).success,
              QStringLiteral("calculator power overflow rejection"));

        KernelSimulator pressureSimulator;
        pressureSimulator.setAutoArrival(false);
        check(pressureSimulator.launchStressTest().contains(QStringLiteral("6 long-running")),
              QStringLiteral("CPU pressure process creation"));
        for (int i = 0; i < 24; ++i)
            pressureSimulator.step();
        check(pressureSimulator.cpuUtilization() == 100.0,
              QStringLiteral("rolling CPU utilization rise"));
        check(pressureSimulator.stopStressTest().contains(QStringLiteral("Stopped 6")),
              QStringLiteral("CPU pressure stop"));
        for (int i = 0; i < 24; ++i)
            pressureSimulator.step();
        check(pressureSimulator.cpuUtilization() == 0.0,
              QStringLiteral("rolling CPU utilization fall"));

        check(simulator.executeCommand(QStringLiteral("create \\tmp\\ro.t protected")).contains(QStringLiteral("created"), Qt::CaseInsensitive),
              QStringLiteral("readonly fixture create"));
        check(simulator.executeCommand(QStringLiteral("readonly \\tmp\\ro.t on")).contains(QStringLiteral("updated"), Qt::CaseInsensitive),
              QStringLiteral("readonly enable"));
        check(simulator.executeCommand(QStringLiteral("delete \\tmp\\ro.t")).contains(QStringLiteral("read-only"), Qt::CaseInsensitive),
              QStringLiteral("readonly delete rejection"));
        check(simulator.executeCommand(QStringLiteral("readonly \\tmp\\ro.t off")).contains(QStringLiteral("updated"), Qt::CaseInsensitive),
              QStringLiteral("readonly disable"));
        check(simulator.executeCommand(QStringLiteral("delete \\tmp\\ro.t")).contains(QStringLiteral("Deleted")),
              QStringLiteral("readonly fixture cleanup"));

        KernelSimulator killSimulator;
        killSimulator.setAutoArrival(false);
        check(killSimulator.executeCommand(QStringLiteral("run \\bin\\ioa.e")).contains(QStringLiteral("Process")),
              QStringLiteral("kill fixture run"));
        killSimulator.step();
        check(killSimulator.memoryUsed() > 0, QStringLiteral("kill fixture should allocate memory"));
        check(killSimulator.executeCommand(QStringLiteral("kill p1")).contains(QStringLiteral("killed"), Qt::CaseInsensitive),
              QStringLiteral("kill command accepts lowercase process prefix"));
        check(killSimulator.memoryUsed() == 0, QStringLiteral("kill command should release resident memory"));
        bool killedDeviceReleased = true;
        for (const QVariant &value : killSimulator.deviceRows()) {
            if (value.toMap().value(QStringLiteral("pid")).toInt() == 1) {
                killedDeviceReleased = false;
                break;
            }
        }
        check(killedDeviceReleased, QStringLiteral("kill command should release occupied device"));
        check(killSimulator.executeCommand(QStringLiteral("kill Pbad")) == QStringLiteral("Usage: kill P<number>"),
              QStringLiteral("kill command rejects malformed PID"));

        KernelSimulator scriptSimulator;
        scriptSimulator.setAutoArrival(false);
        scriptSimulator.setQuantum(1);
        check(scriptSimulator.executeCommand(QStringLiteral("create \\tmp\\scr.e create \\tmp\\c.t hello; copy \\tmp\\c.t \\usr; run \\sys\\end.e; end"))
                  .contains(QStringLiteral("created"), Qt::CaseInsensitive),
              QStringLiteral("script fixture create"));
        check(scriptSimulator.executeCommand(QStringLiteral("run \\tmp\\scr.e")).contains(QStringLiteral("Process")),
              QStringLiteral("script fixture run"));
        for (int i = 0; i < 12; ++i)
            scriptSimulator.step();
        check(scriptSimulator.readFile(QStringLiteral("\\usr\\c.t")) == QStringLiteral("hello"),
              QStringLiteral("script file commands"));

        check(scriptSimulator.executeCommand(QStringLiteral("create \\tmp\\ops.e x=3 x+=5 x*=2 x/=4 x-=1 print sleep2 yield end"))
                  .contains(QStringLiteral("created"), Qt::CaseInsensitive),
              QStringLiteral("extended CPU instruction fixture create"));
        check(scriptSimulator.executeCommand(QStringLiteral("run \\tmp\\ops.e")).contains(QStringLiteral("Process")),
              QStringLiteral("extended CPU instruction fixture run"));
        for (int i = 0; i < 16; ++i)
            scriptSimulator.step();
        bool arithmeticProgramCompleted = false;
        for (const QVariant &value : scriptSimulator.processRows()) {
            const QVariantMap row = value.toMap();
            if (row.value(QStringLiteral("program")).toString() == QStringLiteral("\\tmp\\ops.e")
                && row.value(QStringLiteral("state")).toString() == QStringLiteral("Exited")
                && row.value(QStringLiteral("x")).toInt() == 3) {
                arithmeticProgramCompleted = true;
                break;
            }
        }
        check(arithmeticProgramCompleted, QStringLiteral("extended CPU arithmetic and sleep completion"));
        check(scriptSimulator.logs().join('\n').contains(QStringLiteral("sleep completed")),
              QStringLiteral("sleep instruction should awaken process"));

        check(scriptSimulator.executeCommand(QStringLiteral("create \\tmp\\fmt.e format; end")).contains(QStringLiteral("created"), Qt::CaseInsensitive),
              QStringLiteral("format rejection fixture create"));
        check(scriptSimulator.executeCommand(QStringLiteral("run \\tmp\\fmt.e")).contains(QStringLiteral("Process")),
              QStringLiteral("format rejection fixture run"));
        for (int i = 0; i < 4; ++i)
            scriptSimulator.step();
        check(scriptSimulator.readFile(QStringLiteral("\\usr\\c.t")) == QStringLiteral("hello"),
              QStringLiteral("script format must not reset file system"));
        check(scriptSimulator.logs().join('\n').contains(QStringLiteral("format is not allowed")),
              QStringLiteral("script format rejection log"));

        KernelSimulator scriptKillSimulator;
        scriptKillSimulator.setAutoArrival(false);
        scriptKillSimulator.setQuantum(1);
        check(scriptKillSimulator.executeCommand(QStringLiteral("create \\tmp\\k.e kill P2; end")).contains(QStringLiteral("created"), Qt::CaseInsensitive),
              QStringLiteral("script kill fixture create"));
        check(scriptKillSimulator.executeCommand(QStringLiteral("create \\tmp\\t.e x++ x++ x++ end")).contains(QStringLiteral("created"), Qt::CaseInsensitive),
              QStringLiteral("script kill target create"));
        check(scriptKillSimulator.executeCommand(QStringLiteral("run \\tmp\\k.e")).contains(QStringLiteral("Process")),
              QStringLiteral("script kill fixture run"));
        check(scriptKillSimulator.executeCommand(QStringLiteral("run \\tmp\\t.e")).contains(QStringLiteral("Process")),
              QStringLiteral("script kill target run"));
        scriptKillSimulator.step();
        bool targetKilledByScript = false;
        for (const QVariant &value : scriptKillSimulator.processRows()) {
            const QVariantMap row = value.toMap();
            if (row.value(QStringLiteral("pid")).toInt() == 2
                && row.value(QStringLiteral("state")).toString() == QStringLiteral("Exited")) {
                targetKilledByScript = true;
                break;
            }
        }
        check(targetKilledByScript, QStringLiteral("script kill command"));


        const QString longProgram = QStringList(60, QStringLiteral("x++")).join(' ') + QStringLiteral(" end");
        for (int index = 0; index < 16; ++index) {
            const QString path = QStringLiteral("\\usr\\p%1.e").arg(index);
            check(simulator.executeCommand(QStringLiteral("create %1 %2").arg(path, longProgram)).contains(QStringLiteral("created"), Qt::CaseInsensitive),
                  QStringLiteral("swap fixture create %1").arg(index));
            check(simulator.executeCommand(QStringLiteral("run %1").arg(path)).contains(QStringLiteral("Process")),
                  QStringLiteral("swap fixture run %1").arg(index));
        }
        check(simulator.swapUsed() == 8, QStringLiteral("all swap slots should be used after 16 long processes"));
        check(simulator.executeCommand(QStringLiteral("run \\usr\\p0.e")) == QStringLiteral("PCB area is full."),
              QStringLiteral("seventeenth active process should be rejected by PCB limit"));
        int swappedPid = -1;
        for (const QVariant &value : simulator.processRows()) {
            const QVariantMap row = value.toMap();
            if (!row.value(QStringLiteral("resident")).toBool() && row.value(QStringLiteral("swapSlot")).toInt() >= 0) {
                swappedPid = row.value(QStringLiteral("pid")).toInt();
                break;
            }
        }
        check(swappedPid >= 0, QStringLiteral("swapped process should be visible"));
        bool swapBlocksVisible = false;
        for (const QVariant &value : simulator.diskRows()) {
            const QVariantMap row = value.toMap();
            if (row.value(QStringLiteral("status")).toString() == QStringLiteral("swap-used")) {
                swapBlocksVisible = true;
                break;
            }
        }
        check(swapBlocksVisible, QStringLiteral("swapped process should occupy disk swap blocks"));
        const int swapCountBeforeTerminate = simulator.swapUsed();
        if (swappedPid >= 0)
            check(simulator.executeCommand(QStringLiteral("kill P%1").arg(swappedPid)).contains(QStringLiteral("killed"), Qt::CaseInsensitive),
                  QStringLiteral("kill command terminates swapped process"));
        check(simulator.swapUsed() == swapCountBeforeTerminate - 1,
              QStringLiteral("kill command should release swapped slot"));

        const QVector<DiskRequest> smallRequests = {{0, 110}, {1, 120}};
        const DiskScheduleResult smallSchedule = DiskScheduler::run(DiskAlgorithm::FCFS, smallRequests, 100, true);
        check(smallSchedule.totalMovement == 20, QStringLiteral("disk movement fixture"));
        check(smallSchedule.averageWait == 15.0, QStringLiteral("disk average wait"));

        check(simulator.runDiskSchedule(QStringLiteral("FCFS")) == QStringLiteral("FCFS"),
              QStringLiteral("FCFS disk schedule"));
        check(simulator.diskComparisonRows().size() == 4,
              QStringLiteral("four-algorithm disk comparison"));
        check(simulator.diskScheduleRows().size() == DiskScheduler::DemoRequestCount,
              QStringLiteral("disk schedule request count"));
        check(simulator.diskTotalMovement() > 0, QStringLiteral("disk schedule movement"));
        KernelSimulator fileSimulator;
        const int freeBeforeLargeFile = fileSimulator.diskFree();
        check(fileSimulator.writeLargeDiskTestFile().contains(QStringLiteral("created"), Qt::CaseInsensitive),
              QStringLiteral("large disk test file write"));
        check(fileSimulator.diskFree() == freeBeforeLargeFile - 64,
              QStringLiteral("large disk test file allocation"));
        check(fileSimulator.deleteLargeDiskTestFile().contains(QStringLiteral("Deleted")),
              QStringLiteral("large disk test file delete"));
        check(fileSimulator.diskFree() == freeBeforeLargeFile,
              QStringLiteral("large disk test file block recovery"));
        check(simulator.runDiskSchedule(QStringLiteral("C-SCAN")) == QStringLiteral("C-SCAN"),
              QStringLiteral("C-SCAN disk schedule"));
        check(simulator.diskTrajectoryRows().size() > DiskScheduler::DemoRequestCount,
              QStringLiteral("C-SCAN trajectory"));

        QTextStream output(stdout);
        if (failures.isEmpty()) {
            output << "SMOKE TEST PASS\n";
            return 0;
        }
        output << "SMOKE TEST FAIL\n";
        for (const QString &failure : failures)
            output << "- " << failure << '\n';
        return 1;
    }

    KernelBridge kernel;

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("kernel", &kernel);
    QObject::connect(
        &engine,
        &QQmlApplicationEngine::objectCreationFailed,
        &app,
        []() { QCoreApplication::exit(-1); },
        Qt::QueuedConnection);
    engine.loadFromModule("virsystem", "Main");

    return QGuiApplication::exec();
}
