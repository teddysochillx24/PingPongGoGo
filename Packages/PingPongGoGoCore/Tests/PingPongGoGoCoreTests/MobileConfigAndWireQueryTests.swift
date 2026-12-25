import XCTest
@testable import PingPongGoGoCore

final class MobileConfigAndWireQueryTests: XCTestCase {
    func testGenerateDoHProfileContainsExpectedKeysAndEscapesXML() throws {
        let provider = DNSProvider(
            id: "custom&test",
            name: "Fast <DNS> & Co",
            subtitle: "Custom",
            protocolType: .https,
            serverURL: "https://dns.example.com/dns-query?a=1&b=2",
            serverName: nil,
            serverAddresses: ["1.1.1.1", "1.0.0.1"],
            category: .custom,
            isCustom: true
        )

        let xml = try MobileConfigGenerator.generateDNSProfile(for: provider, scope: .wifiOnly)
        XCTAssertTrue(xml.contains("<string>com.apple.dnsSettings.managed</string>"))
        XCTAssertTrue(xml.contains("<string>HTTPS</string>"))
        XCTAssertTrue(xml.contains("<string>https://dns.example.com/dns-query?a=1&amp;b=2</string>"))
        XCTAssertTrue(xml.contains("Fast &lt;DNS&gt; &amp; Co"))
        XCTAssertTrue(xml.contains("<string>WiFi</string>"))
        XCTAssertTrue(xml.contains("<key>OnDemandRules</key>"))
    }

    func testGenerateDoTProfileContainsServerName() throws {
        let provider = DNSProvider(
            id: "cloudflare-tls",
            name: "Cloudflare DoT",
            subtitle: "TLS",
            protocolType: .tls,
            serverURL: nil,
            serverName: "one.one.one.one",
            serverAddresses: ["1.1.1.1"],
            category: .speed
        )

        let xml = try MobileConfigGenerator.generateDNSProfile(for: provider, scope: .allNetworks)
        XCTAssertTrue(xml.contains("<string>TLS</string>"))
        XCTAssertTrue(xml.contains("<key>ServerName</key>"))
        XCTAssertTrue(xml.contains("<string>one.one.one.one</string>"))
        XCTAssertFalse(xml.contains("<key>OnDemandRules</key>"))
    }

    func testGenerateProfileRejectsInsecureHTTPURL() {
        let invalid = DNSProvider(
            id: "bad-http",
            name: "Insecure",
            subtitle: "Bad",
            protocolType: .https,
            serverURL: "http://example.com/dns-query",
            serverAddresses: [],
            category: .custom,
            isCustom: true
        )
        XCTAssertThrowsError(try MobileConfigGenerator.generateDNSProfile(for: invalid)) { error in
            XCTAssertEqual(error as? MobileConfigError, .invalidServerURL)
        }
    }

    func testDNSWireQueryBuildsValidRFC1035PacketAndParsesHeader() throws {
        let query = try DNSWireQueryBuilder.buildAQuery(domain: "cloudflare.com", transactionID: 0x1234)
        // Header (12) + 1+10 ("cloudflare") + 1+3 ("com") + 1 (0x00) + 4 (QTYPE/QCLASS) = 32 bytes
        XCTAssertEqual(query.count, 32)
        XCTAssertEqual(query[0], 0x12)
        XCTAssertEqual(query[1], 0x34)

        // Simulate a valid NOERROR DNS response with 2 answers
        let responseBytes: [UInt8] = [
            0x12, 0x34, // TX ID
            0x81, 0x80, // QR=1 (response), RD=1, RA=1, RCODE=0
            0x00, 0x01, // QDCOUNT=1
            0x00, 0x02, // ANCOUNT=2
            0x00, 0x00, // NSCOUNT=0
            0x00, 0x00  // ARCOUNT=0
        ]
        let header = try DNSWireQueryBuilder.parseHeader(from: Data(responseBytes))
        XCTAssertEqual(header.transactionID, 0x1234)
        XCTAssertTrue(header.isResponse)
        XCTAssertEqual(header.responseCode, 0)
        XCTAssertEqual(header.answerCount, 2)
        XCTAssertTrue(header.isNoError)
    }

    func testDNSWireQueryRejectsEmptyDomain() {
        XCTAssertThrowsError(try DNSWireQueryBuilder.buildAQuery(domain: "   ")) { error in
            XCTAssertEqual(error as? DNSWireError, .invalidDomain)
        }
    }
}
