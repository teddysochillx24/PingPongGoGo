import XCTest
import PingPongGoGoCore
@testable import PingPongGoGo

@MainActor
final class PingPongGoGoAppTests: XCTestCase {
    func testAppViewModelLoadsBuiltInCatalogAndTargets() {
        let vm = AppViewModel()
        XCTAssertFalse(vm.allDNSProviders.isEmpty)
        XCTAssertEqual(vm.selectedTarget.regionCode, "SG")
        XCTAssertFalse(vm.isQuickScanning)
        XCTAssertFalse(vm.isPinging)
    }
}
