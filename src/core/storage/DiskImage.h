#pragma once

#include "../SystemTypes.h"

#include <QString>

// 单一物理磁盘镜像，为 FAT 文件系统提供固定大小的块读写。
class DiskImage final
{
public:
    explicit DiskImage(QString path = {});

    void format(); // 仅清空内存镜像，调用方决定何时同步到 disk.img。
    QByteArray readBlock(int block) const;
    void writeBlock(int block, const QByteArray &data);
    void writeBytes(int offset, const QByteArray &data);
    bool sync(QString &error) const;

    QString path() const;

private:
    QByteArray image;
    QString imagePath;
};
