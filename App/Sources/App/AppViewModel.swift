import Foundation
import PingPongGoGoCore

@MainActor
final class AppViewModel: ObservableObject {
    let pathService = NetworkPathService()
    let historyStore = HistoryStore()
    let dnsInstaller = DNSProfileInstallerService()

    private let dohService = DoHBenchmarkService()
    private let pingService = TCPPingService()
    private let speedService = SpeedTestService()

    // Quick scan & dashboard
    @Published var isQuickScanning = false
    @Published var healthReport: NetworkHealthReport?
    @Published var recommendations: [DiagnosticRecommendation] = []

    // DNS state
    @Published var isBenchmarkingDNS = false
    @Published var dnsResults: [DNSBenchmarkResult] = []
    @Published var selectedDNSScope: DNSNetworkScope = .allNetworks
    @Published var dnsStatusMessage: String?
    @Published var dnsErrorMessage: String?

    // Gaming stability & ping monitor
    @Published var selectedTarget: GameRegionTarget = GameRegionTarget.defaultTargets[1] // Singapore SEA default
    @Published var pingSamples: [PingSample] = []
    @Published var pingSummary: PingSummary?
    @Published var isPinging = false
    private var pingTask: Task<Void, Never>?

    // Bufferbloat state
    @Published var isTestingBufferbloat = false
    @Published var bufferbloatReport: BufferbloatReport?
    @Published var bufferbloatError: String?

    // Speed test state
    @Published var isTestingSpeed = false
    @Published var speedResult: SpeedTestResult?
    @Published var speedError: String?

    var allDNSProviders: [DNSProvider] {
        DNSProvider.builtInCatalog + historyStore.customProviders
    }

    var rankedDNSProviders: [(provider: DNSProvider, result: DNSBenchmarkResult?)] {
        let lookup = Dictionary(uniqueKeysWithValues: dnsResults.map { ($0.providerID, $0) })
        let rankedIDs = dnsResults.map(\.providerID)

        return allDNSProviders.sorted { lhs, rhs in
            let lhsIdx = rankedIDs.firstIndex(of: lhs.id) ?? Int.max
            let rhsIdx = rankedIDs.firstIndex(of: rhs.id) ?? Int.max
            if lhsIdx != rhsIdx {
                return lhsIdx < rhsIdx
            }
            return lhs.name < rhs.name
        }.map { ($0, lookup[$0.id]) }
    }

    func onAppear() async {
        await pathService.refreshPublicNetworkInfo()
        recomputeDiagnostics()
    }

    func runQuickScan() async {
        guard !isQuickScanning else { return }
        isQuickScanning = true
        defer { isQuickScanning = false }

        await pathService.refreshPublicNetworkInfo()

        // 1. Run DNS benchmark across built-in & custom providers
        dnsResults = await dohService.benchmarkAll(providers: allDNSProviders)

        // 2. Run 8 quick TCP pings to selected game region
        var quickSamples: [PingSample] = []
        for seq in 1...8 {
            let ms = await pingService.probe(host: selectedTarget.host, port: selectedTarget.port)
            quickSamples.append(PingSample(sequence: seq, latencyMs: ms, isTimeout: ms == nil))
            pingSamples = quickSamples
            pingSummary = LatencyStatsCalculator.summarize(samples: quickSamples)
            try? await Task.sleep(nanoseconds: 250_000_000)
        }

        recomputeDiagnostics()

        if let summary = pingSummary {
            let bestDNSName = bestDNSProviderName()
            let record = MeasurementRecord(
                interfaceType: pathService.snapshot.interfaceType,
                activeDNSName: dnsInstaller.lastInstalledProviderName ?? bestDNSName,
                targetName: selectedTarget.name,
                pingSummary: summary,
                bufferbloat: bufferbloatReport,
                speedResult: speedResult,
                healthScore: healthReport?.score
            )
            historyStore.addRecord(record)
        }
    }

    func benchmarkDNS() async {
        guard !isBenchmarkingDNS else { return }
        isBenchmarkingDNS = true
        dnsErrorMessage = nil
        defer { isBenchmarkingDNS = false }

        dnsResults = await dohService.benchmarkAll(providers: allDNSProviders)
        recomputeDiagnostics()
    }

    func applyDNS(provider: DNSProvider) async {
        dnsErrorMessage = nil
        dnsStatusMessage = nil
        do {
            try await dnsInstaller.installProfile(for: provider, scope: selectedDNSScope)
            dnsStatusMessage = "Đã mở hồ sơ DNS \(provider.name) trong Safari. Hãy chọn Cho phép, sau đó vào Cài đặt > Đã tải về hồ sơ để cài đặt."
        } catch {
            dnsErrorMessage = error.localizedDescription
        }
    }

    func addCustomDNS(name: String, protocolType: DNSProtocolType, endpoint: String, addresses: String) {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedEndpoint = endpoint.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty, !trimmedEndpoint.isEmpty else { return }

        let parsedAddresses = addresses
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        let provider = DNSProvider(
            id: "custom-\(UUID().uuidString.prefix(8).lowercased())",
            name: trimmedName,
            subtitle: "DNS tùy chỉnh (\(protocolType.displayName))",
            protocolType: protocolType,
            serverURL: protocolType == .https ? trimmedEndpoint : nil,
            serverName: protocolType == .tls ? trimmedEndpoint : nil,
            serverAddresses: parsedAddresses,
            category: .custom,
            isCustom: true
        )
        historyStore.addCustomProvider(provider)
    }

    func toggleLivePing() {
        if isPinging {
            stopLivePing()
        } else {
            startLivePing()
        }
    }

    func startLivePing() {
        stopLivePing()
        pingSamples = []
        pingSummary = nil
        isPinging = true

        let target = selectedTarget
        pingTask = Task { [weak self] in
            guard let self else { return }
            var seq = 0
            while !Task.isCancelled {
                seq += 1
                let ms = await self.pingService.probe(host: target.host, port: target.port)
                if Task.isCancelled { break }
                let sample = PingSample(sequence: seq, latencyMs: ms, isTimeout: ms == nil)
                self.pingSamples.append(sample)
                if self.pingSamples.count > 40 {
                    self.pingSamples.removeFirst(self.pingSamples.count - 40)
                }
                self.pingSummary = LatencyStatsCalculator.summarize(samples: self.pingSamples)
                self.recomputeDiagnostics()
                try? await Task.sleep(nanoseconds: 700_000_000)
            }
            self.isPinging = false
        }
    }

    func stopLivePing() {
        pingTask?.cancel()
        pingTask = nil
        isPinging = false
    }

    func runBufferbloatTest() async {
        guard !isTestingBufferbloat else { return }
        isTestingBufferbloat = true
        bufferbloatError = nil
        defer { isTestingBufferbloat = false }

        do {
            let report = try await speedService.runBufferbloatTest()
            bufferbloatReport = report
            recomputeDiagnostics()
            historyStore.addRecord(
                MeasurementRecord(
                    interfaceType: pathService.snapshot.interfaceType,
                    activeDNSName: dnsInstaller.lastInstalledProviderName,
                    targetName: "Bufferbloat (1.1.1.1)",
                    pingSummary: pingSummary,
                    bufferbloat: report,
                    speedResult: speedResult,
                    healthScore: healthReport?.score
                )
            )
        } catch {
            bufferbloatError = "Không thể hoàn tất kiểm tra Bufferbloat: \(error.localizedDescription)"
        }
    }

    func runSpeedTest() async {
        guard !isTestingSpeed else { return }
        isTestingSpeed = true
        speedError = nil
        defer { isTestingSpeed = false }

        do {
            await pathService.refreshPublicNetworkInfo()
            let result = try await speedService.runFullSpeedTest()
            speedResult = result
            historyStore.addRecord(
                MeasurementRecord(
                    interfaceType: pathService.snapshot.interfaceType,
                    activeDNSName: dnsInstaller.lastInstalledProviderName,
                    targetName: "Cloudflare Speed",
                    pingSummary: pingSummary,
                    bufferbloat: bufferbloatReport,
                    speedResult: result,
                    healthScore: healthReport?.score
                )
            )
        } catch {
            speedError = "Không thể hoàn tất đo tốc độ: \(error.localizedDescription)"
        }
    }

    func recomputeDiagnostics() {
        let bestDNSMs = LatencyStatsCalculator.rankDNSResults(dnsResults).first?.medianMs
        healthReport = HealthScoreEngine.evaluate(
            ping: pingSummary,
            dnsLatencyMs: bestDNSMs,
            bufferbloat: bufferbloatReport
        )
        recommendations = DiagnosticAdvisor.analyze(
            connection: pathService.snapshot,
            ping: pingSummary,
            dnsResults: dnsResults,
            providers: allDNSProviders,
            bufferbloat: bufferbloatReport
        )
    }

    private func bestDNSProviderName() -> String? {
        guard let topID = LatencyStatsCalculator.rankDNSResults(dnsResults).first(where: \.isReachable)?.providerID else {
            return nil
        }
        return allDNSProviders.first(where: { $0.id == topID })?.name
    }
}
