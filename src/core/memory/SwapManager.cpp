#include "SwapManager.h"

// 交换槽直接映射到共享 disk.img 的物理块，不再维护独立 swap.img。

#include <algorithm>

SwapManager::SwapManager(DiskImage &diskImage)
    : disk(diskImage)
{
    reset();
}

void SwapManager::reset()
{
    swapSlots.clear();
    swapSlots.resize(SlotCount);
    // 清零整个 Swap 分区，避免重置后图形视图仍显示旧槽位内容。
    for (int slot = 0; slot < SlotCount; ++slot)
        clearSlot(slot);
    disk.sync();
}

bool SwapManager::store(const os::ProcessControlBlock &process, int &slot)
{
    for (int index = 0; index < static_cast<int>(swapSlots.size()); ++index) {
        if (swapSlots.at(index).snapshot.has_value())
            continue;
        swapSlots[index].snapshot = process;
        slot = index;
        writeSlot(index, process);
        disk.sync();
        return true;
    }
    return false;
}

bool SwapManager::restore(int slot, os::ProcessControlBlock &process)
{
    if (slot < 0 || slot >= static_cast<int>(swapSlots.size()) || !swapSlots.at(slot).snapshot.has_value())
        return false;
    process = *swapSlots.at(slot).snapshot;
    release(slot);
    return true;
}

void SwapManager::release(int slot)
{
    if (slot < 0 || slot >= static_cast<int>(swapSlots.size()))
        return;
    swapSlots[slot].snapshot.reset();
    clearSlot(slot);
    disk.sync();
}

int SwapManager::used() const
{
    int count = 0;
    for (const Slot &slot : swapSlots) {
        if (slot.snapshot.has_value())
            ++count;
    }
    return count;
}

int SwapManager::free() const
{
    return static_cast<int>(swapSlots.size()) - used();
}

QVariantList SwapManager::rows() const
{
    QVariantList result;
    for (int index = 0; index < static_cast<int>(swapSlots.size()); ++index) {
        QVariantMap row;
        row[QStringLiteral("slot")] = index;
        row[QStringLiteral("used")] = swapSlots.at(index).snapshot.has_value();
        row[QStringLiteral("pid")] = swapSlots.at(index).snapshot.has_value() ? swapSlots.at(index).snapshot->pid : -1;
        row[QStringLiteral("program")] = swapSlots.at(index).snapshot.has_value() ? swapSlots.at(index).snapshot->programPath : QString();
        row[QStringLiteral("bytes")] = swapSlots.at(index).snapshot.has_value() ? swapSlots.at(index).snapshot->memorySize : 0;
        row[QStringLiteral("startBlock")] = slotStartBlock(index);
        row[QStringLiteral("blocks")] = BlocksPerSlot;
        result.append(row);
    }
    return result;
}

void SwapManager::writeSlot(int slot, const os::ProcessControlBlock &process)
{
    if (slot < 0 || slot >= static_cast<int>(swapSlots.size()))
        return;
    const QString summary = QStringLiteral("P%1|%2|pc=%3|x=%4|memory=%5")
                                .arg(process.pid)
                                .arg(process.programPath)
                                .arg(process.pc)
                                .arg(process.x)
                                .arg(process.memorySize);
    QByteArray bytes = summary.toUtf8().left(SlotSize);
    bytes.resize(SlotSize);
    // 槽位由连续 16 个 64 B 块组成，摘要跨块顺序写入。
    for (int block = 0; block < BlocksPerSlot; ++block)
        disk.writeBlock(slotStartBlock(slot) + block, bytes.mid(block * os::BlockSize, os::BlockSize));
}

void SwapManager::clearSlot(int slot)
{
    if (slot < 0 || slot >= SlotCount)
        return;
    for (int block = 0; block < BlocksPerSlot; ++block)
        disk.writeBlock(slotStartBlock(slot) + block, QByteArray(os::BlockSize, '\0'));
}

int SwapManager::slotStartBlock(int slot)
{
    return os::SwapStartBlock + slot * BlocksPerSlot;
}
