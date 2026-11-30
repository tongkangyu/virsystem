#include "DeviceManager.h"

// 设备管理器只推进槽位和队列，并通过 DeviceEvent 交给内核更新 PCB 状态。

#include <algorithm>

DeviceManager::DeviceManager()
{
    reset();
}

void DeviceManager::reset()
{
    devices.clear();
    for (int i = 0; i < 2; ++i)
        devices.push_back({QChar('A'), i + 1, -1, 0});
    for (int i = 0; i < 3; ++i)
        devices.push_back({QChar('B'), i + 1, -1, 0});
    for (int i = 0; i < 3; ++i)
        devices.push_back({QChar('C'), i + 1, -1, 0});
    waiters.clear();
}

int DeviceManager::freeSlot(QChar type) const
{
    for (int i = 0; i < static_cast<int>(devices.size()); ++i) {
        if (devices.at(i).type == type && devices.at(i).pid == -1)
            return i;
    }
    return -1;
}

DeviceRequestResult DeviceManager::request(int pid, QChar type, int duration)
{
    const int slot = freeSlot(type);
    if (slot == -1) {
        waiters.push_back({pid, type, duration});
        return {};
    }

    devices[slot].pid = pid;
    devices[slot].remaining = std::max(1, duration);
    return {true, devices[slot].number};
}

int DeviceManager::grantNextWaiter(QChar type, QVector<os::DeviceEvent> &events)
{
    for (auto it = waiters.begin(); it != waiters.end(); ++it) {
        if (it->type != type)
            continue;

        const os::DeviceRequest request = *it;
        waiters.erase(it);
        const int slot = freeSlot(type);
        if (slot == -1) {
            waiters.push_front(request);
            return -1;
        }
        devices[slot].pid = request.pid;
        devices[slot].remaining = std::max(1, request.duration);
        events.append({os::DeviceEvent::Kind::Granted,
                       request.pid,
                       type,
                       devices[slot].number,
                       request.duration});
        return slot;
    }
    return -1;
}

QVector<os::DeviceEvent> DeviceManager::tick()
{
    QVector<os::DeviceEvent> events;
    for (auto &device : devices) {
        if (device.pid == -1)
            continue;
        --device.remaining;
        if (device.remaining > 0)
            continue;

        const int completedPid = device.pid;
        const QChar type = device.type;
        const int slotNumber = device.number;
        device.pid = -1;
        device.remaining = 0;
        events.append({os::DeviceEvent::Kind::Completed, completedPid, type, slotNumber, 0});
        // 同类型等待请求会在刚释放的槽位上立即获得服务。
        grantNextWaiter(type, events);
    }
    return events;
}

QVector<os::DeviceEvent> DeviceManager::cancelProcess(int pid)
{
    QVector<os::DeviceEvent> events;
    waiters.erase(std::remove_if(waiters.begin(), waiters.end(), [pid](const os::DeviceRequest &request) {
                      return request.pid == pid;
                  }),
                  waiters.end());

    for (auto &device : devices) {
        if (device.pid != pid)
            continue;
        const QChar type = device.type;
        device.pid = -1;
        device.remaining = 0;
        // 被杀进程释放的槽位应立即交给同类设备的等待进程。
        grantNextWaiter(type, events);
    }
    return events;
}

QVariantList DeviceManager::rows() const
{
    QVariantList result;
    for (const auto &device : devices) {
        QVariantMap row;
        row[QStringLiteral("type")] = QString(device.type);
        row[QStringLiteral("number")] = device.number;
        row[QStringLiteral("pid")] = device.pid;
        row[QStringLiteral("remaining")] = device.remaining;
        row[QStringLiteral("busy")] = device.pid != -1;
        QStringList waiting;
        for (const auto &request : waiters) {
            if (request.type == device.type)
                waiting << QStringLiteral("P%1").arg(request.pid);
        }
        row[QStringLiteral("waiting")] = waiting.join(QStringLiteral(", "));
        result.append(row);
    }
    return result;
}
