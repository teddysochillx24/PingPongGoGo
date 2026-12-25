import PingPongGoGoCore
import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var viewModel: AppViewModel
    @EnvironmentObject private var pathService: NetworkPathService
    @EnvironmentObject private var dnsInstaller: DNSProfileInstallerService

    let onNavigateToDNS: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                connectionStatusCard
                healthScoreCard
                quickMetricsGrid
                recommendationsSection
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("PingPongGoGo!")
    }

    private var connectionStatusCard: some View {
        let snap = pathService.snapshot
        return HStack(spacing: 12) {
            Image(systemName: interfaceIcon(snap.interfaceType))
                .font(.title2)
                .foregroundColor(snap.isConnected ? .green : .red)
                .frame(width: 44, height: 44)
                .background((snap.isConnected ? Color.green : Color.red).opacity(0.14))
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 4) {
                Text(interfaceTitle(snap.interfaceType))
                    .font(.headline)
                HStack(spacing: 8) {
                    if let ip = snap.publicIP {
                        Text(ip)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    if let edge = snap.ispName {
                        Text(edge)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }

            Spacer()

            if snap.supportsIPv6 {
                Text("IPv6")
                    .font(.caption2.bold())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.accentColor.opacity(0.15))
                    .foregroundColor(.accentColor)
                    .clipShape(Capsule())
            }
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var healthScoreCard: some View {
        let score = viewModel.healthReport?.score ?? 0
        let hasData = viewModel.pingSummary != nil || !viewModel.dnsResults.isEmpty || viewModel.bufferbloatReport != nil

        return VStack(spacing: 16) {
            ZStack {
                Circle()
                    .stroke(Color.secondary.opacity(0.18), lineWidth: 14)
                    .frame(width: 140, height: 140)

                Circle()
                    .trim(from: 0, to: hasData ? CGFloat(score) / 100.0 : 0)
                    .stroke(scoreColor(score: score, hasData: hasData), style: StrokeStyle(lineWidth: 14, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: 140, height: 140)
                    .animation(.easeOut(duration: 0.5), value: score)

                VStack(spacing: 2) {
                    Text(hasData ? "\(score)" : "--")
                        .font(.system(size: 40, weight: .bold, design: .rounded))
                    Text(hasData ? tierLabel(viewModel.healthReport?.tier) : "Chưa đo")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            if let installed = dnsInstaller.lastInstalledProviderName {
                Label("DNS vừa tạo hồ sơ: \(installed)", systemImage: "checkmark.shield.fill")
                    .font(.caption)
                    .foregroundColor(.green)
            }

            Button {
                Task { await viewModel.runQuickScan() }
            } label: {
                HStack {
                    if viewModel.isQuickScanning {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Image(systemName: "bolt.fill")
                    }
                    Text(viewModel.isQuickScanning ? "Đang quét DNS & Ping..." : "Quét nhanh toàn diện")
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            }
            .buttonStyle(.borderedProminent)
            .disabled(viewModel.isQuickScanning || !pathService.snapshot.isConnected)
        }
        .padding()
        .frame(maxWidth: .infinity)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var quickMetricsGrid: some View {
        let bestDNS = LatencyStatsCalculator.rankDNSResults(viewModel.dnsResults).first?.medianMs
        let pingText = viewModel.pingSummary?.medianMs.map { "\(Int($0.rounded())) ms" } ?? "--"
        let jitterText = viewModel.pingSummary?.jitterMs.map { "\(Int($0.rounded())) ms" } ?? "--"
        let dnsText = bestDNS.map { "\(Int($0.rounded())) ms" } ?? "--"
        let bloatText = viewModel.bufferbloatReport?.grade.rawValue ?? "--"

        return LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            MetricTile(title: "Ping (\(viewModel.selectedTarget.regionCode))", value: pingText, icon: "antenna.radiowaves.left.and.right", color: .blue)
            MetricTile(title: "Jitter", value: jitterText, icon: "waveform.path.ecg", color: .purple)
            MetricTile(title: "DNS tốt nhất", value: dnsText, icon: "network", color: .teal)
            MetricTile(title: "Bufferbloat", value: bloatText, icon: "speedometer", color: .orange)
        }
    }

    private var recommendationsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Chẩn đoán & Gợi ý")
                .font(.headline)

            ForEach(viewModel.recommendations) { item in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Image(systemName: severityIcon(item.severity))
                            .foregroundColor(severityColor(item.severity))
                        Text(item.title)
                            .font(.subheadline.bold())
                        Spacer()
                        if let highlight = item.metricHighlight {
                            Text(highlight)
                                .font(.caption.bold())
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(severityColor(item.severity).opacity(0.15))
                                .foregroundColor(severityColor(item.severity))
                                .clipShape(Capsule())
                        }
                    }

                    Text(item.detail)
                        .font(.caption)
                        .foregroundColor(.secondary)

                    if item.action == .switchDNS {
                        Button("Mở tối ưu DNS") {
                            onNavigateToDNS()
                        }
                        .font(.caption.bold())
                        .padding(.top, 2)
                    }
                }
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.secondarySystemGroupedBackground))
                .clipShape(RoundedRectangle(cornerRadius: 14))
            }
        }
    }

    private func interfaceIcon(_ type: ConnectionInterfaceType) -> String {
        switch type {
        case .wifi: return "wifi"
        case .cellular: return "antenna.radiowaves.left.and.right"
        case .wiredEthernet: return "cable.connector"
        case .other: return "network"
        case .offline: return "wifi.slash"
        }
    }

    private func interfaceTitle(_ type: ConnectionInterfaceType) -> String {
        switch type {
        case .wifi: return "Đang kết nối Wi-Fi"
        case .cellular: return "Đang dùng dữ liệu di động (4G/5G)"
        case .wiredEthernet: return "Kết nối mạng dây (Ethernet)"
        case .other: return "Kết nối mạng khác"
        case .offline: return "Không có kết nối mạng"
        }
    }

    private func scoreColor(score: Int, hasData: Bool) -> Color {
        guard hasData else { return .secondary }
        switch score {
        case 85...100: return .green
        case 70..<85: return .blue
        case 45..<70: return .orange
        default: return .red
        }
    }

    private func tierLabel(_ tier: HealthTier?) -> String {
        switch tier {
        case .excellent: return "Xuất sắc"
        case .good: return "Tốt"
        case .fair: return "Trung bình"
        case .poor: return "Cần cải thiện"
        case nil: return "Chưa đo"
        }
    }

    private func severityIcon(_ severity: DiagnosticSeverity) -> String {
        switch severity {
        case .positive: return "checkmark.circle.fill"
        case .info: return "info.circle.fill"
        case .warning: return "exclamationmark.triangle.fill"
        case .critical: return "xmark.octagon.fill"
        }
    }

    private func severityColor(_ severity: DiagnosticSeverity) -> Color {
        switch severity {
        case .positive: return .green
        case .info: return .blue
        case .warning: return .orange
        case .critical: return .red
        }
    }
}

private struct MetricTile: View {
    let title: String
    let value: String
    let icon: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: icon)
                    .foregroundColor(color)
                Spacer()
            }
            Text(value)
                .font(.title3.bold().monospacedDigit())
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }
}
