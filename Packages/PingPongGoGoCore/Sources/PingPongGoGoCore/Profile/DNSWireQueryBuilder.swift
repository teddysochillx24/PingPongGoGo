import Foundation

public enum DNSWireError: Error, Equatable, Sendable {
    case invalidDomain
    case labelTooLong
    case malformedResponse
}

public struct DNSWireResponseHeader: Equatable, Sendable {
    public let transactionID: UInt16
    public let isResponse: Bool
    public let responseCode: UInt8
    public let answerCount: UInt16

    public var isNoError: Bool {
        isResponse && responseCode == 0
    }
}

/// Pure Swift RFC 1035 / RFC 8484 DNS wire-format query builder & header parser for real DoH benchmarking.
public enum DNSWireQueryBuilder {
    /// Builds a standard DNS A-record query (QTYPE = 1, QCLASS = 1, RD = 1).
    public static func buildAQuery(domain: String, transactionID: UInt16 = 0x0000) throws -> Data {
        let trimmed = domain.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "."))
        guard !trimmed.isEmpty else {
            throw DNSWireError.invalidDomain
        }

        let labels = trimmed.split(separator: ".", omittingEmptySubsequences: false)
        guard !labels.isEmpty else {
            throw DNSWireError.invalidDomain
        }

        var packet = Data()
        // 12-byte DNS Header
        packet.append(UInt8((transactionID >> 8) & 0xFF))
        packet.append(UInt8(transactionID & 0xFF))
        // Flags: Standard query with Recursion Desired (0x0100)
        packet.append(0x01)
        packet.append(0x00)
        // QDCOUNT = 1
        packet.append(0x00)
        packet.append(0x01)
        // ANCOUNT = 0, NSCOUNT = 0, ARCOUNT = 0
        packet.append(contentsOf: [0x00, 0x00, 0x00, 0x00, 0x00, 0x00])

        // QNAME
        for label in labels {
            let bytes = Array(label.utf8)
            guard !bytes.isEmpty else {
                throw DNSWireError.invalidDomain
            }
            guard bytes.count <= 63 else {
                throw DNSWireError.labelTooLong
            }
            packet.append(UInt8(bytes.count))
            packet.append(contentsOf: bytes)
        }
        // Root label terminator
        packet.append(0x00)

        // QTYPE = A (1), QCLASS = IN (1)
        packet.append(contentsOf: [0x00, 0x01, 0x00, 0x01])
        return packet
    }

    public static func parseHeader(from data: Data) throws -> DNSWireResponseHeader {
        guard data.count >= 12 else {
            throw DNSWireError.malformedResponse
        }
        let bytes = [UInt8](data.prefix(12))
        let txID = (UInt16(bytes[0]) << 8) | UInt16(bytes[1])
        let isResponse = (bytes[2] & 0x80) != 0
        let rcode = bytes[3] & 0x0F
        let answerCount = (UInt16(bytes[6]) << 8) | UInt16(bytes[7])
        return DNSWireResponseHeader(
            transactionID: txID,
            isResponse: isResponse,
            responseCode: rcode,
            answerCount: answerCount
        )
    }
}
