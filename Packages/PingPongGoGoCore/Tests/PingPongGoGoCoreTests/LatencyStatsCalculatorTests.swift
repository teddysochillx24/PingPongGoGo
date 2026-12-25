import XCTest
@testable import PingPongGoGoCore

final class LatencyStatsCalculatorTests: XCTestCase {
    func testSummarizeWithMixedSuccessAndTimeout() {
        let samples: [PingSample] = [
            PingSample(sequence: 1, latencyMs: 20),
            PingSample(sequence: 2, latencyMs: 30),
            PingSample(sequence: 3, latencyMs: nil, isTimeout: true),
            PingSample(sequence: 4, latencyMs: 25)
        ]

        let summary = LatencyStatsCalculator.summarize(samples: samples)
        XCTAssertEqual(summary.sent, 4)
        XCTAssertEqual(summary.received, 3)
        XCTAssertEqual(summary.lossPercentage, 25.0, accuracy: 0.01)
        XCTAssertEqual(summary.minMs ?? -1, 20.0, accuracy: 0.01)
        XCTAssertEqual(summary.maxMs ?? -1, 30.0, accuracy: 0.01)
        XCTAssertEqual(summary.avgMs ?? -1, 25.0, accuracy: 0.01)
        XCTAssertEqual(summary.medianMs ?? -1, 25.0, accuracy: 0.01)
        // diffs: |30 - 20| = 10, |25 - 30| = 5 => avg = 7.5
        XCTAssertEqual(summary.jitterMs ?? -1, 7.5, accuracy: 0.01)
    }

    func testSummarizeWithAllTimeouts() {
        let samples = [
            PingSample(sequence: 1, latencyMs: nil, isTimeout: true),
            PingSample(sequence: 2, latencyMs: nil, isTimeout: true)
        ]
        let summary = LatencyStatsCalculator.summarize(samples: samples)
        XCTAssertEqual(summary.sent, 2)
        XCTAssertEqual(summary.received, 0)
        XCTAssertEqual(summary.lossPercentage, 100.0, accuracy: 0.01)
        XCTAssertNil(summary.medianMs)
        XCTAssertNil(summary.jitterMs)
    }

    func testMedianEvenCount() {
        XCTAssertEqual(LatencyStatsCalculator.calculateMedian(values: [40, 10, 20, 30]), 25.0, accuracy: 0.01)
    }

    func testRankDNSResultsPrioritizesReachableAndReliableFastest() {
        let results: [DNSBenchmarkResult] = [
            DNSBenchmarkResult(providerID: "unreachable", medianMs: nil, minMs: nil, maxMs: nil, jitterMs: nil, successRate: 0),
            DNSBenchmarkResult(providerID: "flaky-fast", medianMs: 10, minMs: 8, maxMs: 12, jitterMs: 1, successRate: 0.4),
            DNSBenchmarkResult(providerID: "reliable-slow", medianMs: 45, minMs: 40, maxMs: 50, jitterMs: 2, successRate: 1.0),
            DNSBenchmarkResult(providerID: "reliable-fast", medianMs: 16, minMs: 14, maxMs: 20, jitterMs: 1.5, successRate: 1.0)
        ]

        let ranked = LatencyStatsCalculator.rankDNSResults(results)
        XCTAssertEqual(ranked.map(\.providerID), ["reliable-fast", "reliable-slow", "flaky-fast", "unreachable"])
    }
}
