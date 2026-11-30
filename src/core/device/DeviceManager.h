#pragma once

#include "../SystemTypes.h"

#include <QVector>

#include <deque>
#include <vector>

// 设备请求的即时结果；未获授时请求已进入对应等待队列。
struct DeviceRequestResult
{
    bool granted = false;
    int slotNumber = 0;
};

// A/B/C 设备槽、倒计时和等待队列管理器。
class DeviceManager final
{
public:
    DeviceManager();

    void reset();
    DeviceRequestResult request(int pid, QChar type, int duration);
    QVector<os::DeviceEvent> tick();
    QVector<os::DeviceEvent> cancelProcess(int pid); // 释放该进程占用的设备，并移除其等待请求。
    QVariantList rows() const;

private:
    int freeSlot(QChar type) const;
    int grantNextWaiter(QChar type, QVector<os::DeviceEvent> &events);

    std::vector<os::DeviceSlot> devices;
    std::deque<os::DeviceRequest> waiters;
};
