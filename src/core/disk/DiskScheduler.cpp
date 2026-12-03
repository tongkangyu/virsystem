#include "DiskScheduler.h"

// 磁盘调度实验使用独立逻辑磁盘，避免 FAT/Swap 块布局影响算法结果。

#include <QVariantMap>

#include <algorithm>
#include <random>

namespace {

void addMovement(DiskScheduleResult &result, int track)//计算磁头从当前位置走到目标轨道的距离，还要加到总的移动里面
{
    if (!result.trajectory.isEmpty())
        result.totalMovement += std::abs(result.trajectory.last() - track);
    result.trajectory.append(track);
}

QVector<DiskRequest> sortedByTrack(const QVector<DiskRequest> &requests, bool upward)//将track排序
{
    QVector<DiskRequest> sorted = requests;//会捕获upward，当为1，那就是小的在前面，为0那就是大的在前面
    std::sort(sorted.begin(), sorted.end(), [upward](const DiskRequest &lhs, const DiskRequest &rhs) {
        if (lhs.track != rhs.track)
            return upward ? lhs.track < rhs.track : lhs.track > rhs.track;
        return lhs.sequence < rhs.sequence;
    });
    return sorted;
}

} // namespace

QString DiskScheduler::algorithmName(DiskAlgorithm algorithm)
{
    switch (algorithm) {
    case DiskAlgorithm::FCFS:
        return QStringLiteral("FCFS");
    case DiskAlgorithm::SSTF:
        return QStringLiteral("SSTF");
    case DiskAlgorithm::SCAN:
        return QStringLiteral("SCAN");
    case DiskAlgorithm::CSCAN:
        return QStringLiteral("C-SCAN");
    }
    return QStringLiteral("FCFS");
}

DiskAlgorithm DiskScheduler::algorithmFromName(const QString &name)
{
    const QString normalized = name.trimmed().toUpper();
    if (normalized == QStringLiteral("SSTF"))
        return DiskAlgorithm::SSTF;
    if (normalized == QStringLiteral("SCAN"))
        return DiskAlgorithm::SCAN;
    if (normalized == QStringLiteral("C-SCAN") || normalized == QStringLiteral("CSCAN"))
        return DiskAlgorithm::CSCAN;
    return DiskAlgorithm::FCFS;
}

QVector<DiskRequest> DiskScheduler::demoRequests(unsigned seed, int count)//随机生成器，生成用来测试的请求，sequence是容器下标，天然可以作为抵达先后顺序，track是目标到达磁道，就是要随机，可以重复。
{
    std::mt19937 generator(seed);
    std::uniform_int_distribution<int> distribution(0, TrackCount - 1);
    QVector<DiskRequest> result;
    result.reserve(std::max(0, count));
    for (int i = 0; i < count; ++i)
        result.append({i, distribution(generator)});
    return result;
}

DiskScheduleResult DiskScheduler::run(DiskAlgorithm algorithm,
                                      const QVector<DiskRequest> &requests,
                                      int initialHead,
                                      bool upward)
{
    DiskScheduleResult result;
    result.algorithm = algorithm;
    result.initialHead = std::clamp(initialHead, 0, TrackCount - 1);
    result.upward = upward;
    result.requests = requests;
    result.trajectory.append(result.initialHead);

    int directionSplit = -1;
    QVector<DiskRequest> ordered;
    const auto addTurn = [&] {
        addMovement(result, upward ? TrackCount - 1 : 0);
        if (algorithm == DiskAlgorithm::CSCAN) {
            ++result.wraps;
            addMovement(result, upward ? 0 : TrackCount - 1);
        }
    };
    // 四种算法共用同一请求集和初始磁头，结果才具有可比较性。
    if (algorithm == DiskAlgorithm::FCFS) {
        ordered = requests;
    } else if (algorithm == DiskAlgorithm::SSTF) {
        QVector<DiskRequest> remaining = requests;
        int head = result.initialHead;
        while (!remaining.isEmpty()) {
            auto best = remaining.begin();
            //遍历整个请求数组，找到距离当前磁头最近的，暴力O(N^2)，用set等的平衡树可以到达O(NlogN)
            for (auto it = remaining.begin() + 1; it != remaining.end(); ++it) {
                const int distance = std::abs(it->track - head);
                const int bestDistance = std::abs(best->track - head);
                if (distance < bestDistance
                    || (distance == bestDistance && (it->track < best->track
                                                      || (it->track == best->track && it->sequence < best->sequence))))
                    best = it;
            }
            head = best->track;
            ordered.append(*best);
            remaining.erase(best);
        }
    } else {
        //按照请求的磁道大小排序
        const QVector<DiskRequest> sorted = sortedByTrack(requests, upward);
        QVector<DiskRequest> first;
        QVector<DiskRequest> second;
        //确认走向之后，会将初始磁头位置之上或者之下的全部塞到first，余下的塞回到second
        for (const DiskRequest &request : sorted) {
            const bool inFirst = upward ? request.track >= result.initialHead : request.track <= result.initialHead;
            (inFirst ? first : second).append(request);
        }
        ordered = first;
        directionSplit = first.size();
        if (algorithm == DiskAlgorithm::SCAN) {
            std::reverse(second.begin(), second.end());//回程的时候反转接入。
            ordered += second;
        } else {
            ordered += second;//不用掉头，直接接上
        }
    }

    // 端点和回卷点必须等服务完第一组后再写入轨迹，否则会插到最前面并多走一段。
    for (int index = 0; index < static_cast<int>(ordered.size()); ++index) {
        if (index == directionSplit)
            addTurn();
        const DiskRequest &request = ordered.at(index);
        addMovement(result, request.track);
        result.order.append(request.sequence);
    }
    if (!ordered.isEmpty() && directionSplit == static_cast<int>(ordered.size()))
        addTurn();

    if (!requests.isEmpty()) {
        //算平均移动距离
        result.averageMovement = static_cast<double>(result.totalMovement) / requests.size();
        double waitTotal = 0.0;
        int current = result.initialHead;
        int elapsedMovement = 0;
        // 等待时间累积服务路径；SCAN/C-SCAN 的端点与回卷移动同样计入后续请求。每次移动一个磁头，就是模拟一次时间的流逝
        for (int index = 0; index < ordered.size(); ++index) {
            //处理当前断点到达边缘这里的往返的距离
            if (index == directionSplit) {
                const int endpoint = upward ? TrackCount - 1 : 0;
                elapsedMovement += std::abs(endpoint - current);
                current = endpoint;
                //cscan还要回到起点才能扫描，还要再加一段全程
                if (algorithm == DiskAlgorithm::CSCAN) {
                    const int wrapPoint = upward ? 0 : TrackCount - 1;
                    elapsedMovement += std::abs(wrapPoint - current);
                    current = wrapPoint;
                }
            }

            const int targettrack = ordered.at(index).track;
            const int movement = std::abs(targettrack - current);
            waitTotal += elapsedMovement + movement;
            elapsedMovement += movement;
            current = targettrack;
        }
        result.averageWait = waitTotal / requests.size();
    }
    return result;
}

QVariantList DiskScheduleResult::rows() const
{
    QVariantList result;
    int currentHead = initialHead;
    for (int index = 0; index < order.size(); ++index) {
        const int sequence = order.at(index);
        const auto request = std::find_if(requests.cbegin(), requests.cend(), [sequence](const DiskRequest &candidate) {
            return candidate.sequence == sequence;
        });
        if (request == requests.cend())
            continue;
        QVariantMap row;
        row[QStringLiteral("index")] = index + 1;
        row[QStringLiteral("sequence")] = request->sequence;
        row[QStringLiteral("track")] = request->track;
        row[QStringLiteral("head")] = currentHead;
        row[QStringLiteral("movement")] = std::abs(request->track - currentHead);
        row[QStringLiteral("algorithm")] = DiskScheduler::algorithmName(algorithm);
        result.append(row);
        currentHead = request->track;
    }
    return result;
}
