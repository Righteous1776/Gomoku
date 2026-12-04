import XCTest
@testable import Gomoku

final class GomokuFusionImportTests: XCTestCase {
    func testBundledCheckpointLoadsAndPlaysWithoutImport() throws {
        let url = try XCTUnwrap(GomokuFusionAdapter.bundledCheckpointURL())
        let engine = try GomokuFusionAdapter(checkpointURL: url)
        XCTAssertEqual(engine.loadedSHA256, GomokuFusionAdapter.checkpointSHA256)
        let opening = try engine.analyze(orderedMoves: [])
        XCTAssertTrue((0..<225).contains(Int(opening.move)))
        let response = try engine.analyze(orderedMoves: [112])
        XCTAssertTrue((0..<225).contains(Int(response.move)))
        XCTAssertNotEqual(response.move, 112)
    }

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
