import Foundation
import Network
import PingPongGoGoCore

@MainActor
final class NetworkPathService: ObservableObject {
    @Published private(set) var snapshot = ConnectionSnapshot(
        interfaceType: .offline,
        isConnected: false
    )

    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "com.teddysochillx24.pingponggogo.pathmonitor")
    private let session: URLSession

    init() {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 5
        self.session = URLSession(configuration: config)
        startMonitoring()
    }

    deinit {
        monitor.cancel()
    }

    private func startMonitoring() {
        monitor.pathUpdateHandler = { [weak self] path in
            let interface: ConnectionInterfaceType
            if path.status != .satisfied {
                interface = .offline
            } else if path.usesInterfaceType(.wifi) {
                interface = .wifi
            } else if path.usesInterfaceType(.cellular) {
                interface = .cellular
            } else if path.usesInterfaceType(.wiredEthernet) {
                interface = .wiredEthernet
            } else {
                interface = .other
            }

            Task { @MainActor [weak self] in
                guard let self else { return }
                self.snapshot = ConnectionSnapshot(
                    interfaceType: interface,
                    isConnected: path.status == .satisfied,
                    isExpensive: path.isExpensive,
                    isConstrained: path.isConstrained,
                    supportsIPv4: path.supportsIPv4,
                    supportsIPv6: path.supportsIPv6,
                    publicIP: self.snapshot.publicIP,
                    ispName: self.snapshot.ispName
                )
            }
        }
        monitor.start(queue: queue)
    }

    func refreshPublicNetworkInfo() async {
        guard let url = URL(string: "https://1.1.1.1/cdn-cgi/trace") else { return }
        do {
            let (data, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200,
                  let text = String(data: data, encoding: .utf8) else { return }

            var fields: [String: String] = [:]
            for line in text.split(separator: "\n") {
                let parts = line.split(separator: "=", maxSplits: 1)
                if parts.count == 2 {
                    fields[String(parts[0])] = String(parts[1])
                }
            }

            let ip = fields["ip"]
            let locationParts = [fields["loc"], fields["colo"]].compactMap { $0 }.filter { !$0.isEmpty }
            let edgeInfo = locationParts.isEmpty ? nil : "Edge: \(locationParts.joined(separator: " / "))"

            let current = snapshot
            snapshot = ConnectionSnapshot(
                interfaceType: current.interfaceType,
                isConnected: current.isConnected,
                isExpensive: current.isExpensive,
                isConstrained: current.isConstrained,
                supportsIPv4: current.supportsIPv4,
                supportsIPv6: current.supportsIPv6,
                publicIP: ip,
                ispName: edgeInfo
            )
        } catch {
            // Keep existing snapshot if offline or trace endpoint unreachable.
        }
    }
}
