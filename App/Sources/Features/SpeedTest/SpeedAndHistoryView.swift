import PingPongGoGoCore
import SwiftUI

struct SpeedAndHistoryView: View {
    @EnvironmentObject private var viewModel: AppViewModel
    @EnvironmentObject private var pathService: NetworkPathService
    @EnvironmentObject private var historyStore: HistoryStore

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                speedTestCard
                networkDetailsCard
                historySection
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Tốc độ & Lịch sử")
    }

    private var speedTestCard: some View {
        VStack(spacing: 14) {
            HStack(spacing: 16) {
                VStack(spacing: 4) {
                    Label("Tải xuống", systemImage: "arrow.down.circle.fill")
                        .font(.caption)
                        .foregroundColor(.blue)
                    Text(formatMbps(viewModel.speedResult?.downloadMbps))
                        .font(.title2.bold().monospacedDigit())
                    Text("Mbps")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)

                Divider()
                    .frame(height: 50)

                VStack(spacing: 4) {
                    Label("Tải lên", systemImage: "arrow.up.circle.fill")
                        .font(.caption)
                        .foregroundColor(.purple)
                    Text(formatMbps(viewModel.speedResult?.uploadMbps))
                        .font(.title2.bold().monospacedDigit())
                    Text("Mbps")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)
            }

            if let result = viewModel.speedResult {
                HStack(spacing: 16) {
                    Text("Ping: \(Int(result.latencyMs.rounded())) ms")
                    Text("Jitter: \(Int(result.jitterMs.rounded())) ms")
                }
                .font(.caption)
                .foregroundColor(.secondary)
            }

            if let error = viewModel.speedError {
                Text(error)
                    .font(.caption)
                    .foregroundColor(.red)
            }

            Button {
                Task { await viewModel.runSpeedTest() }
            } label: {
                HStack {
                    if viewModel.isTestingSpeed {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Image(systemName: "speedometer")
                    }
                    Text(viewModel.isTestingSpeed ? "Đang đo tốc độ..." : "Đo tốc độ kết nối")
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
            }
            .buttonStyle(.borderedProminent)
            .disabled(viewModel.isTestingSpeed || !pathService.snapshot.isConnected)
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var networkDetailsCard: some View {
        let snap = pathService.snapshot
        return VStack(alignment: .leading, spacing: 10) {
            Text("Thông tin kết nối")
                .font(.headline)

            DetailRow(label: "Giao diện", value: snap.interfaceType.rawValue.uppercased())
            DetailRow(label: "IP công khai", value: snap.publicIP ?? "Đang kiểm tra...")
            DetailRow(label: "Điểm nút Cloudflare", value: snap.ispName ?? "--")
            DetailRow(label: "Hỗ trợ IPv4 / IPv6", value: "\(snap.supportsIPv4 ? "IPv4" : "-") / \(snap.supportsIPv6 ? "IPv6" : "-")")
            DetailRow(label: "Chế độ dữ liệu thấp", value: snap.isConstrained ? "Đang bật" : "Tắt")
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var historySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Lịch sử đo gần đây")
                    .font(.headline)
                Spacer()
                if !historyStore.records.isEmpty {
                    Button("Xóa lịch sử", role: .destructive) {
                        historyStore.clearRecords()
                    }
                    .font(.caption)
                }
            }

            if historyStore.records.isEmpty {
                Text("Chưa có lịch sử đo. Hãy chạy Quét nhanh, Bufferbloat hoặc Đo tốc độ để so sánh kết quả trước & sau khi tối ưu.")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            } else {
                ForEach(historyStore.records) { record in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(record.targetName ?? "Quét mạng")
                                .font(.subheadline.bold())
                            Spacer()
                            Text(record.createdAt, style: .time)
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }

                        HStack(spacing: 12) {
                            if let score = record.healthScore {
                                Text("Điểm: \(score)")
                            }
                            if let ping = record.pingSummary?.medianMs {
                                Text("Ping: \(Int(ping.rounded()))ms")
                            }
                            if let speed = record.speedResult {
                                Text(String(format: "↓%.1f / ↑%.1f Mbps", speed.downloadMbps, speed.uploadMbps))
                            }
                            if let bloat = record.bufferbloat {
                                Text("Bloat: \(bloat.grade.rawValue)")
                            }
                        }
                        .font(.caption)
                        .foregroundColor(.secondary)
                    }
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(.secondarySystemGroupedBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                }
            }
        }
    }

    private func formatMbps(_ value: Double?) -> String {
        guard let value else { return "--" }
        return String(format: "%.1f", value)
    }
}

private struct DetailRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack {
            Text(label)
                .font(.caption)
                .foregroundColor(.secondary)
            Spacer()
            Text(value)
                .font(.caption.bold())
        }
    }
}
