import XCTest
@testable import Gomoku

final class GomokuFusionImportTests: XCTestCase {
    @MainActor
    func testBundledF3AppearsInOriginalModelPicker() throws {
        let previous = UserDefaults.standard.string(forKey: EclipseModelID.selectionKey)
        defer { UserDefaults.standard.set(previous, forKey: EclipseModelID.selectionKey) }
        let controller = NativeGomokuAppController()
        XCTAssertTrue(controller.availableModels.contains(.fusionF3))
        controller.selectModel(.fusionF3)
        XCTAssertEqual(controller.currentModelSelection.model, .fusionF3)
        XCTAssertTrue(controller.currentModelSelection.archiveValue.contains("eclipse-fusion-f3"))
    }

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
