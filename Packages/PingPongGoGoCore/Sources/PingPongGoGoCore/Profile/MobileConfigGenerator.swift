import Foundation

public enum MobileConfigError: Error, Equatable, Sendable {
    case missingServerURL
    case invalidServerURL
    case missingServerName
    case invalidServerName
}

public enum MobileConfigGenerator {
    public static let bundleIdentifierPrefix = "com.teddysochillx24.pingponggogo"

    /// Generates an Apple Configuration Profile (.mobileconfig) XML string for iOS 14+ / iPadOS 14+ encrypted DNS (DoH or DoT).
    public static func generateDNSProfile(
        for provider: DNSProvider,
        scope: DNSNetworkScope = .allNetworks,
        profileUUID: UUID = UUID(),
        payloadUUID: UUID = UUID()
    ) throws -> String {
        try validate(provider: provider)

        let safeID = sanitizeIdentifier(provider.id)
        let displayName = escapeXML("PingPongGoGo! DNS — \(provider.name)")
        let description = escapeXML("Cấu hình DNS mã hóa \(provider.protocolType.displayName) tạo bởi PingPongGoGo! cho \(provider.name).")
        let dnsSettingsBlock = buildDNSSettingsXML(for: provider)
        let onDemandBlock = buildOnDemandRulesXML(for: scope)

        return """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
            <key>PayloadContent</key>
            <array>
                <dict>
                    <key>DNSSettings</key>
                    <dict>
        \(dnsSettingsBlock)
                    </dict>
        \(onDemandBlock)            <key>PayloadDescription</key>
                    <string>\(description)</string>
                    <key>PayloadDisplayName</key>
                    <string>\(displayName)</string>
                    <key>PayloadIdentifier</key>
                    <string>\(bundleIdentifierPrefix).dns.\(safeID)</string>
                    <key>PayloadType</key>
                    <string>com.apple.dnsSettings.managed</string>
                    <key>PayloadUUID</key>
                    <string>\(payloadUUID.uuidString)</string>
                    <key>PayloadVersion</key>
                    <integer>1</integer>
                </dict>
            </array>
            <key>PayloadDescription</key>
            <string>\(description)</string>
            <key>PayloadDisplayName</key>
            <string>\(displayName)</string>
            <key>PayloadIdentifier</key>
            <string>\(bundleIdentifierPrefix).profile.\(safeID)</string>
            <key>PayloadOrganization</key>
            <string>PingPongGoGo!</string>
            <key>PayloadRemovalDisallowed</key>
            <false/>
            <key>PayloadType</key>
            <string>Configuration</string>
            <key>PayloadUUID</key>
            <string>\(profileUUID.uuidString)</string>
            <key>PayloadVersion</key>
            <integer>1</integer>
        </dict>
        </plist>
        """
    }

    public static func validate(provider: DNSProvider) throws {
        switch provider.protocolType {
        case .https:
            guard let rawURL = provider.serverURL?.trimmingCharacters(in: .whitespacesAndNewlines), !rawURL.isEmpty else {
                throw MobileConfigError.missingServerURL
            }
            guard let url = URL(string: rawURL),
                  url.scheme?.lowercased() == "https",
                  let host = url.host, !host.isEmpty else {
                throw MobileConfigError.invalidServerURL
            }
        case .tls:
            guard let rawName = provider.serverName?.trimmingCharacters(in: .whitespacesAndNewlines), !rawName.isEmpty else {
                throw MobileConfigError.missingServerName
            }
            guard !rawName.contains(" "), rawName.contains(".") else {
                throw MobileConfigError.invalidServerName
            }
        }
    }

    private static func buildDNSSettingsXML(for provider: DNSProvider) -> String {
        var lines: [String] = []
        lines.append("                <key>DNSProtocol</key>")
        lines.append("                <string>\(provider.protocolType.rawValue)</string>")

        if !provider.serverAddresses.isEmpty {
            lines.append("                <key>ServerAddresses</key>")
            lines.append("                <array>")
            for address in provider.serverAddresses {
                let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty {
                    lines.append("                    <string>\(escapeXML(trimmed))</string>")
                }
            }
            lines.append("                </array>")
        }

        switch provider.protocolType {
        case .https:
            if let serverURL = provider.serverURL?.trimmingCharacters(in: .whitespacesAndNewlines) {
                lines.append("                <key>ServerURL</key>")
                lines.append("                <string>\(escapeXML(serverURL))</string>")
            }
        case .tls:
            if let serverName = provider.serverName?.trimmingCharacters(in: .whitespacesAndNewlines) {
                lines.append("                <key>ServerName</key>")
                lines.append("                <string>\(escapeXML(serverName))</string>")
            }
        }

        return lines.joined(separator: "\n")
    }

    private static func buildOnDemandRulesXML(for scope: DNSNetworkScope) -> String {
        switch scope {
        case .allNetworks:
            return ""
        case .wifiOnly:
            return """
                        <key>OnDemandRules</key>
                        <array>
                            <dict>
                                <key>Action</key>
                                <string>Connect</string>
                                <key>InterfaceTypeMatch</key>
                                <string>WiFi</string>
                            </dict>
                            <dict>
                                <key>Action</key>
                                <string>Disconnect</string>
                            </dict>
                        </array>

            """
        case .cellularOnly:
            return """
                        <key>OnDemandRules</key>
                        <array>
                            <dict>
                                <key>Action</key>
                                <string>Connect</string>
                                <key>InterfaceTypeMatch</key>
                                <string>Cellular</string>
                            </dict>
                            <dict>
                                <key>Action</key>
                                <string>Disconnect</string>
                            </dict>
                        </array>

            """
        }
    }

    public static func escapeXML(_ input: String) -> String {
        input
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&apos;")
    }

    private static func sanitizeIdentifier(_ raw: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_."))
        let filtered = raw.unicodeScalars.map { allowed.contains($0) ? Character($0) : "-" }
        let result = String(filtered)
        return result.isEmpty ? "custom" : result
    }
}
