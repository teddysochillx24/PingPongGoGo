import Foundation
import Network
import PingPongGoGoCore
import UIKit
#if ENABLE_NATIVE_DNS_EXTENSION
import NetworkExtension
#endif

enum DNSApplyError: LocalizedError {
    case failedToStartLocalServer
    case invalidProfileURL

    var errorDescription: String? {
        switch self {
        case .failedToStartLocalServer:
            return "Không thể khởi động máy chủ hồ sơ cục bộ trên thiết bị."
        case .invalidProfileURL:
            return "Không thể tạo liên kết cài đặt hồ sơ DNS."
        }
    }
}

/// Installs encrypted DNS (.mobileconfig) locally via 127.0.0.1 + Safari with zero external server cost,
/// and supports native NEDNSSettingsManager when compiled with ENABLE_NATIVE_DNS_EXTENSION.
@MainActor
final class DNSProfileInstallerService: ObservableObject {
    @Published private(set) var lastInstalledProviderName: String?

    private var listener: NWListener?
    private let queue = DispatchQueue(label: "com.teddysochillx24.pingponggogo.localprofile")

    func installProfile(for provider: DNSProvider, scope: DNSNetworkScope = .allNetworks) async throws {
        #if ENABLE_NATIVE_DNS_EXTENSION
        try await installNativeDNSSettings(for: provider)
        lastInstalledProviderName = provider.name
        return
        #else
        let xml = try MobileConfigGenerator.generateDNSProfile(for: provider, scope: scope)
        let url = try await startTemporaryProfileServer(xml: xml)
        lastInstalledProviderName = provider.name
        _ = await UIApplication.shared.open(url)
        #endif
    }

    func stopServer() {
        listener?.cancel()
        listener = nil
    }

    private func startTemporaryProfileServer(xml: String) async throws -> URL {
        stopServer()

        let parameters = NWParameters.tcp
        parameters.allowLocalEndpointReuse = true
        parameters.requiredLocalEndpoint = NWEndpoint.hostPort(host: "127.0.0.1", port: .any)

        let newListener = try NWListener(using: parameters)
        self.listener = newListener

        let payloadData = Data(xml.utf8)

        let port: UInt16 = try await withCheckedThrowingContinuation { continuation in
            final class OnceBox: @unchecked Sendable {
                private let lock = NSLock()
                private var done = false
                func claim() -> Bool {
                    lock.lock()
                    defer { lock.unlock() }
                    if done { return false }
                    done = true
                    return true
                }
            }
            let once = OnceBox()

            newListener.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    if once.claim() {
                        if let boundPort = newListener.port?.rawValue {
                            continuation.resume(returning: boundPort)
                        } else {
                            continuation.resume(throwing: DNSApplyError.failedToStartLocalServer)
                        }
                    }
                case .failed:
                    if once.claim() {
                        continuation.resume(throwing: DNSApplyError.failedToStartLocalServer)
                    }
                default:
                    break
                }
            }

            newListener.newConnectionHandler = { [weak self] connection in
                self?.handle(connection: connection, payloadData: payloadData)
            }

            newListener.start(queue: queue)
        }

        // Auto-shutdown temporary server after 45 seconds to save battery.
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 45_000_000_000)
            self?.stopServer()
        }

        guard let url = URL(string: "http://127.0.0.1:\(port)/PingPongGoGo-DNS.mobileconfig") else {
            throw DNSApplyError.invalidProfileURL
        }
        return url
    }

    private nonisolated func handle(connection: NWConnection, payloadData: Data) {
        connection.start(queue: queue)
        connection.receive(minimumIncompleteLength: 1, maximumLength: 4096) { _, _, _, _ in
            let header = [
                "HTTP/1.1 200 OK",
                "Content-Type: application/x-apple-aspen-config",
                "Content-Disposition: attachment; filename=\"PingPongGoGo-DNS.mobileconfig\"",
                "Content-Length: \(payloadData.count)",
                "Cache-Control: no-store",
                "Connection: close",
                "",
                ""
            ].joined(separator: "\r\n")

            var response = Data(header.utf8)
            response.append(payloadData)

            connection.send(content: response, completion: .contentProcessed { _ in
                connection.cancel()
            })
        }
    }

    #if ENABLE_NATIVE_DNS_EXTENSION
    private func installNativeDNSSettings(for provider: DNSProvider) async throws {
        let manager = NEDNSSettingsManager.shared()
        try await manager.loadFromPreferences()

        switch provider.protocolType {
        case .https:
            guard let urlString = provider.serverURL, let url = URL(string: urlString) else {
                throw MobileConfigError.invalidServerURL
            }
            let settings = NEDNSOverHTTPSSettings(servers: provider.serverAddresses)
            settings.serverURL = url
            manager.dnsSettings = settings
        case .tls:
            guard let serverName = provider.serverName else {
                throw MobileConfigError.missingServerName
            }
            let settings = NEDNSOverTLSSettings(servers: provider.serverAddresses)
            settings.serverName = serverName
            manager.dnsSettings = settings
        }

        try await manager.saveToPreferences()
    }
    #endif
}
