import Foundation
#if canImport(EclipseFusionNative)
import EclipseFusionNative
#endif

/// Experimental separate handle; does not mutate the existing EGEngine or catalog.
/// Run analyze off the UI thread. Keep the instance alive during analyze/cancel.
/// No fallback is reported as a successful F3 decision.
final class GomokuFusionAdapter: @unchecked Sendable {
    // Native handle serializes analyze and supports concurrent atomic cancellation.
    static let checkpointSHA256 = "aa8ed348a7192731febed44012c9b51963f64e49428ce85187d243b73e8c0af7"
    static let computePolicySHA256 = "98487ff1c2c16f7333e0f99b777d9a274cac981dcce2961c9a053bc490116d1b"
    static func bundledCheckpointURL(in bundle: Bundle = .main) -> URL? {
        bundle.url(forResource: "ECLIPSE-Astra-Fusion-F3", withExtension: "gmk")
    }
    static func loadBundled(in bundle: Bundle = .main) throws -> GomokuFusionAdapter {
        guard let url = bundledCheckpointURL(in: bundle) else { throw Failure.checkpointRejected }
        return try GomokuFusionAdapter(checkpointURL: url)
    }
    enum Failure: Error { case checkpointRejected, searchRejected }
    private let handle: OpaquePointer
    let loadedSHA256: String
    init(checkpointURL: URL) throws {
        guard let h = checkpointURL.path.withCString({ path in
            Self.checkpointSHA256.withCString { eg_fusion_load_v1(path, $0) }
        }) else { throw Failure.checkpointRejected }
        var digest = [CChar](repeating: 0, count: 65)
        guard digest.withUnsafeMutableBufferPointer({ eg_fusion_sha256_v1(h, $0.baseAddress, 65) }) == 1 else {
            eg_fusion_destroy_v1(h); throw Failure.checkpointRejected
        }
        let actual = String(decoding: digest.prefix(64).map { UInt8(bitPattern: $0) }, as: UTF8.self)
        guard actual == Self.checkpointSHA256 else {
            eg_fusion_destroy_v1(h); throw Failure.checkpointRejected
        }
        self.handle = h
        self.loadedSHA256 = actual
    }
    deinit { eg_fusion_destroy_v1(handle) }
    func cancel() { eg_fusion_cancel_v1(handle) }
    func analyze(orderedMoves: [Int32], maxMilliseconds: Int64 = 0) throws -> EGFusionResultV1 {
        guard orderedMoves.count < 225 else { throw Failure.searchRejected }
        var result = EGFusionResultV1()
        result.size_bytes = UInt32(MemoryLayout<EGFusionResultV1>.size)
        let ok = orderedMoves.withUnsafeBufferPointer {
            eg_fusion_best_v1(handle, $0.baseAddress, Int32($0.count), maxMilliseconds, &result)
        }
        guard ok == 1 else { throw Failure.searchRejected }
        return result
    }
}
