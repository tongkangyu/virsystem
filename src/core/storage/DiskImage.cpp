#include "DiskImage.h"

// DiskImage 不解释 FAT 语义，只提供固定大小块读写和最终落盘。

#include <QDir>
#include <QSaveFile>

#include <algorithm>
#include <utility>

DiskImage::DiskImage(QString path)
    : image(os::BlockCount * os::BlockSize, '\0')
    , imagePath(path.isEmpty() ? QDir::current().filePath(QStringLiteral("disk.img")) : std::move(path))
{
}

void DiskImage::format()
{
    image.fill('\0');
}

QByteArray DiskImage::readBlock(int block) const
{
    if (block < 0 || block >= os::BlockCount)
        return {};
    return image.mid(block * os::BlockSize, os::BlockSize);
}

void DiskImage::writeBlock(int block, const QByteArray &data)
{
    if (block < 0 || block >= os::BlockCount)
        return;

    QByteArray blockData = data.left(os::BlockSize);
    blockData.resize(os::BlockSize, '\0');
    writeBytes(block * os::BlockSize, blockData);
}

void DiskImage::writeBytes(int offset, const QByteArray &data)
{
    if (offset < 0 || offset >= image.size())
        return;

    const int count = std::min(data.size(), image.size() - offset);
    for (int i = 0; i < count; ++i)
        image[offset + i] = data.at(i);
}

bool DiskImage::sync(QString &error) const
{
    // 先写临时文件，只有全部写成功才替换上一个完整镜像。
    QSaveFile file(imagePath);
    if (file.open(QIODevice::WriteOnly) && file.write(image) == image.size() && file.commit())
        return true;
    error = QStringLiteral("Disk image write failed (%1): %2").arg(imagePath, file.errorString());
    return false;
}

QString DiskImage::path() const
{
    return imagePath;
}
