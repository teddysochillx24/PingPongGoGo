import Foundation

public struct GameRegionTarget: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let regionCode: String
    public let host: String
    public let port: UInt16
    public let isCustom: Bool

    public init(
        id: String,
        name: String,
        regionCode: String,
        host: String,
        port: UInt16 = 443,
        isCustom: Bool = false
    ) {
        self.id = id
        self.name = name
        self.regionCode = regionCode
        self.host = host
        self.port = port
        self.isCustom = isCustom
    }

    public static let defaultTargets: [GameRegionTarget] = [
        GameRegionTarget(
            id: "vn-local",
            name: "Việt Nam (Nội địa)",
            regionCode: "VN",
            host: "vnexpress.net",
            port: 443
        ),
        GameRegionTarget(
            id: "sg-sea",
            name: "Singapore (Đông Nam Á)",
            regionCode: "SG",
            host: "ec2.ap-southeast-1.amazonaws.com",
            port: 443
        ),
        GameRegionTarget(
            id: "hk-east",
            name: "Hồng Kông",
            regionCode: "HK",
            host: "ec2.ap-east-1.amazonaws.com",
            port: 443
        ),
        GameRegionTarget(
            id: "jp-tokyo",
            name: "Nhật Bản (Tokyo)",
            regionCode: "JP",
            host: "ec2.ap-northeast-1.amazonaws.com",
            port: 443
        ),
        GameRegionTarget(
            id: "kr-seoul",
            name: "Hàn Quốc (Seoul)",
            regionCode: "KR",
            host: "ec2.ap-northeast-2.amazonaws.com",
            port: 443
        ),
        GameRegionTarget(
            id: "au-sydney",
            name: "Úc (Sydney)",
            regionCode: "AU",
            host: "ec2.ap-southeast-2.amazonaws.com",
            port: 443
        ),
        GameRegionTarget(
            id: "us-west",
            name: "Mỹ Tây (California)",
            regionCode: "US",
            host: "ec2.us-west-1.amazonaws.com",
            port: 443
        )
    ]
}

public struct PingSample: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let sequence: Int
    public let latencyMs: Double?
    public let timestamp: Date
    public let isTimeout: Bool

    public init(
        id: UUID = UUID(),
        sequence: Int,
        latencyMs: Double?,
        timestamp: Date = Date(),
        isTimeout: Bool = false
    ) {
        self.id = id
        self.sequence = sequence
        self.latencyMs = latencyMs
        self.timestamp = timestamp
        self.isTimeout = isTimeout || latencyMs == nil
    }
}

public struct PingSummary: Codable, Equatable, Sendable {
    public let sent: Int
    public let received: Int
    public let lossPercentage: Double
    public let minMs: Double?
    public let avgMs: Double?
    public let medianMs: Double?
    public let maxMs: Double?
    public let jitterMs: Double?

    public init(
        sent: Int,
        received: Int,
        lossPercentage: Double,
        minMs: Double?,
        avgMs: Double?,
        medianMs: Double?,
        maxMs: Double?,
        jitterMs: Double?
    ) {
        self.sent = sent
        self.received = received
        self.lossPercentage = lossPercentage
        self.minMs = minMs
        self.avgMs = avgMs
        self.medianMs = medianMs
        self.maxMs = maxMs
        self.jitterMs = jitterMs
    }
}

public enum BufferbloatGrade: String, Codable, CaseIterable, Sendable {
    case aPlus = "A+"
    case a = "A"
    case b = "B"
    case c = "C"
    case d = "D"
    case f = "F"
}

public struct BufferbloatReport: Codable, Equatable, Sendable {
    public let idlePingMs: Double
    public let downloadLoadedPingMs: Double
    public let uploadLoadedPingMs: Double
    public let downloadDeltaMs: Double
    public let uploadDeltaMs: Double
    public let grade: BufferbloatGrade
    public let testedAt: Date

    public init(
        idlePingMs: Double,
        downloadLoadedPingMs: Double,
        uploadLoadedPingMs: Double,
        downloadDeltaMs: Double,
        uploadDeltaMs: Double,
        grade: BufferbloatGrade,
        testedAt: Date = Date()
    ) {
        self.idlePingMs = idlePingMs
        self.downloadLoadedPingMs = downloadLoadedPingMs
        self.uploadLoadedPingMs = uploadLoadedPingMs
        self.downloadDeltaMs = downloadDeltaMs
        self.uploadDeltaMs = uploadDeltaMs
        self.grade = grade
        self.testedAt = testedAt
    }

    public var worstDeltaMs: Double {
        max(downloadDeltaMs, uploadDeltaMs)
    }
}

public struct SpeedTestResult: Codable, Equatable, Sendable {
    public let downloadMbps: Double
    public let uploadMbps: Double
    public let latencyMs: Double
    public let jitterMs: Double
    public let testedAt: Date

    public init(
        downloadMbps: Double,
        uploadMbps: Double,
        latencyMs: Double,
        jitterMs: Double,
        testedAt: Date = Date()
    ) {
        self.downloadMbps = downloadMbps
        self.uploadMbps = uploadMbps
        self.latencyMs = latencyMs
        self.jitterMs = jitterMs
        self.testedAt = testedAt
    }
}

public enum ConnectionInterfaceType: String, Codable, CaseIterable, Sendable {
    case wifi
    case cellular
    case wiredEthernet
    case other
    case offline
}

public struct ConnectionSnapshot: Codable, Equatable, Sendable {
    public let interfaceType: ConnectionInterfaceType
    public let isConnected: Bool
    public let isExpensive: Bool
    public let isConstrained: Bool
    public let supportsIPv4: Bool
    public let supportsIPv6: Bool
    public let publicIP: String?
    public let ispName: String?

    public init(
        interfaceType: ConnectionInterfaceType,
        isConnected: Bool,
        isExpensive: Bool = false,
        isConstrained: Bool = false,
        supportsIPv4: Bool = true,
        supportsIPv6: Bool = false,
        publicIP: String? = nil,
        ispName: String? = nil
    ) {
        self.interfaceType = interfaceType
        self.isConnected = isConnected
        self.isExpensive = isExpensive
        self.isConstrained = isConstrained
        self.supportsIPv4 = supportsIPv4
        self.supportsIPv6 = supportsIPv6
        self.publicIP = publicIP
        self.ispName = ispName
    }
}

public struct MeasurementRecord: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let createdAt: Date
    public let interfaceType: ConnectionInterfaceType
    public let activeDNSName: String?
    public let targetName: String?
    public let pingSummary: PingSummary?
    public let bufferbloat: BufferbloatReport?
    public let speedResult: SpeedTestResult?
    public let healthScore: Int?

    public init(
        id: UUID = UUID(),
        createdAt: Date = Date(),
        interfaceType: ConnectionInterfaceType,
        activeDNSName: String? = nil,
        targetName: String? = nil,
        pingSummary: PingSummary? = nil,
        bufferbloat: BufferbloatReport? = nil,
        speedResult: SpeedTestResult? = nil,
        healthScore: Int? = nil
    ) {
        self.id = id
        self.createdAt = createdAt
        self.interfaceType = interfaceType
        self.activeDNSName = activeDNSName
        self.targetName = targetName
        self.pingSummary = pingSummary
        self.bufferbloat = bufferbloat
        self.speedResult = speedResult
        self.healthScore = healthScore
    }
}
