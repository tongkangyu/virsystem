#pragma once

#include "../SystemTypes.h"

#include <QString>

// 单一物理磁盘镜像，FAT 文件系统和 SwapManager 通过该对象共享块读写。
class DiskImage final
{
public:
    explicit DiskImage(QString path = {});

    void format(); // 仅清空内存镜像，调用方决定何时同步到 disk.img。
    QByteArray readBlock(int block) const;
    void writeBlock(int block, const QByteArray &data);
    void writeBytes(int offset, const QByteArray &data);
    void sync();

    QString path() const;

private:
    QByteArray image;
    QString imagePath;
};
