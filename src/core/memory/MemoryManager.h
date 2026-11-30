#pragma once

#include "../SystemTypes.h"

#include <QVariantMap>

#include <vector>

// 用于 UI 显示的动态分区统计信息。
struct MemoryStats
{
    int freeBytes = 0;
    int largestFree = 0;
    int holeCount = 0;
    int externalFragmentation = 0;
};

// 512 B 用户区的首次适配动态分区分配器。
class MemoryManager final
{
public:
    MemoryManager();

    void reset();
    bool allocate(int size, int pid, int &start);
    void release(int pid); // 释放后立即合并相邻空闲分区。
    int used() const;
    MemoryStats stats() const;
    QVariantMap statsMap() const;
    QVariantList rows() const;

private:
    std::vector<os::MemoryPartition> partitions;
};
