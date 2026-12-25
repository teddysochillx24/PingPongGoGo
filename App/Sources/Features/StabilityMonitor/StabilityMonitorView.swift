import Charts
import PingPongGoGoCore
import SwiftUI

struct StabilityMonitorView: View {
    @EnvironmentObject private var viewModel: AppViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                regionSelectorCard
                livePingChartCard
                bufferbloatCard
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Game & Độ ổn định")
        .onDisappear {
            viewModel.stopLivePing()
        }
    }

    private var regionSelectorCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Cụm máy chủ mục tiêu")
                .font(.headline)

            Picker("Cụm máy chủ", selection: $viewModel.selectedTarget) {
                ForEach(GameRegionTarget.defaultTargets) { target in
                    Text("\(target.regionCode) — \(target.name)").tag(target)
                }
            }
            .pickerStyle(.menu)

            Button {
                viewModel.toggleLivePing()
            } label: {
                HStack {
                    Image(systemName: viewModel.isPinging ? "stop.fill" : "play.fill")
                    Text(viewModel.isPinging ? "Dừng theo dõi Ping" : "Bắt đầu theo dõi Ping trực tiếp")
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
            }
            .buttonStyle(.borderedProminent)
            .tint(viewModel.isPinging ? .red : .accentColor)
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var livePingChartCard: some View {
        let validSamples = viewModel.pingSamples.filter { $0.latencyMs != nil }

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Biểu đồ Ping thời gian thực")
                    .font(.headline)
                Spacer()
                if let last = viewModel.pingSamples.last?.latencyMs {
                    Text("\(Int(last.rounded())) ms")
                        .font(.headline.monospacedDigit())
                        .foregroundColor(.accentColor)
                }
            }

            if validSamples.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "waveform.path.ecg")
                        .font(.largeTitle)
                        .foregroundColor(.secondary)
                    Text("Bấm Bắt đầu để theo dõi Ping, Jitter và Packet Loss.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 160)
            } else {
                Chart(validSamples) { sample in
                    if let ms = sample.latencyMs {
                        AreaMark(
                            x: .value("Gói", sample.sequence),
                            y: .value("Ping (ms)", ms)
                        )
                        .foregroundStyle(Color.accentColor.opacity(0.18))

                        LineMark(
                            x: .value("Gói", sample.sequence),
                            y: .value("Ping (ms)", ms)
                        )
                        .foregroundStyle(Color.accentColor)
                        .interpolationMethod(.catmullRom)
                    }
                }
                .chartYAxisLabel("ms")
                .frame(height: 180)
            }

            if let summary = viewModel.pingSummary {
                HStack(spacing: 12) {
                    StatMiniBox(label: "Trung vị", value: formatMs(summary.medianMs))
                    StatMiniBox(label: "Jitter", value: formatMs(summary.jitterMs))
                    StatMiniBox(label: "Mất gói", value: String(format: "%.1f%%", summary.lossPercentage))
                    StatMiniBox(label: "Max", value: formatMs(summary.maxMs))
                }
            }
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var bufferbloatCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Kiểm tra Bufferbloat")
                        .font(.headline)
                    Text("Đo độ tăng ping khi mạng đang tải nặng")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
                if let report = viewModel.bufferbloatReport {
                    Text(report.grade.rawValue)
                        .font(.title2.bold())
                        .frame(width: 48, height: 48)
                        .background(gradeColor(report.grade).opacity(0.18))
                        .foregroundColor(gradeColor(report.grade))
                        .clipShape(Circle())
                }
            }

            if let report = viewModel.bufferbloatReport {
                HStack(spacing: 12) {
                    StatMiniBox(label: "Nhàn rỗi", value: "\(Int(report.idlePingMs.rounded())) ms")
                    StatMiniBox(label: "Khi tải xuống", value: "+\(Int(report.downloadDeltaMs.rounded())) ms")
                    StatMiniBox(label: "Khi tải lên", value: "+\(Int(report.uploadDeltaMs.rounded())) ms")
                }
            }

            if let error = viewModel.bufferbloatError {
                Text(error)
                    .font(.caption)
                    .foregroundColor(.red)
            }

            Button {
                Task { await viewModel.runBufferbloatTest() }
            } label: {
                HStack {
                    if viewModel.isTestingBufferbloat {
                        ProgressView()
                    } else {
                        Image(systemName: "gauge.with.needle.fill")
                    }
                    Text(viewModel.isTestingBufferbloat ? "Đang kiểm tra tải mạng..." : "Chạy bài test Bufferbloat")
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
            .buttonStyle(.bordered)
            .disabled(viewModel.isTestingBufferbloat)
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func formatMs(_ value: Double?) -> String {
        guard let value else { return "--" }
        return "\(Int(value.rounded())) ms"
    }

    private func gradeColor(_ grade: BufferbloatGrade) -> Color {
        switch grade {
        case .aPlus, .a: return .green
        case .b: return .blue
        case .c: return .orange
        case .d, .f: return .red
        }
    }
}

private struct StatMiniBox: View {
    let label: String
    let value: String

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.subheadline.bold().monospacedDigit())
            Text(label)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(Color(.tertiarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}
