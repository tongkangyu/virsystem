#pragma once

#include "../SystemTypes.h"
#include "../storage/DiskImage.h"
#include "../storage/FAT.h"

#include <QStringList>

#include <array>
#include <functional>

// FAT 文件系统的目录树、命令解释和磁盘快照层。
class FileSystem final
{
public:
    explicit FileSystem(DiskImage &disk); // 不拥有磁盘。

    bool reset(QString &error);
    QString executeCommand(const QString &line); // Shell 文件类命令的分发入口。
    bool program(const QString &path, os::Program &result, QString &error) const;
    QVariantList listDirectory(const QString &path) const;
    QString readFile(const QString &path) const;
    bool setReadOnly(const QString &path, bool readOnly, QString &error);

    int diskFree() const;
    int diskUsed() const;
    QStringList demoExecutablePaths() const;
    QVariantList directoryRows() const;
    QVariantList diskRows() const;
    QVariantList fatRows() const;

private:
    QString normalizedPath(QString path) const;
    QStringList pathParts(const QString &path) const;
    QString nodePath(const os::FileNode *node) const;
    os::FileNode *findNode(const QString &path);
    const os::FileNode *findNode(const QString &path) const;
    os::FileNode *findChild(os::FileNode *parent, const QString &name) const;
    const os::FileNode *findChild(const os::FileNode *parent, const QString &name) const;
    os::FileNode *findParent(const QString &path, QString &leaf);
    bool parseEntryName(const QString &leaf, QString &name, QString &extension) const;

    bool commitMutation(QString &error, const std::function<bool()> &apply);
    QVector<int> chain(int start) const;
    bool persistDirectory(os::FileNode *directory);
    bool createDirectoryInternal(const QString &path, QString &error);
    bool createFileInternal(const QString &path, const QByteArray &content, QString &error);
    bool deleteNodeInternal(const QString &path, QString &error);
    bool moveNodeInternal(const QString &sourcePath, const QString &destinationPath, QString &error);
    void collectDirectoryRows(const os::FileNode *node, QVariantList &rows) const;
    void collectOwners(const os::FileNode *node, std::array<QString, os::BlockCount> &owners) const;
    QByteArray readBytes(const os::FileNode &file) const;
    bool createFromSource(const QString &path, const QByteArray &source, QString &error);
    bool seed(QString &error);

    DiskImage &disk; // KernelSimulator 持有的唯一物理磁盘。
    FAT fat;
    std::unique_ptr<os::FileNode> root;
    QStringList demoPaths;
};
