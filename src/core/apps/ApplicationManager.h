#pragma once

#include <QVariantList>

#include <vector>

// 维护 QML 应用区的注册信息和窗口打开状态。
class ApplicationManager final
{
public:
    ApplicationManager();

    void reset();
    bool open(const QString &id);
    void close(const QString &id);
    bool isOpen(const QString &id) const;
    QVariantList rows() const;

private:
    struct Application
    {
        QString id;
        QString title;
        QString kind;
        bool open = false;
    };

    std::vector<Application> applications;
};
