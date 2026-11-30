#include "MemoryManager.h"

// 动态分区实现采用首次适配；释放时做相邻空闲区合并以降低外部碎片。

#include <algorithm>
#include <iterator>

MemoryManager::MemoryManager()
{
    reset();
}

void MemoryManager::reset()
{
    bytes.fill(0);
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
            partitions.insert(std::next(it), {start + size, remaining, -1});
        }
        return true;
    }
    return false;
}

bool MemoryManager::load(const QByteArray &code, int pid, int &start)
{
    if (code.isEmpty() || code.size() > os::UserMemorySize || !allocate(static_cast<int>(code.size()), pid, start))
        return false;
    std::copy(code.cbegin(), code.cend(), bytes.begin() + start);
    return true;
}

std::optional<quint8> MemoryManager::fetch(int pid, int start, int offset) const
{
    if (pid <= 0 || start < 0 || offset < 0)
        return std::nullopt;
    for (const auto &partition : partitions) {
        if (partition.pid == pid && partition.start == start && offset < partition.size)
            return bytes[start + offset];
    }
    return std::nullopt;
}

void MemoryManager::release(int pid)
{
    for (auto &partition : partitions) {
        if (partition.pid == pid) {
            std::fill_n(bytes.begin() + partition.start, partition.size, 0);
            partition.pid = -1;
        }
    }
    for (auto it = partitions.begin(); it != partitions.end();) {
        auto next = std::next(it);
        if (next == partitions.end())
            break;
        if (it->pid == -1 && next->pid == -1) {
            it->size += next->size;
            partitions.erase(next);
        } else {
            ++it;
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
