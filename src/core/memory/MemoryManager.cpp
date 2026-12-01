#include "MemoryManager.h"

// 动态分区实现采用首次适配；释放时做相邻空闲区合并以降低外部碎片。

#include <algorithm>

MemoryManager::MemoryManager()
{
    reset();
}

void MemoryManager::reset()
{
    partitions.clear();
    partitions.push_back({0, os::UserMemorySize, -1});
}

bool MemoryManager::allocate(int size, int pid, int &start)
{
    if (size <= 0 || size > os::UserMemorySize)
        return false;

    // 首次找到满足请求的空闲区即完成分配，剩余部分作为新的空闲分区插入。
    for (auto it = partitions.begin(); it != partitions.end(); ++it) {
        if (it->pid != -1 || it->size < size)
            continue;

        start = it->start;
        if (it->size == size) {
            it->pid = pid;
        } else {
            const int remaining = it->size - size;
            it->size = size;
            it->pid = pid;
            partitions.insert(it + 1, {start + size, remaining, -1});
        }
        return true;
    }
    return false;
}

void MemoryManager::release(int pid)
{
    for (auto &partition : partitions) {
        if (partition.pid == pid)
            partition.pid = -1;
    }

    for (std::size_t i = 0; i + 1 < partitions.size();) {
        if (partitions[i].pid == -1 && partitions[i + 1].pid == -1) {
            partitions[i].size += partitions[i + 1].size;
            partitions.erase(partitions.begin() + static_cast<std::ptrdiff_t>(i + 1));
        } else {
            ++i;
        }
    }
}

int MemoryManager::used() const
{
    int result = 0;
    for (const auto &partition : partitions) {
        if (partition.pid != -1)
            result += partition.size;
    }
    return result;
}

MemoryStats MemoryManager::stats() const
{
    MemoryStats result;
    for (const auto &partition : partitions) {
        if (partition.pid != -1)
            continue;
        result.freeBytes += partition.size;
        result.largestFree = std::max(result.largestFree, partition.size);
        ++result.holeCount;
    }
    if (result.freeBytes > 0)
        result.externalFragmentation = (result.freeBytes - result.largestFree) * 100 / result.freeBytes;
    return result;
}

QVariantMap MemoryManager::statsMap() const
{
    const MemoryStats value = stats();
    QVariantMap result;
    result[QStringLiteral("freeBytes")] = value.freeBytes;
    result[QStringLiteral("largestFree")] = value.largestFree;
    result[QStringLiteral("holeCount")] = value.holeCount;
    result[QStringLiteral("externalFragmentation")] = value.externalFragmentation;
    return result;
}

QVariantList MemoryManager::rows() const
{
    QVariantList result;
    for (const auto &partition : partitions) {
        QVariantMap row;
        row[QStringLiteral("start")] = partition.start;
        row[QStringLiteral("size")] = partition.size;
        row[QStringLiteral("pid")] = partition.pid;
        row[QStringLiteral("free")] = partition.pid == -1;
        result.append(row);
    }
    return result;
}
