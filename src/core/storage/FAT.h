#pragma once

#include "../SystemTypes.h"
#include "DiskImage.h"

#include <QVector>

#include <array>

// FAT 只管理普通文件数据区；Swap 分区在 format() 时被标为保留，永不参与分配。
class FAT final
{
public:
    FAT();

    void format();
    int value(int block) const;
    void setValue(int block, int value);
    QVector<int> chain(int start) const;
    bool allocate(int count, QVector<int> &blocks); // 在 FAT 数据区按块号升序分配并串成链。
    void freeChain(int start);
    int freeBlockCount() const;
    QVariantList rows() const;
    void writeTo(DiskImage &disk) const;

private:
    std::array<int, os::BlockCount> entries{};
};
