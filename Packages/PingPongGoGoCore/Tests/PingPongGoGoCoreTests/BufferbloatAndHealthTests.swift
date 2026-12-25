import XCTest
@testable import PingPongGoGoCore

final class BufferbloatAndHealthTests: XCTestCase {
    func testBufferbloatGradeBoundaries() {
        XCTAssertEqual(BufferbloatGrader.grade(deltaMs: 0), .aPlus)
        XCTAssertEqual(BufferbloatGrader.grade(deltaMs: 4.9), .aPlus)
        XCTAssertEqual(BufferbloatGrader.grade(deltaMs: 5.0), .a)
        XCTAssertEqual(BufferbloatGrader.grade(deltaMs: 29.9), .a)
        XCTAssertEqual(BufferbloatGrader.grade(deltaMs: 30.0), .b)
        XCTAssertEqual(BufferbloatGrader.grade(deltaMs: 65.0), .c)
        XCTAssertEqual(BufferbloatGrader.grade(deltaMs: 250.0), .d)
        XCTAssertEqual(BufferbloatGrader.grade(deltaMs: 500.0), .f)
    }

    func testBufferbloatEvaluateUsesWorstDelta() {
        let report = BufferbloatGrader.evaluate(
            idlePingMs: 20,
            downloadLoadedPingMs: 35, // +15 (A)
            uploadLoadedPingMs: 110   // +90 (C)
        )
        XCTAssertEqual(report.downloadDeltaMs, 15, accuracy: 0.01)
        XCTAssertEqual(report.uploadDeltaMs, 90, accuracy: 0.01)
        XCTAssertEqual(report.worstDeltaMs, 90, accuracy: 0.01)
        XCTAssertEqual(report.grade, .c)
    }

    func testHealthScoreExcellentConnection() {
        let ping = PingSummary(
            sent: 10,
            received: 10,
            lossPercentage: 0,
            minMs: 14,
            avgMs: 16,
            medianMs: 16,
            maxMs: 19,
            jitterMs: 1.5
        )
        let bloat = BufferbloatGrader.evaluate(idlePingMs: 16, downloadLoadedPingMs: 18, uploadLoadedPingMs: 19)
        let report = HealthScoreEngine.evaluate(ping: ping, dnsLatencyMs: 14, bufferbloat: bloat)

        XCTAssertGreaterThanOrEqual(report.score, 95)
        XCTAssertEqual(report.tier, .excellent)
    }

    func testHealthScoreDegradedConnection() {
        let ping = PingSummary(
            sent: 10,
            received: 8,
            lossPercentage: 20,
            minMs: 90,
            avgMs: 150,
            medianMs: 150,
            maxMs: 260,
            jitterMs: 45
        )
        let bloat = BufferbloatGrader.evaluate(idlePingMs: 150, downloadLoadedPingMs: 420, uploadLoadedPingMs: 600)
        let report = HealthScoreEngine.evaluate(ping: ping, dnsLatencyMs: 180, bufferbloat: bloat)

        XCTAssertLessThan(report.score, 45)
        XCTAssertEqual(report.tier, .poor)
    }

    func testDiagnosticAdvisorFlagsFasterDNSAndBufferbloat() {
        let connection = ConnectionSnapshot(interfaceType: .wifi, isConnected: true)
        let ping = PingSummary(
            sent: 10,
            received: 9,
            lossPercentage: 10,
            minMs: 25,
            avgMs: 40,
            medianMs: 35,
            maxMs: 95,
            jitterMs: 28
        )
        let dnsResults = [
            DNSBenchmarkResult(providerID: "cloudflare-standard", medianMs: 14, minMs: 12, maxMs: 18, jitterMs: 1.2, successRate: 1.0)
        ]
        let bloat = BufferbloatGrader.evaluate(idlePingMs: 30, downloadLoadedPingMs: 150, uploadLoadedPingMs: 260)

        let recs = DiagnosticAdvisor.analyze(
            connection: connection,
            ping: ping,
            dnsResults: dnsResults,
            currentDNSLatencyMs: 70,
            bufferbloat: bloat
        )

        let ids = Set(recs.map(\.id))
        XCTAssertTrue(ids.contains("dns-faster-available"))
        XCTAssertTrue(ids.contains("packet-loss-high"))
        XCTAssertTrue(ids.contains("jitter-high"))
        XCTAssertTrue(ids.contains("bufferbloat-detected"))
    }
}
