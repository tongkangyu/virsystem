#include "DiskScheduler.h"

// 磁盘调度实验使用独立逻辑磁盘，避免 FAT/Swap 块布局影响算法结果。

#include <QVariantMap>

#include <algorithm>
#include <random>

namespace {

void addMovement(DiskScheduleResult &result, int track)
{
    if (!result.trajectory.isEmpty())
        result.totalMovement += std::abs(result.trajectory.last() - track);
    result.trajectory.append(track);
}

QVector<DiskRequest> sortedByTrack(const QVector<DiskRequest> &requests, bool upward)
{
    QVector<DiskRequest> sorted = requests;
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

QVector<DiskRequest> DiskScheduler::demoRequests(unsigned seed, int count)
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
    // 四种算法共用同一请求集和初始磁头，结果才具有可比较性。
    if (algorithm == DiskAlgorithm::FCFS) {
        ordered = requests;
    } else if (algorithm == DiskAlgorithm::SSTF) {
        QVector<DiskRequest> remaining = requests;
        int head = result.initialHead;
        while (!remaining.isEmpty()) {
            auto best = remaining.begin();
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
        const QVector<DiskRequest> sorted = sortedByTrack(requests, upward);
        QVector<DiskRequest> first;
        QVector<DiskRequest> second;
        for (const DiskRequest &request : sorted) {
            const bool inFirst = upward ? request.track >= result.initialHead : request.track <= result.initialHead;
            (inFirst ? first : second).append(request);
        }
        ordered = first;
        directionSplit = first.size();
        if (algorithm == DiskAlgorithm::SCAN) {
            addMovement(result, upward ? TrackCount - 1 : 0);
            std::reverse(second.begin(), second.end());
            ordered += second;
        } else {
            addMovement(result, upward ? TrackCount - 1 : 0);
            ++result.wraps;
            addMovement(result, upward ? 0 : TrackCount - 1);
            ordered += second;
        }
    }

    int head = result.initialHead;
    for (const DiskRequest &request : ordered) {
        addMovement(result, request.track);
        result.order.append(request.sequence);
        head = request.track;
    }

    if (!requests.isEmpty()) {
        result.averageMovement = static_cast<double>(result.totalMovement) / requests.size();
        double waitTotal = 0.0;
        int current = result.initialHead;
        int elapsedMovement = 0;
        // 等待时间累积服务路径；SCAN/C-SCAN 的端点与回卷移动同样计入后续请求。
        for (int index = 0; index < ordered.size(); ++index) {
            if (index == directionSplit) {
                const int endpoint = upward ? TrackCount - 1 : 0;
                elapsedMovement += std::abs(endpoint - current);
                current = endpoint;
                if (algorithm == DiskAlgorithm::CSCAN) {
                    const int wrapPoint = upward ? 0 : TrackCount - 1;
                    elapsedMovement += std::abs(wrapPoint - current);
                    current = wrapPoint;
                }
            }

            const int sequence = ordered.at(index).sequence;
            const auto it = std::find_if(requests.cbegin(), requests.cend(), [sequence](const DiskRequest &request) {
                return request.sequence == sequence;
            });
            if (it == requests.cend())
                continue;
            const int movement = std::abs(it->track - current);
            waitTotal += elapsedMovement + movement;
            elapsedMovement += movement;
            current = it->track;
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
