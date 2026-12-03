#include <QGuiApplication>
#include <QQmlContext>
#include <QQmlApplicationEngine>
#include <QTextStream>
#include <QFile>
#include <QDir>
#include <QTemporaryDir>

#include "core/apps/CalculatorEngine.h"
#include "core/disk/DiskScheduler.h"
#include "core/cpu/CPU.h"
#include "core/cpu/InstructionCodec.h"
#include "core/memory/MemoryManager.h"
#include "qt/KernelBridge.h"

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

        KernelSimulator lab;
        lab.setAutoArrival(false);
        const auto countKind = [&lab](const QString &kind) {
            int count = 0;
            for (const auto &row : lab.directoryRows())
                count += row.toMap().value(QStringLiteral("kind")).toString() == kind;
            return count;
        };
        check(countKind(QStringLiteral("DIR")) == 7 && countKind(QStringLiteral("EXE")) == 14
                  && countKind(QStringLiteral("FILE")) == 8,
              QStringLiteral("six subdirectories and twenty-two seeded files"));
        check(lab.readFile(QStringLiteral("\\usr\\lab\\ax.e")) == QStringLiteral("x=3\nx++\nx--\nend")
                  && lab.readFile(QStringLiteral("\\usr\\lab\\io.e")) == QStringLiteral("!A3\nx++\nend")
                  && lab.readFile(QStringLiteral("\\usr\\lab\\rr.e")) == QStringLiteral("x=1\nx++\nx++\nx++\nx++\nx++\nx++\nend")
                  && lab.readFile(QStringLiteral("\\usr\\lab\\how.t")).startsWith(QStringLiteral("实验六单步演示")),
              QStringLiteral("manual lab executables and UTF-8 instructions are seeded"));
        check(lab.quantum() == 6, QStringLiteral("default RR quantum of six"));
        lab.step();
        check(lab.currentProcessId() == 0 && lab.activeProcessCount() == 0 && lab.memoryUsed() == 0
                  && lab.currentInstruction() == QStringLiteral("idle") && lab.cpuBusyTicks() == 0
                  && lab.lastExecution().value(QStringLiteral("pid")).toInt() == 0
                  && lab.lastExecution().value(QStringLiteral("time")).toInt() == 1,
              QStringLiteral("resident idle P0 is dispatched without occupying a user PCB or user memory"));
        check(lab.executeCommand(QStringLiteral("rmdir \\bin")).contains(QStringLiteral("not empty")),
              QStringLiteral("rmdir rejects nonempty directory"));
        check(lab.executeCommand(QStringLiteral("create \\tmp\\bad.e x=100 end")).contains(QStringLiteral("Invalid instruction"))
                  && lab.executeCommand(QStringLiteral("create \\tmp\\bad.e x++")).contains(QStringLiteral("finish with end")),
              QStringLiteral("reject invalid executable input"));
        const QString boundarySource = QStringList(63, QStringLiteral("x++")).join(' ');
        check(lab.executeCommand(QStringLiteral("create \\tmp\\a64.e %1 end").arg(boundarySource)).contains(QStringLiteral("created"))
                  && lab.executeCommand(QStringLiteral("create \\tmp\\a65.e %1 x-- end").arg(boundarySource)).contains(QStringLiteral("created")),
              QStringLiteral("create FAT block boundary fixtures"));
        const auto directoryEntry = [&lab](const QString &path) {
            for (const auto &row : lab.directoryRows())
                if (row.toMap().value(QStringLiteral("path")).toString() == path)
                    return row.toMap();
            return QVariantMap();
        };
        const auto at64 = directoryEntry(QStringLiteral("\\tmp\\a64.e"));
        const auto at65 = directoryEntry(QStringLiteral("\\tmp\\a65.e"));
        check(at64.value(QStringLiteral("size")).toInt() == 64 && at64.value(QStringLiteral("blocks")).toInt() == 1
                  && at65.value(QStringLiteral("size")).toInt() == 65 && at65.value(QStringLiteral("blocks")).toInt() == 2,
              QStringLiteral("64 instructions use one block; 65 use two"));
        check(lab.executeCommand(QStringLiteral("copy \\tmp\\a65.e \\tmp\\cpy.e")).contains(QStringLiteral("Copied"))
                  && lab.readFile(QStringLiteral("\\tmp\\cpy.e")) == lab.readFile(QStringLiteral("\\tmp\\a65.e")),
              QStringLiteral("copy and disassemble executable"));
        check(lab.executeCommand(QStringLiteral("create \\tmp\\up.E x=8; x++; end")).startsWith(QStringLiteral("File created"))
                  && lab.executeCommand(QStringLiteral("type \\tmp\\up.E")).endsWith(QStringLiteral("x=8\nx++\nend"))
                  && directoryEntry(QStringLiteral("\\tmp\\up.e")).value(QStringLiteral("kind")) == QStringLiteral("EXE")
                  && lab.executeCommand(QStringLiteral("copy \\tmp\\up.E \\tmp\\low.e")).startsWith(QStringLiteral("Copied"))
                  && lab.readFile(QStringLiteral("\\tmp\\low.e")) == lab.readFile(QStringLiteral("\\tmp\\up.E")),
              QStringLiteral("uppercase executable extension works for type, classification and copy"));
        check(lab.executeCommand(QStringLiteral("create \\tmp\\dup first")).startsWith(QStringLiteral("File created")),
              QStringLiteral("create trailing-dot fixture"));
        const auto beforeTailDot = lab.directoryRows();
        const auto fatBeforeTailDot = lab.fatRows();
        check(!lab.executeCommand(QStringLiteral("create \\tmp\\dup. second")).startsWith(QStringLiteral("File created"))
                  && !lab.executeCommand(QStringLiteral("mkdir \\tmp\\dir.")).startsWith(QStringLiteral("Directory created"))
                  && !lab.executeCommand(QStringLiteral("copy \\tmp\\dup \\tmp\\cpy.")).startsWith(QStringLiteral("Copied"))
                  && !lab.executeCommand(QStringLiteral("move \\tmp\\dup \\tmp\\ren.")).startsWith(QStringLiteral("Moved"))
                  && lab.directoryRows() == beforeTailDot && lab.fatRows() == fatBeforeTailDot
                  && lab.readFile(QStringLiteral("\\tmp\\dup")) == QStringLiteral("first"),
              QStringLiteral("reject trailing-dot names without changing directory or FAT"));
        // 还原两组新增文件，后续仍可用单一文件填满 FAT 数据区。
        lab.executeCommand(QStringLiteral("delete \\tmp\\up.E"));
        lab.executeCommand(QStringLiteral("delete \\tmp\\low.e"));
        lab.executeCommand(QStringLiteral("delete \\tmp\\dup"));
        QFile disk(QStringLiteral("disk.img"));
        if (disk.open(QIODevice::ReadOnly)) {
            const auto bytes = disk.readAll();
            const auto ini = directoryEntry(QStringLiteral("\\bin\\ini.e"));
            const int firstBlock = ini.value(QStringLiteral("start")).toInt();
            const QByteArray expected{QByteArray::fromHex("0601680200")};
            check(bytes.size() == 16384 && bytes.mid(2 * 64, 3) == "bin", QStringLiteral("image size and root directory at block 2"));
            check(ini.value(QStringLiteral("size")).toInt() == 5 && bytes.mid(firstBlock * 64, 5) == expected,
                  QStringLiteral("actual bytes in the disk image are opcodes, not source text"));
            const auto fatRows = lab.fatRows();
            bool mapped = bytes.size() == 16384 && fatRows.size() == os::BlockCount;
            for (int i = 0; mapped && i < os::BlockCount; ++i) {
                const int offset = os::FatBlocks[i / os::BlockSize] * os::BlockSize + i % os::BlockSize;
                mapped = static_cast<quint8>(bytes.at(offset)) == fatRows[i].toMap().value(QStringLiteral("value")).toInt();
            }
            check(mapped, QStringLiteral("all 256 FAT entries stored across blocks 0, 1, 3, 4"));
            disk.close();
        } else {
            check(false, QStringLiteral("open generated disk image"));
        }

        // 新增子项后即使父目录被重写，目录项的长度字段仍应是保留的 0。
        const auto metadataFixture = lab.executeCommand(QStringLiteral("mkdir \\tmp\\md"));
        const auto childFixture = lab.executeCommand(QStringLiteral("create \\tmp\\md\\a abc"));
        const auto parentRewrite = lab.executeCommand(QStringLiteral("create \\tmp\\tag test"));
        check(metadataFixture.startsWith(QStringLiteral("Directory created"))
                  && childFixture.startsWith(QStringLiteral("File created"))
                  && parentRewrite.startsWith(QStringLiteral("File created")),
              QStringLiteral("create on-disk directory metadata fixtures"));
        const int tmpBlock = directoryEntry(QStringLiteral("\\tmp")).value(QStringLiteral("start")).toInt();
        const int mdBlock = directoryEntry(QStringLiteral("\\tmp\\md")).value(QStringLiteral("start")).toInt();
        bool stableDirectoryLength = false;
        bool actualFileLength = false;
        if (disk.open(QIODevice::ReadOnly)) {
            const QByteArray data = disk.readAll();
            const QByteArray dirData = data.mid(tmpBlock * os::BlockSize, os::BlockSize);
            for (int i = 0; i + 8 <= dirData.size(); i += 8) {
                if (dirData.mid(i, 3) == QByteArray("md\0", 3)) {
                    stableDirectoryLength = dirData.mid(i + 6, 2) == QByteArray(2, '\0');
                    break;
                }
            }
            const QByteArray fileData = data.mid(mdBlock * os::BlockSize, 8);
            actualFileLength = fileData.size() == 8 && fileData.at(6) == '\x03' && fileData.at(7) == '\0';
            disk.close();
        }
        check(stableDirectoryLength && actualFileLength
                  && lab.listDirectory(QStringLiteral("\\tmp\\md")).size() == 1,
              QStringLiteral("directory length stays zero while file length and directory contents stay accurate"));
        lab.executeCommand(QStringLiteral("delete \\tmp\\md\\a"));
        lab.executeCommand(QStringLiteral("rmdir \\tmp\\md"));
        lab.executeCommand(QStringLiteral("delete \\tmp\\tag"));

        const auto freeBlocks = lab.diskFree();
        check(lab.executeCommand(QStringLiteral("create \\tmp\\ful.t %1").arg(QString(freeBlocks * 64, 'a'))).contains(QStringLiteral("created"))
                  && lab.diskFree() == 0 && lab.readFile(QStringLiteral("\\tmp\\ful.t")).size() == freeBlocks * 64
                  && directoryEntry(QStringLiteral("\\tmp\\ful.t")).value(QStringLiteral("blocks")).toInt() == freeBlocks,
              QStringLiteral("entire FAT data area including blocks 254 and 255 can be chained"));
        check(lab.executeCommand(QStringLiteral("delete \\tmp\\ful.t")).contains(QStringLiteral("Deleted"))
                  && lab.diskFree() == freeBlocks,
              QStringLiteral("full FAT chain is returned on deletion"));

        MemoryManager memory;
        int base = -1;
        check(memory.load(QByteArray::fromHex("010200"), 1, base) && base == 0
                  && memory.fetch(1, base, 1) == isa::Decrement && !memory.fetch(2, base, 1)
                  && !memory.fetch(1, base, 3) && !memory.fetch(1, base, -1),
              QStringLiteral("real memory contents and process isolation"));
        memory.release(1);
        check(memory.stats().largestFree == 512 && !memory.fetch(1, base, 0),
              QStringLiteral("memory release, coalescing and stale access rejection"));

        KernelSimulator rr;
        rr.setAutoArrival(false);
        rr.executeCommand(QStringLiteral("create \\tmp\\rr1.e x=30 x++ x++ x++ x++ x++ x++ end"));
        rr.executeCommand(QStringLiteral("create \\tmp\\rr2.e x=80 end"));
        rr.executeCommand(QStringLiteral("run \\tmp\\rr1.e"));
        rr.executeCommand(QStringLiteral("run \\tmp\\rr2.e"));
        check(rr.readyPids() == QStringList({QStringLiteral("P1"), QStringLiteral("P2")}),
              QStringLiteral("ready queue exposes FIFO order"));
        for (int i = 0; i < 6; ++i)
            rr.step();
        check(rr.lastInterrupts() == CPU::TimeSlice && rr.currentProcessId() == 2 && rr.currentPc() == 0,
              QStringLiteral("PSW time slice and dispatch after exactly six instructions"));
        check(rr.lastExecution().value(QStringLiteral("pid")).toInt() == 1
                  && rr.lastExecution().value(QStringLiteral("pc")).toInt() == 6
                  && rr.lastExecution().value(QStringLiteral("x")).toInt() == 35,
              QStringLiteral("last execution belongs to P1 rather than newly dispatched P2"));
        rr.step();
        rr.step();
        check(rr.lastInterrupts() == CPU::ProgramEnd && rr.currentProcessId() == 1 && rr.currentPc() == 6 && rr.currentX() == 35,
              QStringLiteral("PSW program exit and restoration of PC/AX"));
        rr.step();
        rr.step();
        check(rr.memoryUsed() == 0 && rr.logs().join('\n').contains(QStringLiteral("x=36")),
              QStringLiteral("finished process result and memory recovery"));

        KernelSimulator adjustableRr;
        adjustableRr.setAutoArrival(false);
        adjustableRr.setQuantum(0);
        check(adjustableRr.quantum() == 1, QStringLiteral("RR quantum clamps to one tick"));
        adjustableRr.executeCommand(QStringLiteral("create \\tmp\\rr.e %1 end")
                                        .arg(QStringList(33, QStringLiteral("x++")).join(' ')));
        adjustableRr.executeCommand(QStringLiteral("run \\tmp\\rr.e"));
        adjustableRr.executeCommand(QStringLiteral("run \\tmp\\rr.e"));
        adjustableRr.step();
        check(adjustableRr.lastInterrupts() == CPU::TimeSlice && adjustableRr.currentProcessId() == 2
                  && adjustableRr.quantumRemaining() == 1,
              QStringLiteral("one tick raises a PSW time slice interrupt and dispatches the next process"));
        adjustableRr.setQuantum(33);
        check(adjustableRr.quantum() == 32 && adjustableRr.quantumRemaining() == 1,
              QStringLiteral("RR quantum clamps to 32 without changing the active slice"));
        adjustableRr.step();
        check(adjustableRr.lastInterrupts() == CPU::TimeSlice && adjustableRr.currentProcessId() == 1
                  && adjustableRr.quantumRemaining() == 32 && adjustableRr.currentPc() == 1,
              QStringLiteral("next dispatch applies the new quantum and restores the saved PC"));
        for (int i = 0; i < 31; ++i)
            adjustableRr.step();
        check(adjustableRr.lastInterrupts() == 0 && adjustableRr.currentProcessId() == 1
                  && adjustableRr.quantumRemaining() == 1,
              QStringLiteral("no preemption before the 32-tick slice ends"));
        adjustableRr.step();
        check(adjustableRr.lastInterrupts() == CPU::TimeSlice && adjustableRr.currentProcessId() == 2,
              QStringLiteral("preempt on exactly the 32nd tick"));
        adjustableRr.reset();
        check(adjustableRr.quantum() == 6, QStringLiteral("reset restores the default quantum"));

        KernelSimulator io;
        io.setAutoArrival(false);
        io.executeCommand(QStringLiteral("create \\tmp\\io.e !A3 x++ end"));
        for (int i = 0; i < 3; ++i)
            io.executeCommand(QStringLiteral("run \\tmp\\io.e"));
        for (int i = 0; i < 3; ++i)
            io.step();
        check(io.blockedPids().size() == 3 && io.blockedPids().first() == QStringLiteral("P1 (2 tick)")
                  && io.deviceRows().first().toMap().value(QStringLiteral("waiting")).toString().contains(QStringLiteral("P3")),
              QStringLiteral("two A slots occupied and third process queued"));
        io.step();
        check((io.lastInterrupts() & CPU::IoComplete) != 0 && io.currentX() == 1 && io.currentPc() == 2
                  && io.deviceRows().first().toMap().value(QStringLiteral("pid")).toInt() == 3
                  && io.blockedPids().join(' ').contains(QStringLiteral("P3")),
              QStringLiteral("PSW I/O wakeup before fetch and waiter remains blocked while using device"));

        KernelSimulator sixth;
        sixth.setAutoArrival(false);
        check(sixth.executeCommand(QStringLiteral("create \\tmp\\six.e x=2 x++ x++ x++ x++ !A1 end"))
                  .startsWith(QStringLiteral("File created")), QStringLiteral("create sixth-instruction fixture"));
        sixth.executeCommand(QStringLiteral("run \\tmp\\six.e"));
        for (int i = 0; i < 6; ++i)
            sixth.step();
        check(sixth.lastInterrupts() == CPU::TimeSlice && sixth.currentProcessId() == 0
                  && sixth.blockedPids().size() == 1 && sixth.readyPids().isEmpty()
                  && sixth.lastExecution().value(QStringLiteral("instruction")) == QStringLiteral("!A1")
                  && sixth.lastExecution().value(QStringLiteral("x")).toInt() == 6,
              QStringLiteral("I/O on sixth instruction acknowledges time slice without requeuing blocked PID"));
        sixth.step();
        check(sixth.lastInterrupts() == (CPU::IoComplete | CPU::ProgramEnd) && sixth.currentProcessId() == 0
                  && sixth.activeProcessCount() == 0 && sixth.memoryUsed() == 0
                  && sixth.lastExecution().value(QStringLiteral("instruction")) == QStringLiteral("end")
                  && sixth.lastExecution().value(QStringLiteral("x")).toInt() == 6,
              QStringLiteral("I/O wakeup and end keep exit instruction and final x visible"));
        sixth.executeCommand(QStringLiteral("create \\tmp\\end.e x=2 x++ x++ x++ x++ end"));
        sixth.executeCommand(QStringLiteral("run \\tmp\\end.e"));
        sixth.executeCommand(QStringLiteral("run \\sys\\end.e"));
        for (int i = 0; i < 6; ++i)
            sixth.step();
        check(sixth.lastInterrupts() == (CPU::ProgramEnd | CPU::TimeSlice) && sixth.currentProcessId() == 3
                  && sixth.readyPids().isEmpty() && sixth.activeProcessCount() == 1
                  && sixth.lastExecution().value(QStringLiteral("instruction")) == QStringLiteral("end"),
              QStringLiteral("end on sixth instruction publishes both interrupts without preempting next PID"));
        sixth.step();
        check(sixth.lastInterrupts() == 0 && sixth.currentProcessId() == 3,
              QStringLiteral("simultaneous interrupt bits are cleared before the next fetch"));

        // 用同名目录模拟磁盘写入失败，不改动自检工作目录以外的用户文件。
        QTemporaryDir diskFaultDir;
        const QString savedCwd = QDir::currentPath();
        if (diskFaultDir.isValid() && QDir::setCurrent(diskFaultDir.path())) {
            KernelSimulator diskFault;
            diskFault.setAutoArrival(false);
            check(diskFault.executeCommand(QStringLiteral("mkdir \\tmp\\emp")).startsWith(QStringLiteral("Directory created")),
                  QStringLiteral("create empty directory for failed rmdir"));
            diskFault.executeCommand(QStringLiteral("run \\bin\\ini.e"));
            diskFault.step();
            const auto originalRows = diskFault.directoryRows();
            const auto originalFat = diskFault.fatRows();
            const auto originalDisk = diskFault.diskRows();
            check(QFile::rename(QStringLiteral("disk.img"), QStringLiteral("original.img")) && QDir().mkdir(QStringLiteral("disk.img")),
                  QStringLiteral("install disk write fault fixture"));
            const auto writeFailed = [](const QString &result) { return result.startsWith(QStringLiteral("Disk image write failed")); };
            check(writeFailed(diskFault.executeCommand(QStringLiteral("create \\tmp\\new.t hello")))
                      && writeFailed(diskFault.executeCommand(QStringLiteral("mkdir \\tmp\\new")))
                      && writeFailed(diskFault.executeCommand(QStringLiteral("copy \\bin\\ini.e \\tmp\\cpy.e")))
                      && writeFailed(diskFault.executeCommand(QStringLiteral("move \\bin\\ini.e \\tmp\\ini.e")))
                      && writeFailed(diskFault.executeCommand(QStringLiteral("rmdir \\tmp\\emp")))
                      && writeFailed(diskFault.executeCommand(QStringLiteral("delete \\bin\\ini.e")))
                      && writeFailed(diskFault.executeCommand(QStringLiteral("readonly \\bin\\ini.e on")))
                      && writeFailed(diskFault.executeCommand(QStringLiteral("format"))),
                  QStringLiteral("mutating commands and format report actual disk failure"));
            check(diskFault.directoryRows() == originalRows && diskFault.fatRows() == originalFat
                      && diskFault.diskRows() == originalDisk && diskFault.systemTime() == 1
                      && diskFault.activeProcessCount() == 1 && diskFault.readFile(QStringLiteral("\\bin\\ini.e")).startsWith(QStringLiteral("x=3")),
                  QStringLiteral("failed writes and format preserve directory, FAT, data and live process"));
            check(QDir().rmdir(QStringLiteral("disk.img"))
                      && diskFault.executeCommand(QStringLiteral("create \\tmp\\new.t hello")).startsWith(QStringLiteral("File created"))
                      && diskFault.readFile(QStringLiteral("\\tmp\\new.t")) == QStringLiteral("hello")
                      && QFile(QStringLiteral("disk.img")).size() == 16384,
                  QStringLiteral("writing recovers after removing the failure condition"));
            check(QDir::setCurrent(savedCwd), QStringLiteral("restore test working directory"));
        } else {
            check(false, QStringLiteral("open temporary directory for disk fault checks"));
        }

        KernelSimulator pcbPool;
        pcbPool.setAutoArrival(false);
        for (int i = 0; i < 10; ++i)
            check(pcbPool.executeCommand(QStringLiteral("run \\sys\\end.e")).contains(QStringLiteral("entered")),
                  QStringLiteral("allocate PCB slot %1").arg(i));
        check(pcbPool.activeProcessCount() == 10
                  && pcbPool.executeCommand(QStringLiteral("run \\sys\\end.e")) == QStringLiteral("PCB area is full."),
              QStringLiteral("no eleventh active PCB"));
        pcbPool.terminateProcess(1);
        check(pcbPool.executeCommand(QStringLiteral("run \\sys\\end.e")).contains(QStringLiteral("P11"))
                  && pcbPool.activeProcessCount() == 10 && !pcbPool.readyPids().contains(QStringLiteral("P1")),
              QStringLiteral("recycle fixed PCB and remove dead queue entry"));

        KernelSimulator admission;
        admission.setAutoArrival(false);
        const auto longSource = QStringList(299, QStringLiteral("x++")).join(' ');
        admission.executeCommand(QStringLiteral("create \\tmp\\lng.e %1 end").arg(longSource));
        admission.executeCommand(QStringLiteral("run \\tmp\\lng.e"));
        check(admission.executeCommand(QStringLiteral("run \\tmp\\lng.e")).contains(QStringLiteral("queued"))
                  && admission.memoryWaiters().size() == 1 && admission.activeProcessCount() == 1,
              QStringLiteral("insufficient memory queues a program without taking a PCB"));
        admission.terminateProcess(1);
        admission.step();
        check(admission.memoryWaiters().isEmpty() && admission.currentProcessId() == 2 && admission.memoryUsed() == 300,
              QStringLiteral("queued program loads after memory is released"));

        const QVector<DiskRequest> smallRequests = {{0, 110}, {1, 120}};
        const DiskScheduleResult smallSchedule = DiskScheduler::run(DiskAlgorithm::FCFS, smallRequests, 100, true);
        check(smallSchedule.totalMovement == 20, QStringLiteral("disk movement fixture"));
        check(smallSchedule.averageWait == 15.0, QStringLiteral("disk average wait"));

        const QVector<DiskRequest> scanRequests = {{0, 115}, {1, 120}, {2, 80}};
        const DiskScheduleResult scanSchedule = DiskScheduler::run(DiskAlgorithm::SCAN, scanRequests, 100, true);
        const DiskScheduleResult cscanSchedule = DiskScheduler::run(DiskAlgorithm::CSCAN, scanRequests, 100, true);
        check(scanSchedule.trajectory == QVector<int>({100, 115, 120, 1499, 80})
                  && scanSchedule.totalMovement == 2818 && scanSchedule.wraps == 0,
              QStringLiteral("SCAN inserts the turn after the first group"));
        check(cscanSchedule.trajectory == QVector<int>({100, 115, 120, 1499, 0, 80})
                  && cscanSchedule.totalMovement == 2978 && cscanSchedule.wraps == 1,
              QStringLiteral("C-SCAN inserts the wrap after the first group"));
        const QVector<DiskRequest> emptyRequests;
        const DiskScheduleResult emptyScan = DiskScheduler::run(DiskAlgorithm::SCAN, emptyRequests, 100, true);
        const DiskScheduleResult emptyCscan = DiskScheduler::run(DiskAlgorithm::CSCAN, emptyRequests, 100, true);
        check(emptyScan.trajectory == QVector<int>({100}) && emptyScan.totalMovement == 0
                  && emptyScan.wraps == 0 && emptyCscan.trajectory == QVector<int>({100})
                  && emptyCscan.totalMovement == 0 && emptyCscan.wraps == 0,
              QStringLiteral("empty disk requests keep only the initial head"));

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
