#include "ApplicationManager.h"

// 应用注册表只维护窗口可见状态，窗口实例本身仍由 QML 管理。

ApplicationManager::ApplicationManager()
{
    reset();
}

void ApplicationManager::reset()
{
    applications = {
        {QStringLiteral("file-manager"), QStringLiteral("文件管理器"), QStringLiteral("文件"), false},
        {QStringLiteral("calculator"), QStringLiteral("计算器"), QStringLiteral("计算"), false},
        {QStringLiteral("cpu-control"), QStringLiteral("CPU 控制台"), QStringLiteral("CPU"), false},
        {QStringLiteral("disk-scheduler"), QStringLiteral("磁盘调度实验"), QStringLiteral("磁盘"), false}
    };
}

bool ApplicationManager::open(const QString &id)
{
    for (Application &application : applications) {
        if (application.id != id)
            continue;
        application.open = true;
        return true;
    }
    return false;
}

void ApplicationManager::close(const QString &id)
{
    for (Application &application : applications) {
        if (application.id == id)
            application.open = false;
    }
}

bool ApplicationManager::isOpen(const QString &id) const
{
    for (const Application &application : applications) {
        if (application.id == id)
            return application.open;
    }
    return false;
}

QVariantList ApplicationManager::rows() const
{
    QVariantList result;
    for (const Application &application : applications) {
        QVariantMap row;
        row[QStringLiteral("id")] = application.id;
        row[QStringLiteral("title")] = application.title;
        row[QStringLiteral("kind")] = application.kind;
        row[QStringLiteral("open")] = application.open;
        result.append(row);
    }
    return result;
}
