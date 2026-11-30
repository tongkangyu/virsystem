#pragma once

#include <QVariantList>
#include <QVector>

// 磁盘调度实验使用的四种经典算法，独立于 FAT/Swap 物理磁盘。
enum class DiskAlgorithm {
    FCFS,
    SSTF,
    SCAN,
    CSCAN
};

struct DiskRequest
{
    int sequence = 0;
    int track = 0;
};

// 单次算法执行结果，包含服务顺序、轨迹和统计值，供 QML 回放。
struct DiskScheduleResult
{
    DiskAlgorithm algorithm = DiskAlgorithm::FCFS;
    int initialHead = 0;
    bool upward = true;
    QVector<DiskRequest> requests;
    QVector<int> order;
    QVector<int> trajectory;
    int totalMovement = 0;
    int wraps = 0;
    double averageMovement = 0.0;
    double averageWait = 0.0;

    QVariantList rows() const;
};

class DiskScheduler final
{
public:
    static constexpr int TrackCount = 1500;
    static constexpr int DemoRequestCount = 400;

    static QString algorithmName(DiskAlgorithm algorithm);
    static DiskAlgorithm algorithmFromName(const QString &name);
    static QVector<DiskRequest> demoRequests(unsigned seed = 20260804u,
                                              int count = DemoRequestCount);
    static DiskScheduleResult run(DiskAlgorithm algorithm,
                                  const QVector<DiskRequest> &requests,
                                  int initialHead,
                                  bool upward);
};
