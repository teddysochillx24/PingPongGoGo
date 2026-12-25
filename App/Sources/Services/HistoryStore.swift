import Foundation
import PingPongGoGoCore

@MainActor
final class HistoryStore: ObservableObject {
    @Published private(set) var records: [MeasurementRecord] = []
    @Published private(set) var customProviders: [DNSProvider] = []

    private let recordsKey = "pingponggogo.measurement.records.v1"
    private let customDNSKey = "pingponggogo.custom.dns.v1"
    private let maxRecords = 50

    init() {
        load()
    }

    func addRecord(_ record: MeasurementRecord) {
        records.insert(record, at: 0)
        if records.count > maxRecords {
            records = Array(records.prefix(maxRecords))
        }
        saveRecords()
    }

    func clearRecords() {
        records = []
        UserDefaults.standard.removeObject(forKey: recordsKey)
    }

    func addCustomProvider(_ provider: DNSProvider) {
        customProviders.append(provider)
        saveCustomProviders()
    }

    func removeCustomProvider(id: String) {
        customProviders.removeAll { $0.id == id }
        saveCustomProviders()
    }

    private func load() {
        let decoder = JSONDecoder()
        if let data = UserDefaults.standard.data(forKey: recordsKey),
           let decoded = try? decoder.decode([MeasurementRecord].self, from: data) {
            records = decoded
        }
        if let data = UserDefaults.standard.data(forKey: customDNSKey),
           let decoded = try? decoder.decode([DNSProvider].self, from: data) {
            customProviders = decoded
        }
    }

    private func saveRecords() {
        if let data = try? JSONEncoder().encode(records) {
            UserDefaults.standard.set(data, forKey: recordsKey)
        }
    }

    private func saveCustomProviders() {
        if let data = try? JSONEncoder().encode(customProviders) {
            UserDefaults.standard.set(data, forKey: customDNSKey)
        }
    }
}
