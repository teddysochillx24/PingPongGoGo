import Foundation
import PingPongGoGoCore

final class SpeedTestService: Sendable {
    private let session: URLSession
    private let pingService = TCPPingService()

    init() {
        let config = URLSessionConfiguration.ephemeral
        config.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        config.urlCache = nil
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 25
        self.session = URLSession(configuration: config)
    }

    func measureDownloadMbps(bytes: Int = 10_000_000) async throws -> Double {
        guard let url = URL(string: "https://speed.cloudflare.com/__down?bytes=\(bytes)") else {
            throw URLError(.badURL)
        }
        let start = CFAbsoluteTimeGetCurrent()
        let (data, response) = try await session.data(from: url)
        let elapsed = max(0.001, CFAbsoluteTimeGetCurrent() - start)

        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        let bits = Double(data.count) * 8.0
        return (bits / elapsed) / 1_000_000.0
    }

    func measureUploadMbps(bytes: Int = 3_000_000) async throws -> Double {
        guard let url = URL(string: "https://speed.cloudflare.com/__up") else {
            throw URLError(.badURL)
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
        let payload = Data(repeating: 0x50, count: bytes)

        let start = CFAbsoluteTimeGetCurrent()
        let (_, response) = try await session.upload(for: request, from: payload)
        let elapsed = max(0.001, CFAbsoluteTimeGetCurrent() - start)

        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        let bits = Double(bytes) * 8.0
        return (bits / elapsed) / 1_000_000.0
    }

    func runFullSpeedTest() async throws -> SpeedTestResult {
        var samples: [Double] = []
        for _ in 0..<5 {
            if let ms = await pingService.probe(host: "speed.cloudflare.com", port: 443) {
                samples.append(ms)
            }
        }
        let medianPing = samples.isEmpty ? 0 : LatencyStatsCalculator.calculateMedian(values: samples)
        let jitter = LatencyStatsCalculator.calculateJitter(latencies: samples)

        let downloadMbps = try await measureDownloadMbps()
        let uploadMbps = try await measureUploadMbps()

        return SpeedTestResult(
            downloadMbps: downloadMbps,
            uploadMbps: uploadMbps,
            latencyMs: medianPing,
            jitterMs: jitter
        )
    }

    func runBufferbloatTest(probeHost: String = "1.1.1.1") async throws -> BufferbloatReport {
        // Phase 1: Idle latency
        let idleSamples = await collectProbes(host: probeHost, count: 6, intervalNs: 350_000_000)
        let idlePing = LatencyStatsCalculator.calculateMedian(values: idleSamples)

        // Phase 2: Download-loaded latency
        let downloadLoadedSamples = await probeDuringLoad(host: probeHost) {
            _ = try? await self.measureDownloadMbps(bytes: 15_000_000)
        }
        let downloadPing = downloadLoadedSamples.isEmpty
            ? idlePing
            : LatencyStatsCalculator.calculateMedian(values: downloadLoadedSamples)

        // Phase 3: Upload-loaded latency
        let uploadLoadedSamples = await probeDuringLoad(host: probeHost) {
            _ = try? await self.measureUploadMbps(bytes: 4_000_000)
        }
        let uploadPing = uploadLoadedSamples.isEmpty
            ? idlePing
            : LatencyStatsCalculator.calculateMedian(values: uploadLoadedSamples)

        return BufferbloatGrader.evaluate(
            idlePingMs: idlePing,
            downloadLoadedPingMs: downloadPing,
            uploadLoadedPingMs: uploadPing
        )
    }

    private func collectProbes(host: String, count: Int, intervalNs: UInt64) async -> [Double] {
        var results: [Double] = []
        for _ in 0..<count {
            if let ms = await pingService.probe(host: host, port: 443) {
                results.append(ms)
            }
            try? await Task.sleep(nanoseconds: intervalNs)
        }
        return results
    }

    private func probeDuringLoad(host: String, loadOperation: @escaping @Sendable () async -> Void) async -> [Double] {
        let loadTask = Task {
            await loadOperation()
        }
        var loadedSamples: [Double] = []
        for _ in 0..<8 {
            if loadTask.isCancelled { break }
            if let ms = await pingService.probe(host: host, port: 443) {
                loadedSamples.append(ms)
            }
            try? await Task.sleep(nanoseconds: 250_000_000)
        }
        _ = await loadTask.result
        return loadedSamples
    }
}
