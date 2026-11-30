#include "FAT.h"

// FAT 的保留块规则集中在此处，避免文件系统和交换管理器重复判断分区边界。

#include <QVariantMap>

FAT::FAT()
{
    format();
}

void FAT::format()
{
    entries.fill(0);
    for (int block = os::FatStartBlock; block <= os::FatStartBlock + 3; ++block)
        entries[block] = os::ReservedValue;
    entries[os::RootBlock] = os::EndOfChain;
    // Swap 分区在 FAT 中永久标为保留值，普通文件分配器不会跨入该区域。
    for (int block = os::SwapStartBlock; block <= os::SwapEndBlock; ++block)
        entries[block] = os::ReservedValue;
    entries[254] = os::ReservedValue;
    entries[255] = os::ReservedValue;
}

int FAT::value(int block) const
{
    if (block < 0 || block >= os::BlockCount)
        return os::ReservedValue;
    return entries[block];
}

void FAT::setValue(int block, int value)
{
    if (block >= 0 && block < os::BlockCount)
        entries[block] = value;
}

QVector<int> FAT::chain(int start) const
{
    QVector<int> result;
    int current = start;
    for (int guard = 0; guard < os::BlockCount && current >= 0 && current < os::BlockCount; ++guard) {
        result.append(current);
        if (entries[current] == os::EndOfChain || entries[current] == 0)
            break;
        current = entries[current];
    }
    return result;
}

bool FAT::allocate(int count, QVector<int> &blocks)
{
    blocks.clear();
    if (count <= 0)
        return true;

    for (int block = os::DataStartBlock; block <= os::DataEndBlock && blocks.size() < count; ++block) {
        if (entries[block] == 0)
            blocks.append(block);
    }
    if (blocks.size() != count) {
        blocks.clear();
        return false;
    }

    for (int i = 0; i < blocks.size(); ++i)
        entries[blocks.at(i)] = i + 1 < blocks.size() ? blocks.at(i + 1) : os::EndOfChain;
    return true;
}

void FAT::freeChain(int start)
{
    int current = start;
    for (int guard = 0; guard < os::BlockCount && current >= os::DataStartBlock && current <= os::DataEndBlock; ++guard) {
        const int next = entries[current];
        entries[current] = 0;
        if (next == os::EndOfChain || next == 0 || next == os::ReservedValue)
            break;
        current = next;
    }
}

int FAT::freeBlockCount() const
{
    int free = 0;
    for (int block = os::DataStartBlock; block <= os::DataEndBlock; ++block) {
        if (entries[block] == 0)
            ++free;
    }
    return free;
}

QVariantList FAT::rows() const
{
    QVariantList result;
    for (int block = 0; block < os::BlockCount; ++block) {
        QVariantMap row;
        row[QStringLiteral("block")] = block;
        row[QStringLiteral("value")] = entries[block];
        row[QStringLiteral("free")] = entries[block] == 0;
        result.append(row);
    }
    return result;
}

void FAT::writeTo(DiskImage &disk) const
{
    QByteArray bytes(os::BlockCount, '\0');
    for (int block = 0; block < os::BlockCount; ++block)
        bytes[block] = static_cast<char>(entries[block]);
    disk.writeBytes(0, bytes);
}
