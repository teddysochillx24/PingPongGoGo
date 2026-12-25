import Foundation

public enum LatencyStatsCalculator {
    public static func summarize(samples: [PingSample]) -> PingSummary {
        let sent = samples.count
        let successful = samples.compactMap { sample -> Double? in
            guard !sample.isTimeout, let value = sample.latencyMs, value.isFinite, value >= 0 else {
                return nil
            }
            return value
        }

        let received = successful.count
        let lossPercentage: Double = sent == 0 ? 0 : (Double(sent - received) / Double(sent)) * 100.0

        guard !successful.isEmpty else {
            return PingSummary(
                sent: sent,
                received: 0,
                lossPercentage: lossPercentage,
                minMs: nil,
                avgMs: nil,
                medianMs: nil,
                maxMs: nil,
                jitterMs: nil
            )
        }

        let minValue = successful.min()
        let maxValue = successful.max()
        let avgValue = successful.reduce(0, +) / Double(successful.count)
        let medianValue = calculateMedian(values: successful)
        let jitterValue = calculateJitter(latencies: successful)

        return PingSummary(
            sent: sent,
            received: received,
            lossPercentage: lossPercentage,
            minMs: minValue,
            avgMs: avgValue,
            medianMs: medianValue,
            maxMs: maxValue,
            jitterMs: jitterValue
        )
    }

    public static func calculateMedian(values: [Double]) -> Double {
        let sorted = values.filter { $0.isFinite }.sorted()
        guard !sorted.isEmpty else { return 0 }
        let mid = sorted.count / 2
        if sorted.count % 2 == 0 {
            return (sorted[mid - 1] + sorted[mid]) / 2.0
        } else {
            return sorted[mid]
        }
    }

    /// Mean absolute difference between consecutive latency samples.
    public static func calculateJitter(latencies: [Double]) -> Double {
        let valid = latencies.filter { $0.isFinite && $0 >= 0 }
        guard valid.count >= 2 else { return 0 }

        var totalDiff = 0.0
        for index in 1..<valid.count {
            totalDiff += abs(valid[index] - valid[index - 1])
        }
        return totalDiff / Double(valid.count - 1)
    }

    /// Ranks DNS benchmark results: reachable providers first (higher reliability, then lower median latency, then lower jitter).
    public static func rankDNSResults(_ results: [DNSBenchmarkResult]) -> [DNSBenchmarkResult] {
        results.sorted { lhs, rhs in
            if lhs.isReachable != rhs.isReachable {
                return lhs.isReachable
            }
            guard let lhsMedian = lhs.medianMs, let rhsMedian = rhs.medianMs else {
                return lhs.successRate > rhs.successRate
            }
            let lhsReliable = lhs.successRate >= 0.8
            let rhsReliable = rhs.successRate >= 0.8
            if lhsReliable != rhsReliable {
                return lhsReliable
            }
            if abs(lhsMedian - rhsMedian) > 0.5 {
                return lhsMedian < rhsMedian
            }
            let lhsJitter = lhs.jitterMs ?? .greatestFiniteMagnitude
            let rhsJitter = rhs.jitterMs ?? .greatestFiniteMagnitude
            return lhsJitter < rhsJitter
        }
    }
}
