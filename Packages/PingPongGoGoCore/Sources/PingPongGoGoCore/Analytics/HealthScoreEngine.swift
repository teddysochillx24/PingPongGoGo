import Foundation

public enum HealthTier: String, Codable, Sendable {
    case excellent
    case good
    case fair
    case poor
}

public struct NetworkHealthReport: Codable, Equatable, Sendable {
    public let score: Int
    public let tier: HealthTier
    public let latencyScore: Int?
    public let stabilityScore: Int?
    public let dnsScore: Int?
    public let bufferbloatScore: Int?

    public init(
        score: Int,
        tier: HealthTier,
        latencyScore: Int?,
        stabilityScore: Int?,
        dnsScore: Int?,
        bufferbloatScore: Int?
    ) {
        self.score = max(0, min(100, score))
        self.tier = tier
        self.latencyScore = latencyScore
        self.stabilityScore = stabilityScore
        self.dnsScore = dnsScore
        self.bufferbloatScore = bufferbloatScore
    }
}

public enum HealthScoreEngine {
    public static func evaluate(
        ping: PingSummary?,
        dnsLatencyMs: Double?,
        bufferbloat: BufferbloatReport?
    ) -> NetworkHealthReport {
        var weightedScores: [(score: Double, weight: Double)] = []

        var latencyScore: Int?
        var stabilityScore: Int?
        var dnsScore: Int?
        var bufferbloatScore: Int?

        if let ping, let median = ping.medianMs {
            let lScore = scoreLatency(ms: median)
            latencyScore = Int(lScore.rounded())
            weightedScores.append((lScore, 0.35))

            let sScore = scoreStability(jitterMs: ping.jitterMs ?? 0, lossPercentage: ping.lossPercentage)
            stabilityScore = Int(sScore.rounded())
            weightedScores.append((sScore, 0.30))
        } else if let ping, ping.sent > 0, ping.received == 0 {
            latencyScore = 0
            stabilityScore = 0
            weightedScores.append((0, 0.65))
        }

        if let dnsMs = dnsLatencyMs {
            let dScore = scoreDNS(ms: dnsMs)
            dnsScore = Int(dScore.rounded())
            weightedScores.append((dScore, 0.15))
        }

        if let bloat = bufferbloat {
            let bScore = scoreBufferbloat(grade: bloat.grade)
            bufferbloatScore = Int(bScore.rounded())
            weightedScores.append((bScore, 0.20))
        }

        guard !weightedScores.isEmpty else {
            return NetworkHealthReport(
                score: 0,
                tier: .poor,
                latencyScore: nil,
                stabilityScore: nil,
                dnsScore: nil,
                bufferbloatScore: nil
            )
        }

        let totalWeight = weightedScores.reduce(0) { $0 + $1.weight }
        let combined = weightedScores.reduce(0) { $0 + ($1.score * $1.weight) } / totalWeight
        let finalScore = max(0, min(100, Int(combined.rounded())))

        return NetworkHealthReport(
            score: finalScore,
            tier: tier(for: finalScore),
            latencyScore: latencyScore,
            stabilityScore: stabilityScore,
            dnsScore: dnsScore,
            bufferbloatScore: bufferbloatScore
        )
    }

    private static func scoreLatency(ms: Double) -> Double {
        switch ms {
        case ..<25: return 100
        case 25..<50: return 100 - ((ms - 25) / 25) * 12
        case 50..<90: return 88 - ((ms - 50) / 40) * 20
        case 90..<160: return 68 - ((ms - 90) / 70) * 33
        default: return max(10, 35 - ((ms - 160) / 140) * 25)
        }
    }

    private static func scoreStability(jitterMs: Double, lossPercentage: Double) -> Double {
        let jitterPenalty: Double
        switch jitterMs {
        case ..<5: jitterPenalty = 0
        case 5..<15: jitterPenalty = (jitterMs - 5) * 1.5
        case 15..<40: jitterPenalty = 15 + (jitterMs - 15) * 1.6
        default: jitterPenalty = min(60, 55 + (jitterMs - 40) * 0.5)
        }
        let lossPenalty = min(100, lossPercentage * 18)
        return max(0, 100 - jitterPenalty - lossPenalty)
    }

    private static func scoreDNS(ms: Double) -> Double {
        switch ms {
        case ..<20: return 100
        case 20..<50: return 100 - ((ms - 20) / 30) * 20
        case 50..<100: return 80 - ((ms - 50) / 50) * 35
        default: return max(15, 45 - ((ms - 100) / 150) * 30)
        }
    }

    private static func scoreBufferbloat(grade: BufferbloatGrade) -> Double {
        switch grade {
        case .aPlus: return 100
        case .a: return 90
        case .b: return 75
        case .c: return 55
        case .d: return 35
        case .f: return 15
        }
    }

    private static func tier(for score: Int) -> HealthTier {
        switch score {
        case 85...100: return .excellent
        case 70..<85: return .good
        case 45..<70: return .fair
        default: return .poor
        }
    }
}
