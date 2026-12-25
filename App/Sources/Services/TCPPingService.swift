import Foundation
import Network
import PingPongGoGoCore

final class TCPPingService: Sendable {
    private final class ResumeGuard: @unchecked Sendable {
        private let lock = NSLock()
        private var hasResumed = false

        func tryClaim() -> Bool {
            lock.lock()
            defer { lock.unlock() }
            if hasResumed { return false }
            hasResumed = true
            return true
        }
    }

    func probe(host: String, port: UInt16 = 443, timeoutSeconds: TimeInterval = 3.0) async -> Double? {
        guard let nwPort = NWEndpoint.Port(rawValue: port) else { return nil }

        return await withCheckedContinuation { continuation in
            let queue = DispatchQueue(label: "com.teddysochillx24.pingponggogo.tcpping")
            let connection = NWConnection(host: NWEndpoint.Host(host), port: nwPort, using: .tcp)
            let guardBox = ResumeGuard()
            let start = CFAbsoluteTimeGetCurrent()

            let finish: @Sendable (Double?) -> Void = { value in
                guard guardBox.tryClaim() else { return }
                connection.stateUpdateHandler = nil
                connection.cancel()
                continuation.resume(returning: value)
            }

            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    let elapsedMs = (CFAbsoluteTimeGetCurrent() - start) * 1000.0
                    finish(elapsedMs)
                case .failed, .cancelled:
                    finish(nil)
                default:
                    break
                }
            }

            queue.asyncAfter(deadline: .now() + timeoutSeconds) {
                finish(nil)
            }

            connection.start(queue: queue)
        }
    }
}
