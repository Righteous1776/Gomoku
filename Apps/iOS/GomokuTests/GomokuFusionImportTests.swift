import XCTest
@testable import Gomoku

final class GomokuFusionImportTests: XCTestCase {
    func testInvalidFileCannotBindF3() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try Data("not a checkpoint".utf8).write(to: url)
        XCTAssertThrowsError(try GomokuFusionAdapter(checkpointURL: url))
    }
    func testMissingFileCannotBindF3() {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        XCTAssertThrowsError(try GomokuFusionAdapter(checkpointURL: url))
    }
}
