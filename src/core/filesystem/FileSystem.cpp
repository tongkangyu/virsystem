#include "FileSystem.h"
#include "../cpu/InstructionCodec.h"

// 目录树保存在内存，所有变更通过 persistDirectory/FAT 写回 disk.img。

#include <QRegularExpression>

#include <algorithm>
#include <array>
#include <utility>
#include <vector>

namespace {

QString displayPath(QString path)
{
    path.replace('/', '\\');
    if (path == QStringLiteral("/"))
        return QStringLiteral("\\");
    return path;
}

std::unique_ptr<os::FileNode> cloneTree(const os::FileNode &node, os::FileNode *parent = nullptr)
{
    auto copy = std::make_unique<os::FileNode>();
    copy->name = node.name;
    copy->extension = node.extension;
    copy->directory = node.directory;
    copy->readOnly = node.readOnly;
    copy->startBlock = node.startBlock;
    copy->length = node.length;
    copy->parent = parent;
    for (const auto &child : node.children)
        copy->children.push_back(cloneTree(*child, copy.get()));
    return copy;
}

} // namespace

FileSystem::FileSystem(DiskImage &diskImage)
    : disk(diskImage)
    , root(std::make_unique<os::FileNode>())
{
    root->directory = true;
    root->startBlock = os::RootBlock;
    fat.writeTo(disk);
}

bool FileSystem::reset(QString &error)
{
    return commitMutation(error, [&] {
        disk.format();
        fat.format();
        root = std::make_unique<os::FileNode>();
        root->directory = true;
        root->startBlock = os::RootBlock;
        demoPaths.clear();
        return seed(error);
    });
}

bool FileSystem::commitMutation(QString &error, const std::function<bool()> &apply)
{
    // 模拟磁盘只有 16 KiB；失败时目录、FAT 和块数据一起回退。
    const DiskImage oldDisk = disk;
    const FAT oldFat = fat;
    auto oldRoot = cloneTree(*root);
    const auto oldDemoPaths = demoPaths;
    if (apply()) {
        fat.writeTo(disk);
        if (disk.sync(error))
            return true;
    }
    disk = oldDisk;
    fat = oldFat;
    root = std::move(oldRoot);
    demoPaths = oldDemoPaths;
    return false;
}

QString FileSystem::normalizedPath(QString path) const
{
    path = path.trimmed();
    path.replace('\\', '/');
    if (!path.startsWith('/'))
        path.prepend('/');
    while (path.contains(QStringLiteral("//")))
        path.replace(QStringLiteral("//"), QStringLiteral("/"));
    if (path.size() > 1 && path.endsWith('/'))
        path.chop(1);
    return path;
}

QStringList FileSystem::pathParts(const QString &path) const
{
    const QString clean = normalizedPath(path);
    if (clean == QStringLiteral("/"))
        return {};
    return clean.mid(1).split('/', Qt::SkipEmptyParts);
}

QString FileSystem::nodePath(const os::FileNode *node) const
{
    if (node == root.get())
        return QStringLiteral("/");

    QStringList parts;
    for (const os::FileNode *current = node; current && current != root.get(); current = current->parent) {
        parts.prepend(current->name + (current->extension.isEmpty() ? QString() : QStringLiteral(".") + current->extension));
    }
    return QStringLiteral("/") + parts.join('/');
}

os::FileNode *FileSystem::findChild(os::FileNode *parent, const QString &name) const
{
    for (const auto &child : parent->children) {
        const QString fullName = child->name + (child->extension.isEmpty() ? QString() : QStringLiteral(".") + child->extension);
        if (fullName.compare(name, Qt::CaseInsensitive) == 0)
            return child.get();
    }
    return nullptr;
}

const os::FileNode *FileSystem::findChild(const os::FileNode *parent, const QString &name) const
{
    for (const auto &child : parent->children) {
        const QString fullName = child->name + (child->extension.isEmpty() ? QString() : QStringLiteral(".") + child->extension);
        if (fullName.compare(name, Qt::CaseInsensitive) == 0)
            return child.get();
    }
    return nullptr;
}

os::FileNode *FileSystem::findNode(const QString &path)
{
    os::FileNode *current = root.get();
    for (const QString &part : pathParts(path)) {
        current = findChild(current, part);
        if (!current)
            return nullptr;
    }
    return current;
}

const os::FileNode *FileSystem::findNode(const QString &path) const
{
    const os::FileNode *current = root.get();
    for (const QString &part : pathParts(path)) {
        current = findChild(current, part);
        if (!current)
            return nullptr;
    }
    return current;
}

os::FileNode *FileSystem::findParent(const QString &path, QString &leaf)
{
    const QStringList parts = pathParts(path);
    if (parts.isEmpty())
        return nullptr;

    leaf = parts.last();
    QString parentPath = QStringLiteral("/");
    if (parts.size() > 1)
        parentPath += parts.mid(0, parts.size() - 1).join('/');
    return findNode(parentPath);
}

bool FileSystem::parseEntryName(const QString &leaf, QString &name, QString &extension) const
{
    if (leaf.endsWith('.') || leaf.contains(QChar(u'\0')))
        return false;
    const int dot = leaf.lastIndexOf('.');
    if (dot <= 0) {
        name = leaf;
        extension.clear();
    } else {
        name = leaf.left(dot);
        extension = leaf.mid(dot + 1);
        if (extension.toUtf8().size() > 1)
            return false;
        extension = extension.toLower();
    }
    return !name.isEmpty() && name.toUtf8().size() <= 3 && !name.contains('/') && !name.contains('.');
}

QVector<int> FileSystem::chain(int start) const
{
    return fat.chain(start);
}

bool FileSystem::persistDirectory(os::FileNode *directory)
{
    // 目录项每项 8 B，一个磁盘块最多保存 8 个目录项；非根目录可扩展 FAT 链。
    const int required = std::max(1, static_cast<int>((directory->children.size() + 7) / 8));
    QVector<int> blocks = chain(directory->startBlock);
    if (directory == root.get())
        blocks = {os::RootBlock};

    if (directory == root.get() && required > 1)
        return false;

    if (required > blocks.size()) {
        QVector<int> extra;
        if (!fat.allocate(required - blocks.size(), extra))
            return false;
        fat.setValue(blocks.last(), extra.first());
        blocks += extra;
    } else if (required < blocks.size() && directory != root.get()) {
        const int remainder = fat.value(blocks.at(required - 1));
        fat.setValue(blocks.at(required - 1), os::EndOfChain);
        if (remainder != os::EndOfChain)
            fat.freeChain(remainder);
        blocks.resize(required);
    }

    for (int block : blocks)
        disk.writeBlock(block, QByteArray(os::BlockSize, '\0'));

    for (int index = 0; index < static_cast<int>(directory->children.size()); ++index) {
        const os::FileNode *child = directory->children.at(static_cast<std::size_t>(index)).get();
        const int block = blocks.at(index / 8);
        QByteArray bytes = disk.readBlock(block);
        const int offset = (index % 8) * 8;
        QByteArray entry(8, '\0');
        const QByteArray name = child->name.toUtf8().left(3);
        for (int i = 0; i < name.size(); ++i)
            entry[i] = name.at(i);
        entry[3] = child->extension.isEmpty() ? ' ' : child->extension.toUtf8().at(0);
        int attribute = child->directory ? 8 : 4;
        if (child->readOnly)
            attribute |= 1;
        entry[4] = static_cast<char>(attribute);
        entry[5] = static_cast<char>(child->startBlock);
        // 磁盘目录项的长度字段只表示普通/可执行文件的字节数；目录固定为 0。
        // 子目录实际占用的块沿 FAT 链查找，条目数由目录内容决定。
        const int length = child->directory ? 0 : child->length;
        entry[6] = static_cast<char>(length & 0xff);
        entry[7] = static_cast<char>((length >> 8) & 0xff);
        for (int i = 0; i < entry.size(); ++i)
            bytes[offset + i] = entry.at(i);
        disk.writeBlock(block, bytes);
    }
    return true;
}

bool FileSystem::createDirectoryInternal(const QString &path, QString &error)
{
    const QString clean = normalizedPath(path);
    QString leaf;
    os::FileNode *parent = findParent(clean, leaf);
    if (!parent || !parent->directory) {
        error = QStringLiteral("Parent directory does not exist.");
        return false;
    }
    if (findChild(parent, leaf)) {
        error = QStringLiteral("Entry already exists.");
        return false;
    }
    if (parent == root.get() && parent->children.size() >= 8) {
        error = QStringLiteral("Root directory is full.");
        return false;
    }

    QString name;
    QString extension;
    if (!parseEntryName(leaf, name, extension) || !extension.isEmpty()) {
        error = QStringLiteral("Directory name must be 1-3 bytes without an extension.");
        return false;
    }

    QVector<int> blocks;
    if (!fat.allocate(1, blocks)) {
        error = QStringLiteral("No free disk block.");
        return false;
    }

    auto directory = std::make_unique<os::FileNode>();
    directory->name = name;
    directory->directory = true;
    directory->startBlock = blocks.first();
    directory->parent = parent;
    os::FileNode *created = directory.get();
    parent->children.push_back(std::move(directory));
    if (!persistDirectory(created) || !persistDirectory(parent)) {
        error = QStringLiteral("Directory table has no free space.");
        return false;
    }
    return true;
}

bool FileSystem::createFileInternal(const QString &path, const QByteArray &content, QString &error)
{
    const QString clean = normalizedPath(path);
    QString leaf;
    os::FileNode *parent = findParent(clean, leaf);
    if (!parent || !parent->directory) {
        error = QStringLiteral("Parent directory does not exist.");
        return false;
    }
    if (findChild(parent, leaf)) {
        error = QStringLiteral("Entry already exists.");
        return false;
    }
    if (parent == root.get() && parent->children.size() >= 8) {
        error = QStringLiteral("Root directory is full.");
        return false;
    }

    QString name;
    QString extension;
    if (!parseEntryName(leaf, name, extension)) {
        error = QStringLiteral("File name must be 1-3 bytes with an optional one-byte extension; a trailing dot is not allowed.");
        return false;
    }

    const int blockCount = std::max(1, (static_cast<int>(content.size()) + os::BlockSize - 1) / os::BlockSize);
    QVector<int> blocks;
    if (!fat.allocate(blockCount, blocks)) {
        error = QStringLiteral("Not enough free disk space.");
        return false;
    }
    for (int i = 0; i < blocks.size(); ++i)
        disk.writeBlock(blocks.at(i), content.mid(i * os::BlockSize, os::BlockSize));

    auto file = std::make_unique<os::FileNode>();
    file->name = name;
    file->extension = extension;
    file->startBlock = blocks.first();
    file->length = content.size();
    file->parent = parent;
    parent->children.push_back(std::move(file));
    if (!persistDirectory(parent)) {
        error = QStringLiteral("Directory table has no free space.");
        return false;
    }
    return true;
}

bool FileSystem::deleteNodeInternal(const QString &path, QString &error)
{
    os::FileNode *node = findNode(path);
    if (!node || node == root.get()) {
        error = QStringLiteral("Entry does not exist.");
        return false;
    }
    if (node->readOnly) {
        error = QStringLiteral("Entry is read-only.");
        return false;
    }
    if (node->directory && !node->children.empty()) {
        error = QStringLiteral("Directory is not empty.");
        return false;
    }

    os::FileNode *parent = node->parent;
    const int block = node->startBlock;
    const auto it = std::find_if(parent->children.begin(), parent->children.end(),
                                 [node](const std::unique_ptr<os::FileNode> &child) { return child.get() == node; });
    if (it == parent->children.end()) {
        error = QStringLiteral("Entry cannot be removed.");
        return false;
    }
    parent->children.erase(it);
    fat.freeChain(block);
    if (!persistDirectory(parent)) {
        error = QStringLiteral("Directory table could not be updated.");
        return false;
    }
    return true;
}

bool FileSystem::moveNodeInternal(const QString &sourcePath, const QString &destinationPath, QString &error)
{
    const QString source = normalizedPath(sourcePath);
    QString destination = normalizedPath(destinationPath);
    os::FileNode *node = findNode(source);
    if (!node || node == root.get()) {
        error = QStringLiteral("Source entry does not exist.");
        return false;
    }
    if (node->readOnly) {
        error = QStringLiteral("Source entry is read-only.");
        return false;
    }
    if (node->directory && destination.startsWith(source + '/')) {
        error = QStringLiteral("A directory cannot be moved into itself.");
        return false;
    }

    if (const os::FileNode *existing = findNode(destination); existing) {
        if (!existing->directory) {
            error = QStringLiteral("Destination already exists.");
            return false;
        }
        destination += '/' + node->name + (node->extension.isEmpty() ? QString() : QStringLiteral(".") + node->extension);
    }

    QString leaf;
    os::FileNode *newParent = findParent(destination, leaf);
    if (!newParent || !newParent->directory) {
        error = QStringLiteral("Destination directory does not exist.");
        return false;
    }
    if (findChild(newParent, leaf)) {
        error = QStringLiteral("Destination already exists.");
        return false;
    }
    for (auto *ancestor = newParent; ancestor; ancestor = ancestor->parent) {
        if (ancestor == node) {
            error = QStringLiteral("A directory cannot be moved into itself.");
            return false;
        }
    }
    if (newParent == root.get() && node->parent != newParent && newParent->children.size() >= 8) {
        error = QStringLiteral("Root directory is full.");
        return false;
    }

    QString name;
    QString extension;
    if (!parseEntryName(leaf, name, extension)) {
        error = QStringLiteral("Destination name is invalid.");
        return false;
    }

    if ((extension == QStringLiteral("e")) != (node->extension == QStringLiteral("e"))
        || (node->directory && !extension.isEmpty())) {
        error = QStringLiteral("Move cannot change the entry type.");
        return false;
    }

    os::FileNode *oldParent = node->parent;
    const auto it = std::find_if(oldParent->children.begin(), oldParent->children.end(),
                                 [node](const std::unique_ptr<os::FileNode> &child) { return child.get() == node; });
    if (it == oldParent->children.end()) {
        error = QStringLiteral("Source entry cannot be moved.");
        return false;
    }

    std::unique_ptr<os::FileNode> moved = std::move(*it);
    oldParent->children.erase(it);
    moved->parent = newParent;
    moved->name = name;
    moved->extension = extension;
    newParent->children.push_back(std::move(moved));
    if (!persistDirectory(oldParent) || (newParent != oldParent && !persistDirectory(newParent))) {
        error = QStringLiteral("Destination directory has no free table space.");
        return false;
    }

    return true;
}

void FileSystem::collectDirectoryRows(const os::FileNode *node, QVariantList &rows) const
{
    QVariantMap row;
    row[QStringLiteral("path")] = displayPath(nodePath(node));
    row[QStringLiteral("name")] = node == root.get() ? QStringLiteral("\\")
                                                        : node->name + (node->extension.isEmpty() ? QString() : QStringLiteral(".") + node->extension);
    row[QStringLiteral("kind")] = node->directory ? QStringLiteral("DIR") : (node->extension == QStringLiteral("e") ? QStringLiteral("EXE") : QStringLiteral("FILE"));
    row[QStringLiteral("size")] = node->directory ? static_cast<int>(node->children.size()) : node->length;
    row[QStringLiteral("start")] = node->startBlock;
    row[QStringLiteral("blocks")] = node->startBlock < 0 ? 0 : chain(node->startBlock).size();
    row[QStringLiteral("attribute")] = node->directory ? QStringLiteral("directory") : (node->readOnly ? QStringLiteral("read-only") : QStringLiteral("read/write"));
    rows.append(row);
    for (const auto &child : node->children)
        collectDirectoryRows(child.get(), rows);
}

void FileSystem::collectOwners(const os::FileNode *node, std::array<QString, os::BlockCount> &owners) const
{
    if (node != root.get()) {
        for (int block : chain(node->startBlock))
            owners[block] = displayPath(nodePath(node));
    }
    for (const auto &child : node->children)
        collectOwners(child.get(), owners);
}

QByteArray FileSystem::readBytes(const os::FileNode &file) const
{
    QByteArray bytes;
    for (int block : chain(file.startBlock))
        bytes.append(disk.readBlock(block));
    return bytes.left(file.length);
}

bool FileSystem::createFromSource(const QString &path, const QByteArray &source, QString &error)
{
    if (!path.endsWith(QStringLiteral(".e"), Qt::CaseInsensitive))
        return createFileInternal(path, source, error);
    QByteArray code;
    if (!isa::compile(QString::fromUtf8(source), code, error))
        return false;
    return createFileInternal(path, code, error);
}

QString FileSystem::executeCommand(const QString &line)
{
    const QStringList tokens = line.trimmed().split(QRegularExpression(QStringLiteral("\\s+")), Qt::SkipEmptyParts);
    if (tokens.isEmpty())
        return {};

    const QString command = tokens.first().toLower();
    if (command == QStringLiteral("dir")) {
        const QString path = tokens.size() > 1 ? tokens.at(1) : QStringLiteral("/");
        const os::FileNode *directory = findNode(path);
        if (!directory || !directory->directory)
            return QStringLiteral("Directory does not exist: %1").arg(path);
        QStringList listing;
        listing << QStringLiteral("Directory %1").arg(displayPath(normalizedPath(path)));
        for (const auto &child : directory->children) {
            const QString name = child->name + (child->extension.isEmpty() ? QString() : QStringLiteral(".") + child->extension);
            listing << QStringLiteral("  %1  %2  start=%3")
                           .arg(name)
                           .arg(child->directory ? QStringLiteral("DIR")
                               : child->extension == QStringLiteral("e") ? QStringLiteral("EXE") : QStringLiteral("FILE"))
                           .arg(child->startBlock);
        }
        return listing.join('\n');
    }
    if (command == QStringLiteral("type")) {
        if (tokens.size() < 2)
            return QStringLiteral("Usage: type \\path");
        const os::FileNode *file = findNode(tokens.at(1));
        if (!file || file->directory)
            return QStringLiteral("File does not exist: %1").arg(tokens.at(1));
        const QString content = readFile(tokens.at(1));
        return QStringLiteral("%1\n%2").arg(displayPath(normalizedPath(tokens.at(1))), content.isEmpty() ? QStringLiteral("<empty>") : content);
    }
    if (command == QStringLiteral("mkdir")) {
        if (tokens.size() < 2)
            return QStringLiteral("Usage: mkdir \\path");
        QString error;
        if (!commitMutation(error, [&] { return createDirectoryInternal(tokens.at(1), error); }))
            return error;
        return QStringLiteral("Directory created: %1").arg(displayPath(normalizedPath(tokens.at(1))));
    }
    if (command == QStringLiteral("create")) {
        if (tokens.size() < 2)
            return QStringLiteral("Usage: create \\path [content or instructions]");
        const QString path = normalizedPath(tokens.at(1));
        const bool executable = path.endsWith(QStringLiteral(".e"), Qt::CaseInsensitive);
        static const QRegularExpression prefix(QStringLiteral(R"(^\s*\S+\s+\S+)"));
        QString content = line.mid(prefix.match(line).capturedEnd());
        if (!content.isEmpty())
            content.remove(0, 1); // 只消费路径后的一个分隔符，保留文件正文的空格和换行。
        if (content.trimmed().isEmpty() && executable)
            content = QStringLiteral("x=1 x++ end");
        QString error;
        if (!commitMutation(error, [&] { return createFromSource(path, content.toUtf8(), error); }))
            return error;
        return QStringLiteral("File created: %1").arg(displayPath(path));
    }
    if (command == QStringLiteral("delete")) {
        if (tokens.size() < 2)
            return QStringLiteral("Usage: delete \\path");
        const QString path = normalizedPath(tokens.at(1));
        const auto *node = findNode(path);
        if (node && node->directory)
            return QStringLiteral("Use rmdir to remove a directory.");
        QString error;
        if (!commitMutation(error, [&] { return deleteNodeInternal(path, error); }))
            return error;
        return QStringLiteral("Deleted: %1").arg(displayPath(path));
    }
    if (command == QStringLiteral("rmdir")) {
        if (tokens.size() < 2)
            return QStringLiteral("Usage: rmdir \\path");
        QString error;
        const auto *node = findNode(tokens.at(1));
        if (node && !node->directory)
            return QStringLiteral("Use delete to remove a file.");
        if (!commitMutation(error, [&] { return deleteNodeInternal(tokens.at(1), error); }))
            return error;
        return QStringLiteral("Directory removed: %1").arg(displayPath(normalizedPath(tokens.at(1))));
    }
    if (command == QStringLiteral("copy")) {
        if (tokens.size() < 3)
            return QStringLiteral("Usage: copy \\source \\destination");
        const os::FileNode *source = findNode(tokens.at(1));
        if (!source || source->directory)
            return QStringLiteral("Source file does not exist.");
        QString destination = normalizedPath(tokens.at(2));
        if (const os::FileNode *existing = findNode(destination); existing && existing->directory)
            destination += '/' + source->name + (source->extension.isEmpty() ? QString() : QStringLiteral(".") + source->extension);
        QString error;
        const bool isExecutable = source->extension == QStringLiteral("e");
        const bool destinationIsExecutable = destination.endsWith(QStringLiteral(".e"), Qt::CaseInsensitive);
        const bool created = commitMutation(error, [&] {
            return isExecutable == destinationIsExecutable
                ? createFileInternal(destination, readBytes(*source), error)
                : createFromSource(destination, readFile(tokens.at(1)).toUtf8(), error);
        });
        if (!created)
            return error;
        return QStringLiteral("Copied to: %1").arg(displayPath(destination));
    }
    if (command == QStringLiteral("move")) {
        if (tokens.size() < 3)
            return QStringLiteral("Usage: move \\source \\destination");
        QString error;
        if (!commitMutation(error, [&] { return moveNodeInternal(tokens.at(1), tokens.at(2), error); }))
            return error;
        return QStringLiteral("Moved to: %1").arg(displayPath(normalizedPath(tokens.at(2))));
    }
    if (command == QStringLiteral("readonly")) {
        if (tokens.size() < 3)
            return QStringLiteral("Usage: readonly \\path on|off");
        const QString mode = tokens.at(2).toLower();
        if (mode != QStringLiteral("on") && mode != QStringLiteral("off"))
            return QStringLiteral("Readonly mode must be on or off.");
        QString error;
        if (!setReadOnly(tokens.at(1), mode == QStringLiteral("on"), error))
            return error;
        return QStringLiteral("Readonly attribute updated: %1").arg(displayPath(normalizedPath(tokens.at(1))));
    }
    return QStringLiteral("Unknown command: %1").arg(command);
}

bool FileSystem::program(const QString &path, os::Program &result, QString &error) const
{
    const QString clean = normalizedPath(path);
    const os::FileNode *file = findNode(clean);
    if (!file || file->directory || file->extension.compare(QStringLiteral("e"), Qt::CaseInsensitive) != 0) {
        error = QStringLiteral("Executable file does not exist.");
        return false;
    }
    result.path = displayPath(clean);
    result.code = readBytes(*file);
    return true;
}

QVariantList FileSystem::listDirectory(const QString &path) const
{
    QVariantList result;
    const os::FileNode *directory = findNode(path);
    if (!directory || !directory->directory)
        return result;
    for (const auto &child : directory->children) {
        QVariantMap row;
        const QString childPath = nodePath(child.get());
        row[QStringLiteral("path")] = displayPath(childPath);
        row[QStringLiteral("name")] = child->name + (child->extension.isEmpty() ? QString() : QStringLiteral(".") + child->extension);
        row[QStringLiteral("kind")] = child->directory ? QStringLiteral("DIR") : (child->extension == QStringLiteral("e") ? QStringLiteral("EXE") : QStringLiteral("FILE"));
        row[QStringLiteral("directory")] = child->directory;
        row[QStringLiteral("extension")] = child->extension;
        row[QStringLiteral("readOnly")] = child->readOnly;
        row[QStringLiteral("size")] = child->directory ? static_cast<int>(child->children.size()) : child->length;
        row[QStringLiteral("blocks")] = child->startBlock < 0 ? 0 : chain(child->startBlock).size();
        row[QStringLiteral("start")] = child->startBlock;
        result.append(row);
    }
    return result;
}

QString FileSystem::readFile(const QString &path) const
{
    const os::FileNode *file = findNode(path);
    if (!file || file->directory)
        return {};
    const QByteArray bytes = readBytes(*file);
    return file->extension == QStringLiteral("e") ? isa::disassemble(bytes) : QString::fromUtf8(bytes);
}

bool FileSystem::setReadOnly(const QString &path, bool readOnly, QString &error)
{
    os::FileNode *file = findNode(path);
    if (!file || file == root.get()) {
        error = QStringLiteral("Entry does not exist.");
        return false;
    }
    return commitMutation(error, [&] {
        file->readOnly = readOnly;
        if (persistDirectory(file->parent))
            return true;
        error = QStringLiteral("Directory table could not be updated.");
        return false;
    });
}

int FileSystem::diskFree() const
{
    return fat.freeBlockCount();
}

int FileSystem::diskUsed() const
{
    return os::DataEndBlock - os::DataStartBlock + 1 - diskFree();
}

QStringList FileSystem::demoExecutablePaths() const
{
    QStringList paths;
    for (const auto &path : demoPaths) {
        const auto *file = findNode(path);
        if (file && !file->directory && file->extension == QStringLiteral("e"))
            paths << path;
    }
    return paths;
}

QVariantList FileSystem::directoryRows() const
{
    QVariantList rows;
    collectDirectoryRows(root.get(), rows);
    return rows;
}

QVariantList FileSystem::diskRows() const
{
    std::array<QString, os::BlockCount> owners;
    owners.fill(QString());
    collectOwners(root.get(), owners);

    QVariantList rows;
    for (int block = 0; block < os::BlockCount; ++block) {
        QVariantMap row;
        row[QStringLiteral("block")] = block;
        QString status;
        if (block == os::RootBlock)
            status = QStringLiteral("root");
        else if (fat.value(block) == os::ReservedValue)
            status = QStringLiteral("system");
        else if (fat.value(block) == 0)
            status = QStringLiteral("free");
        else {
            const auto *owner = findNode(owners[block]);
            status = owner && owner->directory ? QStringLiteral("directory") : QStringLiteral("used");
        }
        row[QStringLiteral("status")] = status;
        row[QStringLiteral("owner")] = owners[block];
        row[QStringLiteral("fat")] = fat.value(block);
        rows.append(row);
    }
    return rows;
}

QVariantList FileSystem::fatRows() const
{
    return fat.rows();
}

bool FileSystem::seed(QString &error)
{
    const QStringList directories = {
        QStringLiteral("/bin"), QStringLiteral("/usr"), QStringLiteral("/tmp"),
        QStringLiteral("/doc"), QStringLiteral("/sys"), QStringLiteral("/usr/lab")
    };
    for (const QString &directory : directories)
        if (!createDirectoryInternal(directory, error))
            return false;

    const std::vector<std::pair<QString, QByteArray>> files = {
        {QStringLiteral("/bin/ini.e"), QByteArray("x=3\nx++\n!A2\nx--\nend")},
        {QStringLiteral("/bin/cal.e"), QByteArray("x=8\nx--\nx--\n!B3\nx++\nend")},
        {QStringLiteral("/bin/ioa.e"), QByteArray("!A4\nx=5\nx++\nend")},
        {QStringLiteral("/bin/iob.e"), QByteArray("!B5\nx=2\nx++\nx++\nend")},
        {QStringLiteral("/bin/mix.e"), QByteArray("x=1\n!C3\nx++\n!A2\nx--\nend")},
        {QStringLiteral("/sys/ioe.e"), QByteArray("!C4\nend")},
        {QStringLiteral("/sys/cpu.e"), QByteArray("x=7\nx++\nx++\nx--\nend")},
        {QStringLiteral("/sys/mem.e"), QByteArray("x=4\nx++\n!A2\nend")},
        {QStringLiteral("/sys/rr.e"), QByteArray("x=9\nx--\n!B2\nx++\nend")},
        {QStringLiteral("/sys/end.e"), QByteArray("x=1\nend")},
        {QStringLiteral("/usr/one.t"), QByteArray("first user text file")},
        {QStringLiteral("/usr/two.t"), QByteArray("second user text file")},
        {QStringLiteral("/usr/log.t"), QByteArray("system log placeholder")},
        {QStringLiteral("/tmp/a.t"), QByteArray("temporary data A")},
        {QStringLiteral("/tmp/b.t"), QByteArray("temporary data B")},
        {QStringLiteral("/doc/os.t"), QByteArray("operating system notes")},
        {QStringLiteral("/doc/fat.t"), QByteArray("FAT allocation notes")},
        {QStringLiteral("/usr/lab/ax.e"), QByteArray("x=3\nx++\nx--\nend")},
        {QStringLiteral("/usr/lab/io.e"), QByteArray("!A3\nx++\nend")},
        {QStringLiteral("/usr/lab/rr.e"), QByteArray("x=1\nx++\nx++\nx++\nx++\nx++\nx++\nend")},
        {QStringLiteral("/usr/lab/lng.e"), QByteArray("x++\n").repeated(os::UserMemorySize - 1) + "end"},
        {QStringLiteral("/usr/lab/how.t"), QStringLiteral(
            "实验六单步演示\n"
            "每组先点重置，关闭自动到达。命令输在主界面的用户命令接口，"
            "也可以在文件管理器双击对应的 .e 文件。装入后点单步，先别点启动。\n\n"
            "1. 寄存器和结束中断\n"
            "run \\usr\\lab\\ax.e\n"
            "运行一次，单步 4 次。前三步看 AX 依次为 3、4、3。第 4 步执行 end，"
            "看本步结果 x=3、PSW 结束中断和内存回收。\n\n"
            "2. 设备占用、排队和唤醒\n"
            "run \\usr\\lab\\io.e\n"
            "连续运行三次后单步。前三步分别占用 A1、A2，第三个进程排队。"
            "第 4 步看 PSW 的 I/O 中断、第一个进程被唤醒，以及第三个进程接手 A1。\n\n"
            "3. RR 时间片轮转\n"
            "run \\usr\\lab\\rr.e\n"
            "保留默认 6 tick，连续运行两次。第 6 步看本步执行仍是 P1，"
            "PSW 出现时钟中断，P1 回到就绪队列，当前调度切换为 P2。\n\n"
            "4. 文件只读保护\n"
            "在 tmp 新建临时文件，右键设为只读，再尝试删除。"
            "看到拒绝提示后，取消只读并再次删除，确认成功。\n\n"
            "5. 装满内存，再看待装入\n"
            "run \\usr\\lab\\lng.e\n"
            "重置后关闭自动到达，保持暂停。把上面的命令执行两次，中间不用单步。"
            "第一份程序有 512 条指令，每条占 1 B，正好把内存用满。"
            "第二份没地方放，会出现在「待装入」里。\n"
            "输入 kill P1，再点一次单步。第一份让出内存，第二份装入，"
            "「待装入」清空，内存重新显示 512 / 512 B。\n").toUtf8()}
    };
    for (const auto &file : files) {
        if (!createFromSource(file.first, file.second, error))
            return false;
        // lab 中的程序供手动单步，不加入自动到达候选。
        if (file.first.endsWith(QStringLiteral(".e")) && !file.first.startsWith(QStringLiteral("/usr/lab/")))
            demoPaths << file.first;
    }
    return true;
}
