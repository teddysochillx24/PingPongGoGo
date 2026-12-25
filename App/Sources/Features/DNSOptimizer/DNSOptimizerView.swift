import PingPongGoGoCore
import SwiftUI

struct DNSOptimizerView: View {
    @EnvironmentObject private var viewModel: AppViewModel
    @State private var showAddCustomSheet = false

    var body: some View {
        List {
            Section {
                Picker("Phạm vi áp dụng DNS", selection: $viewModel.selectedDNSScope) {
                    Text("Tất cả mạng").tag(DNSNetworkScope.allNetworks)
                    Text("Chỉ Wi-Fi").tag(DNSNetworkScope.wifiOnly)
                    Text("Chỉ 4G/5G").tag(DNSNetworkScope.cellularOnly)
                }
                .pickerStyle(.segmented)

                Button {
                    Task { await viewModel.benchmarkDNS() }
                } label: {
                    HStack {
                        if viewModel.isBenchmarkingDNS {
                            ProgressView()
                        } else {
                            Image(systemName: "timer")
                        }
                        Text(viewModel.isBenchmarkingDNS ? "Đang đo độ trễ DoH thực tế..." : "Đo tốc độ tất cả máy chủ DNS")
                            .fontWeight(.semibold)
                    }
                    .frame(maxWidth: .infinity)
                }
                .disabled(viewModel.isBenchmarkingDNS)
            } header: {
                Text("Tối ưu DNS mã hóa (DoH / DoT)")
            } footer: {
                Text("Ứng dụng gửi truy vấn DNS thật (RFC 8484) từ mạng hiện tại của bạn để xếp hạng máy chủ phản hồi nhanh nhất.")
            }

            if let status = viewModel.dnsStatusMessage {
                Section {
                    Label(status, systemImage: "checkmark.circle.fill")
                        .font(.footnote)
                        .foregroundColor(.green)
                }
            }

            if let error = viewModel.dnsErrorMessage {
                Section {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote)
                        .foregroundColor(.red)
                }
            }

            Section("Danh sách máy chủ DNS") {
                ForEach(Array(viewModel.rankedDNSProviders.enumerated()), id: \.element.provider.id) { index, item in
                    DNSProviderRow(
                        provider: item.provider,
                        result: item.result,
                        isTopRanked: index == 0 && (item.result?.isReachable ?? false),
                        onApply: {
                            Task { await viewModel.applyDNS(provider: item.provider) }
                        }
                    )
                }
            }

            Section("Cách kích hoạt hồ sơ DNS trên iOS ($0)") {
                VStack(alignment: .leading, spacing: 8) {
                    Text("1. Bấm Áp dụng bên cạnh DNS nhanh nhất -> chọn Cho phép khi Safari tải hồ sơ.")
                    Text("2. Mở Cài đặt iPhone/iPad > Đã tải về hồ sơ > Cài đặt.")
                    Text("3. Kiểm tra lại tại Cài đặt > Cài đặt chung > Quản lý VPN & Thiết bị > DNS.")
                }
                .font(.caption)
                .foregroundColor(.secondary)
                .padding(.vertical, 4)
            }
        }
        .navigationTitle("DNS Thông minh")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    showAddCustomSheet = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Thêm DNS tùy chỉnh")
            }
        }
        .sheet(isPresented: $showAddCustomSheet) {
            AddCustomDNSSheet { name, proto, endpoint, addresses in
                viewModel.addCustomDNS(name: name, protocolType: proto, endpoint: endpoint, addresses: addresses)
            }
        }
    }
}

private struct DNSProviderRow: View {
    let provider: DNSProvider
    let result: DNSBenchmarkResult?
    let isTopRanked: Bool
    let onApply: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(provider.name)
                            .font(.subheadline.bold())
                        if isTopRanked {
                            Text("NHANH NHẤT")
                                .font(.system(size: 10, weight: .bold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.green.opacity(0.18))
                                .foregroundColor(.green)
                                .clipShape(Capsule())
                        }
                    }

                    Text(provider.subtitle)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Spacer()

                if let result {
                    if let ms = result.medianMs {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("\(Int(ms.rounded())) ms")
                                .font(.headline.monospacedDigit())
                                .foregroundColor(latencyColor(ms))
                            if let jitter = result.jitterMs {
                                Text("±\(Int(jitter.rounded())) ms")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                        }
                    } else {
                        Text("Lỗi")
                            .font(.caption.bold())
                            .foregroundColor(.red)
                    }
                }
            }

            HStack {
                Text(categoryBadge(provider.category))
                    .font(.caption2)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.secondary.opacity(0.14))
                    .clipShape(Capsule())

                Spacer()

                Button("Áp dụng") {
                    onApply()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }
        }
        .padding(.vertical, 4)
    }

    private func latencyColor(_ ms: Double) -> Color {
        switch ms {
        case ..<25: return .green
        case 25..<60: return .blue
        case 60..<120: return .orange
        default: return .red
        }
    }

    private func categoryBadge(_ category: DNSCategory) -> String {
        switch category {
        case .speed: return "Tốc độ"
        case .adBlock: return "Chặn quảng cáo"
        case .security: return "Bảo mật"
        case .custom: return "Tùy chỉnh"
        }
    }
}

private struct AddCustomDNSSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var protocolType: DNSProtocolType = .https
    @State private var endpoint = ""
    @State private var addresses = ""

    let onSave: (String, DNSProtocolType, String, String) -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section("Thông tin máy chủ") {
                    TextField("Tên hiển thị (VD: NextDNS Cá nhân)", text: $name)
                    Picker("Giao thức", selection: $protocolType) {
                        ForEach(DNSProtocolType.allCases, id: \.self) { proto in
                            Text(proto.displayName).tag(proto)
                        }
                    }
                    TextField(
                        protocolType == .https ? "URL DoH (https://...)" : "Hostname DoT (dns.nextdns.io)",
                        text: $endpoint
                    )
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    TextField("IP dự phòng (ngăn cách bằng dấu phẩy, tùy chọn)", text: $addresses)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
            }
            .navigationTitle("Thêm DNS tùy chỉnh")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Hủy") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") {
                        onSave(name, protocolType, endpoint, addresses)
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || endpoint.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}
