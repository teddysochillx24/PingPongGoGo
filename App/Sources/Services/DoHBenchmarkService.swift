import Foundation
import PingPongGoGoCore

final class DoHBenchmarkService: Sendable {
    private let session: URLSession
    private let probeDomains = ["cloudflare.com", "vnexpress.net", "apple.com", "github.com"]

    init() {
        let config = URLSessionConfiguration.ephemeral
        config.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        config.urlCache = nil
        config.timeoutIntervalForRequest = 4.0
        config.timeoutIntervalForResource = 5.0
        self.session = URLSession(configuration: config)
    }

    func benchmark(provider: DNSProvider) async -> DNSBenchmarkResult {
        guard let urlString = provider.serverURL, let url = URL(string: urlString) else {
            return DNSBenchmarkResult(
                providerID: provider.id,
                medianMs: nil,
                minMs: nil,
                maxMs: nil,
                jitterMs: nil,
                successRate: 0,
                errorMessage: "Không có đường dẫn DoH hợp lệ"
            )
        }

        // Warm-up query to establish TLS session before timed rounds
        _ = await singleQuery(url: url, domain: "example.com")

        var latencies: [Double] = []
        var lastError: String?

        for domain in probeDomains {
            switch await singleQuery(url: url, domain: domain) {
            case .success(let ms):
                latencies.append(ms)
            case .failure(let error):
                lastError = error.localizedDescription
            }
        }

        let successRate = Double(latencies.count) / Double(probeDomains.count)
        guard !latencies.isEmpty else {
            return DNSBenchmarkResult(
                providerID: provider.id,
                medianMs: nil,
                minMs: nil,
                maxMs: nil,
                jitterMs: nil,
                successRate: 0,
                errorMessage: lastError ?? "Không thể kết nối máy chủ DNS"
            )
        }

        return DNSBenchmarkResult(
            providerID: provider.id,
            medianMs: LatencyStatsCalculator.calculateMedian(values: latencies),
            minMs: latencies.min(),
            maxMs: latencies.max(),
            jitterMs: LatencyStatsCalculator.calculateJitter(latencies: latencies),
            successRate: successRate,
            errorMessage: nil
        )
    }

    func benchmarkAll(providers: [DNSProvider]) async -> [DNSBenchmarkResult] {
        await withTaskGroup(of: DNSBenchmarkResult.self) { group in
            for provider in providers {
                group.addTask {
                    await self.benchmark(provider: provider)
                }
            }
            var collected: [DNSBenchmarkResult] = []
            for await result in group {
                collected.append(result)
            }
            return LatencyStatsCalculator.rankDNSResults(collected)
        }
    }

    private func singleQuery(url: URL, domain: String) async -> Result<Double, Error> {
        do {
            let wireQuery = try DNSWireQueryBuilder.buildAQuery(
                domain: domain,
                transactionID: UInt16.random(in: 1...UInt16.max)
            )
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.httpBody = wireQuery
            request.setValue("application/dns-message", forHTTPHeaderField: "Content-Type")
            request.setValue("application/dns-message", forHTTPHeaderField: "Accept")

            let start = CFAbsoluteTimeGetCurrent()
            let (data, response) = try await session.data(for: request)
            let elapsedMs = (CFAbsoluteTimeGetCurrent() - start) * 1000.0

            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                throw URLError(.badServerResponse)
            }
            let header = try DNSWireQueryBuilder.parseHeader(from: data)
            guard header.isNoError else {
                throw URLError(.cannotParseResponse)
            }
            return .success(elapsedMs)
        } catch {
            return .failure(error)
        }
    }
}
