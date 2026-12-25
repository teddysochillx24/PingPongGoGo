import Foundation

public enum BufferbloatGrader {
    public static func grade(deltaMs: Double) -> BufferbloatGrade {
        let normalized = max(0, deltaMs)
        switch normalized {
        case ..<5:
            return .aPlus
        case 5..<30:
            return .a
        case 30..<60:
            return .b
        case 60..<200:
            return .c
        case 200..<400:
            return .d
        default:
            return .f
        }
    }

    public static func evaluate(
        idlePingMs: Double,
        downloadLoadedPingMs: Double,
        uploadLoadedPingMs: Double,
        testedAt: Date = Date()
    ) -> BufferbloatReport {
        let cleanIdle = max(0, idlePingMs)
        let cleanDown = max(0, downloadLoadedPingMs)
        let cleanUp = max(0, uploadLoadedPingMs)

        let downloadDelta = max(0, cleanDown - cleanIdle)
        let uploadDelta = max(0, cleanUp - cleanIdle)
        let worstDelta = max(downloadDelta, uploadDelta)

        return BufferbloatReport(
            idlePingMs: cleanIdle,
            downloadLoadedPingMs: cleanDown,
            uploadLoadedPingMs: cleanUp,
            downloadDeltaMs: downloadDelta,
            uploadDeltaMs: uploadDelta,
            grade: grade(deltaMs: worstDelta),
            testedAt: testedAt
        )
    }
}
