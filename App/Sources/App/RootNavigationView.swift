import SwiftUI

enum AppTab: String, CaseIterable, Identifiable, Hashable {
    case dashboard
    case dns
    case stability
    case speed

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dashboard: return "Tổng quan"
        case .dns: return "DNS Thông minh"
        case .stability: return "Game & Lag"
        case .speed: return "Tốc độ"
        }
    }

    var systemImage: String {
        switch self {
        case .dashboard: return "gauge.with.dots.needle.67percent"
        case .dns: return "network.badge.shield.half.filled"
        case .stability: return "waveform.path.ecg"
        case .speed: return "speedometer"
        }
    }
}

struct RootNavigationView: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var selectedPhoneTab: AppTab = .dashboard
    @State private var selectedSidebarTab: AppTab? = .dashboard

    var body: some View {
        if horizontalSizeClass == .regular {
            NavigationSplitView {
                List(AppTab.allCases, selection: $selectedSidebarTab) { tab in
                    Label(tab.title, systemImage: tab.systemImage)
                        .tag(tab)
                }
                .navigationTitle("PingPongGoGo!")
            } detail: {
                NavigationStack {
                    destinationView(for: selectedSidebarTab ?? .dashboard)
                }
            }
        } else {
            TabView(selection: $selectedPhoneTab) {
                ForEach(AppTab.allCases) { tab in
                    NavigationStack {
                        destinationView(for: tab)
                    }
                    .tabItem {
                        Label(tab.title, systemImage: tab.systemImage)
                    }
                    .tag(tab)
                }
            }
        }
    }

    @ViewBuilder
    private func destinationView(for tab: AppTab) -> some View {
        switch tab {
        case .dashboard:
            DashboardView(onNavigateToDNS: {
                selectedPhoneTab = .dns
                selectedSidebarTab = .dns
            })
        case .dns:
            DNSOptimizerView()
        case .stability:
            StabilityMonitorView()
        case .speed:
            SpeedAndHistoryView()
        }
    }
}
