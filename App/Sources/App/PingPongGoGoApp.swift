import SwiftUI

@main
struct PingPongGoGoApp: App {
    @StateObject private var viewModel = AppViewModel()

    var body: some Scene {
        WindowGroup {
            RootNavigationView()
                .environmentObject(viewModel)
                .environmentObject(viewModel.pathService)
                .environmentObject(viewModel.historyStore)
                .environmentObject(viewModel.dnsInstaller)
                .task {
                    await viewModel.onAppear()
                }
        }
    }
}
