import Foundation

public enum DNSProtocolType: String, Codable, CaseIterable, Sendable {
    case https = "HTTPS"
    case tls = "TLS"

    public var displayName: String {
        switch self {
        case .https: return "DoH (HTTPS)"
        case .tls: return "DoT (TLS)"
        }
    }
}

public enum DNSCategory: String, Codable, CaseIterable, Sendable {
    case speed
    case adBlock
    case security
    case custom
}

public enum DNSNetworkScope: String, Codable, CaseIterable, Sendable {
    case allNetworks
    case wifiOnly
    case cellularOnly
}

public struct DNSProvider: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let subtitle: String
    public let protocolType: DNSProtocolType
    public let serverURL: String?
    public let serverName: String?
    public let serverAddresses: [String]
    public let category: DNSCategory
    public let isCustom: Bool

    public init(
        id: String,
        name: String,
        subtitle: String,
        protocolType: DNSProtocolType,
        serverURL: String? = nil,
        serverName: String? = nil,
        serverAddresses: [String],
        category: DNSCategory,
        isCustom: Bool = false
    ) {
        self.id = id
        self.name = name
        self.subtitle = subtitle
        self.protocolType = protocolType
        self.serverURL = serverURL
        self.serverName = serverName
        self.serverAddresses = serverAddresses
        self.category = category
        self.isCustom = isCustom
    }

    public static let builtInCatalog: [DNSProvider] = [
        DNSProvider(
            id: "cloudflare-standard",
            name: "Cloudflare 1.1.1.1",
            subtitle: "Tốc độ cao, tối ưu định tuyến toàn cầu",
            protocolType: .https,
            serverURL: "https://cloudflare-dns.com/dns-query",
            serverName: "one.one.one.one",
            serverAddresses: ["1.1.1.1", "1.0.0.1", "2606:4700:4700::1111", "2606:4700:4700::1001"],
            category: .speed
        ),
        DNSProvider(
            id: "google-public",
            name: "Google Public DNS",
            subtitle: "Ổn định cao, độ phủ máy chủ rộng",
            protocolType: .https,
            serverURL: "https://dns.google/dns-query",
            serverName: "dns.google",
            serverAddresses: ["8.8.8.8", "8.8.4.4", "2001:4860:4860::8888", "2001:4860:4860::8844"],
            category: .speed
        ),
        DNSProvider(
            id: "adguard-default",
            name: "AdGuard DNS (Chặn quảng cáo)",
            subtitle: "Lọc quảng cáo & trình theo dõi ở tầng DNS",
            protocolType: .https,
            serverURL: "https://dns.adguard-dns.com/dns-query",
            serverName: "dns.adguard-dns.com",
            serverAddresses: ["94.140.14.14", "94.140.15.15", "2a10:50c0::ad1:ff", "2a10:50c0::ad2:ff"],
            category: .adBlock
        ),
        DNSProvider(
            id: "adguard-unfiltered",
            name: "AdGuard Unfiltered",
            subtitle: "Không lọc tên miền, ưu tiên tốc độ phản hồi",
            protocolType: .https,
            serverURL: "https://unfiltered.adguard-dns.com/dns-query",
            serverName: "unfiltered.adguard-dns.com",
            serverAddresses: ["94.140.14.140", "94.140.14.141", "2a10:50c0::1:ff", "2a10:50c0::2:ff"],
            category: .speed
        ),
        DNSProvider(
            id: "cloudflare-security",
            name: "Cloudflare Security (1.1.1.2)",
            subtitle: "Nhanh kèm chặn tên miền mã độc & lừa đảo",
            protocolType: .https,
            serverURL: "https://security.cloudflare-dns.com/dns-query",
            serverName: "security.cloudflare-dns.com",
            serverAddresses: ["1.1.1.2", "1.0.0.2", "2606:4700:4700::1112", "2606:4700:4700::1002"],
            category: .security
        ),
        DNSProvider(
            id: "quad9-security",
            name: "Quad9 Security",
            subtitle: "Bảo vệ khỏi phishing & malware, bảo mật cao",
            protocolType: .https,
            serverURL: "https://dns.quad9.net/dns-query",
            serverName: "dns.quad9.net",
            serverAddresses: ["9.9.9.9", "149.112.112.112", "2620:fe::fe", "2620:fe::9"],
            category: .security
        ),
        DNSProvider(
            id: "controld-adblock",
            name: "Control D (Chặn quảng cáo)",
            subtitle: "Miễn phí, chặn quảng cáo & tracker nhẹ",
            protocolType: .https,
            serverURL: "https://freedns.controld.com/p2",
            serverName: "p2.freedns.controld.com",
            serverAddresses: ["76.76.2.2", "76.76.10.2", "2606:1a40::2", "2606:1a40:1::2"],
            category: .adBlock
        ),
        DNSProvider(
            id: "opendns-standard",
            name: "OpenDNS (Cisco)",
            subtitle: "Độ ổn định cao, phổ biến toàn cầu",
            protocolType: .https,
            serverURL: "https://doh.opendns.com/dns-query",
            serverName: "dns.opendns.com",
            serverAddresses: ["208.67.222.222", "208.67.220.220", "2620:119:35::35", "2620:119:53::53"],
            category: .security
        )
    ]
}

public struct DNSBenchmarkResult: Identifiable, Codable, Equatable, Sendable {
    public var id: String { providerID }
    public let providerID: String
    public let medianMs: Double?
    public let minMs: Double?
    public let maxMs: Double?
    public let jitterMs: Double?
    public let successRate: Double
    public let testedAt: Date
    public let errorMessage: String?

    public init(
        providerID: String,
        medianMs: Double?,
        minMs: Double?,
        maxMs: Double?,
        jitterMs: Double?,
        successRate: Double,
        testedAt: Date = Date(),
        errorMessage: String? = nil
    ) {
        self.providerID = providerID
        self.medianMs = medianMs
        self.minMs = minMs
        self.maxMs = maxMs
        self.jitterMs = jitterMs
        self.successRate = max(0, min(1, successRate))
        self.testedAt = testedAt
        self.errorMessage = errorMessage
    }

    public var isReachable: Bool {
        successRate > 0 && medianMs != nil
    }
}
