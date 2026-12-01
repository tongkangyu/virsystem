#pragma once

#include "../SystemTypes.h"
#include "../storage/DiskImage.h"

#include <QVariantList>

#include <optional>
#include <vector>

// 进程级交换管理器：8 个槽直接映射到 disk.img 的独立物理分区。
class SwapManager final
{
public:
    static constexpr int SlotCount = 8;
    static constexpr int SlotSize = 1024;
    static constexpr int BlocksPerSlot = SlotSize / os::BlockSize;

    explicit SwapManager(DiskImage &disk);

    void reset();
    bool store(const os::ProcessControlBlock &process, int &slot);
    bool restore(int slot, os::ProcessControlBlock &process);
    void release(int slot);
    int used() const;
    int free() const;
    QVariantList rows() const;
    static int slotStartBlock(int slot); // 返回槽位在物理磁盘中的首块号。

private:
    void writeSlot(int slot, const os::ProcessControlBlock &process);
    void clearSlot(int slot);

    struct Slot
    {
        std::optional<os::ProcessControlBlock> snapshot;
    };

    std::vector<Slot> swapSlots;
    DiskImage &disk; // 与 FileSystem 共享，Swap 块不经过 FAT 分配。
};
