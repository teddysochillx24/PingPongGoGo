import Foundation

public enum DiagnosticSeverity: String, Codable, Sendable {
    case positive
    case info
    case warning
    case critical
}

public enum DiagnosticAction: String, Codable, Sendable {
    case switchDNS
    case checkWiFiBand
    case reduceBackgroundLoad
    case testCellular
    case none
}

public struct DiagnosticRecommendation: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let detail: String
    public let severity: DiagnosticSeverity
    public let action: DiagnosticAction
    public let metricHighlight: String?

    public init(
        id: String,
        title: String,
        detail: String,
        severity: DiagnosticSeverity,
        action: DiagnosticAction,
        metricHighlight: String? = nil
    ) {
        self.id = id
        self.title = title
        self.detail = detail
        self.severity = severity
        self.action = action
        self.metricHighlight = metricHighlight
    }
}

public enum DiagnosticAdvisor {
    public static func analyze(
        connection: ConnectionSnapshot?,
        ping: PingSummary?,
        dnsResults: [DNSBenchmarkResult],
        currentDNSLatencyMs: Double? = nil,
        providers: [DNSProvider] = DNSProvider.builtInCatalog,
        bufferbloat: BufferbloatReport? = nil
    ) -> [DiagnosticRecommendation] {
        var recommendations: [DiagnosticRecommendation] = []

        if let connection, !connection.isConnected {
            recommendations.append(
                DiagnosticRecommendation(
                    id: "offline",
                    title: "Thiết bị đang ngoại tuyến",
                    detail: "Không phát hiện kết nối Wi-Fi hoặc dữ liệu di động. Hãy kiểm tra chế độ máy bay hoặc kết nối lại router.",
                    severity: .critical,
                    action: .none
                )
            )
            return recommendations
        }

        // 1. DNS Optimization analysis
        let rankedDNS = LatencyStatsCalculator.rankDNSResults(dnsResults)
        if let fastest = rankedDNS.first, fastest.isReachable, let fastestMs = fastest.medianMs {
            let providerName = providers.first(where: { $0.id == fastest.providerID })?.name ?? fastest.providerID
            if let currentMs = currentDNSLatencyMs, currentMs - fastestMs >= 15 {
                let saved = Int((currentMs - fastestMs).rounded())
                recommendations.append(
                    DiagnosticRecommendation(
                        id: "dns-faster-available",
                        title: "Có thể tăng tốc DNS với \(providerName)",
                        detail: "\(providerName) phản hồi nhanh hơn khoảng \(saved) ms so với mức hiện tại. Chuyển sang DoH giúp mở web và tải tài nguyên ứng dụng mượt hơn.",
                        severity: .warning,
                        action: .switchDNS,
                        metricHighlight: "\(Int(fastestMs.rounded())) ms"
                    )
                )
            } else if fastestMs <= 30 {
                recommendations.append(
                    DiagnosticRecommendation(
                        id: "dns-best-candidate",
                        title: "DNS đề xuất: \(providerName)",
                        detail: "\(providerName) đang đạt độ trễ thấp nhất (\(Int(fastestMs.rounded())) ms) trên mạng hiện tại của bạn.",
                        severity: .positive,
                        action: .switchDNS,
                        metricHighlight: "\(Int(fastestMs.rounded())) ms"
                    )
                )
            }
        }

        // 2. Packet Loss & Jitter analysis
        if let ping, ping.sent > 0 {
            if ping.lossPercentage >= 2.0 {
                let isWiFi = connection?.interfaceType == .wifi
                recommendations.append(
                    DiagnosticRecommendation(
                        id: "packet-loss-high",
                        title: "Phát hiện mất gói tin (Packet Loss)",
                        detail: isWiFi
                            ? "Đang mất \(String(format: "%.1f", ping.lossPercentage))% gói tin trên Wi-Fi. Hãy di chuyển gần router hơn, chuyển sang băng tần 5GHz hoặc thử chuyển sang 4G/5G khi chơi game."
                            : "Đang mất \(String(format: "%.1f", ping.lossPercentage))% gói tin. Sóng di động có thể đang yếu hoặc nghẽn trạm phát.",
                        severity: .critical,
                        action: isWiFi ? .checkWiFiBand : .testCellular,
                        metricHighlight: "\(String(format: "%.1f", ping.lossPercentage))%"
                    )
                )
            }

            if let jitter = ping.jitterMs, jitter >= 20 {
                let isWiFi = connection?.interfaceType == .wifi
                recommendations.append(
                    DiagnosticRecommendation(
                        id: "jitter-high",
                        title: "Độ dao động ping (Jitter) cao",
                        detail: isWiFi
                            ? "Jitter đạt \(Int(jitter.rounded())) ms dễ gây giật khựng trong game. Ưu tiên Wi-Fi 5GHz và tránh nhiễu sóng từ Bluetooth/tường dày."
                            : "Jitter đạt \(Int(jitter.rounded())) ms làm kết nối thiếu ổn định khi chơi game thời gian thực.",
                        severity: .warning,
                        action: isWiFi ? .checkWiFiBand : .none,
                        metricHighlight: "\(Int(jitter.rounded())) ms"
                    )
                )
            }

            if let median = ping.medianMs, median >= 120 {
                recommendations.append(
                    DiagnosticRecommendation(
                        id: "high-latency-routing",
                        title: "Độ trễ cao tới máy chủ mục tiêu",
                        detail: "Ping trung vị đạt \(Int(median.rounded())) ms. Nếu ping nội địa vẫn thấp nhưng khu vực này cao, nguyên nhân chủ yếu đến từ định tuyến quốc tế của nhà mạng hoặc khoảng cách địa lý.",
                        severity: .info,
                        action: .none,
                        metricHighlight: "\(Int(median.rounded())) ms"
                    )
                )
            }
        }

        // 3. Bufferbloat analysis
        if let bloat = bufferbloat {
            switch bloat.grade {
            case .c, .d, .f:
                recommendations.append(
                    DiagnosticRecommendation(
                        id: "bufferbloat-detected",
                        title: "Phát hiện nghẽn hàng đợi mạng (Bufferbloat hạng \(bloat.grade.rawValue))",
                        detail: "Ping tăng thêm +\(Int(bloat.worstDeltaMs.rounded())) ms khi có lưu lượng tải. Tắt sao lưu iCloud, tải cập nhật nền khi chơi game hoặc bật tính năng QoS/SQM trên router Wi-Fi.",
                        severity: bloat.grade == .c ? .warning : .critical,
                        action: .reduceBackgroundLoad,
                        metricHighlight: "+\(Int(bloat.worstDeltaMs.rounded())) ms"
                    )
                )
            case .aPlus, .a:
                recommendations.append(
                    DiagnosticRecommendation(
                        id: "bufferbloat-healthy",
                        title: "Kiểm soát tải mạng tốt (Bufferbloat hạng \(bloat.grade.rawValue))",
                        detail: "Độ trễ gần như không tăng khi mạng đang tải nặng — đường truyền rất phù hợp cho chơi game và gọi video.",
                        severity: .positive,
                        action: .none,
                        metricHighlight: bloat.grade.rawValue
                    )
                )
            case .b:
                recommendations.append(
                    DiagnosticRecommendation(
                        id: "bufferbloat-moderate",
                        title: "Bufferbloat ở mức khá (Hạng B)",
                        detail: "Ping tăng nhẹ +\(Int(bloat.worstDeltaMs.rounded())) ms khi có tải lớn. Hạn chế tải file nặng cùng lúc với chơi game để giữ độ mượt tối đa.",
                        severity: .info,
                        action: .reduceBackgroundLoad,
                        metricHighlight: "+\(Int(bloat.worstDeltaMs.rounded())) ms"
                    )
                )
            }
        }

        // 4. Low Data Mode notice
        if let connection, connection.isConstrained {
            recommendations.append(
                DiagnosticRecommendation(
                    id: "low-data-mode",
                    title: "Chế độ Dữ liệu thấp (Low Data Mode) đang bật",
                    detail: "iOS đang hạn chế tác vụ mạng nền. Điều này có lợi khi chơi game để giảm tải nền, nhưng có thể làm chậm cập nhật tự động.",
                    severity: .info,
                    action: .none
                )
            )
        }

        if recommendations.isEmpty {
            recommendations.append(
                DiagnosticRecommendation(
                    id: "all-healthy",
                    title: "Kết nối mạng đang ổn định",
                    detail: "Chưa phát hiện dấu hiệu mất gói, jitter cao hay nghẽn mạng bất thường.",
                    severity: .positive,
                    action: .none
                )
            )
        }

        return recommendations
    }
}
