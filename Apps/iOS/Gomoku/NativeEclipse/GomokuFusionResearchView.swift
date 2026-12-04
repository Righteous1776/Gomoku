import SwiftUI
import UniformTypeIdentifiers

/// Opt-in research games are deliberately isolated from production model IDs,
/// saved matches, learning and HUD traces until the F3 release gates pass.
@MainActor
final class GomokuFusionResearchSession: ObservableObject {
    @Published private(set) var board = GomokuState()
    @Published private(set) var human: MiniGamePlayer = .host
    @Published private(set) var loaded = false
    @Published private(set) var thinking = false
    @Published private(set) var message = "正在验证内置 F3 权重…"
    @Published private(set) var last: EGFusionResultV1?
    private var adapter: GomokuFusionAdapter?
    private var history: [Int32] = []
    private var generation = UUID()
    private var active = true

    var finished: Bool { board.winner != nil || board.isDraw }
    var canPlay: Bool { loaded && !thinking && !finished && board.currentPlayer == human }
    private var storage: URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("FusionResearch", isDirectory: true)
            .appendingPathComponent("ECLIPSE-Astra-Fusion-F3.gmk")
    }
    func activate() {
        active = true
        guard !thinking else { return }
        if adapter == nil {
            do {
                adapter = try GomokuFusionAdapter.loadBundled()
                loaded = true
                message = "已验证 F3 · 内置完整权重"
            } catch {
                if let path = storage, FileManager.default.fileExists(atPath: path.path),
                   let local = try? GomokuFusionAdapter(checkpointURL: path) {
                    adapter = local; loaded = true; message = "已验证 F3 · 本地备用权重"
                } else {
                    loaded = false
                    message = "内置 F3 权重验证失败；可导入同一 SHA-256 的备用权重。"
                }
            }
        }
        scheduleAI()
    }
    func deactivate() {
        active = false
        generation = UUID()
        adapter?.cancel()
    }
    func install(_ source: URL) {
        guard !thinking, let path = storage else { return }
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }
        do {
            let size = try source.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
            guard size > 0, size <= 4_000_000 else { throw GomokuFusionAdapter.Failure.checkpointRejected }
            let dir = path.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            var privateDir = dir
            var vals = URLResourceValues(); vals.isExcludedFromBackup = true
            try privateDir.setResourceValues(vals)
            let temp = dir.appendingPathComponent(UUID().uuidString)
            defer { try? FileManager.default.removeItem(at: temp) }
            try FileManager.default.copyItem(at: source, to: temp)
            let candidate = try GomokuFusionAdapter(checkpointURL: temp)
            let data = try Data(contentsOf: temp)
            try data.write(to: path, options: [.atomic, .completeFileProtectionUnlessOpen])
            adapter = candidate; loaded = true
            reset(side: human)
        } catch { message = "导入失败：文件无效或 SHA-256 不匹配。旧权重未被替换。" }
    }
    func reset(side: MiniGamePlayer) {
        generation = UUID(); adapter?.cancel()
        board = GomokuState(); history = []; human = side; last = nil
        message = loaded ? "F3 实验对局" : "F3 权重尚未通过验证。"
        if !thinking { scheduleAI() }
    }
    func play(_ index: Int) {
        guard canPlay, board.apply(index: index, actor: human) else { return }
        history.append(Int32(index)); scheduleAI()
    }
    func retry() { scheduleAI() }
    private func scheduleAI() {
        guard active, let adapter, !thinking, !finished, board.currentPlayer != human else { return }
        let id = generation, moves = history
        thinking = true; message = "F3 正在搜索…"
        Task { [weak self] in
            let result = await Task.detached(priority: .userInitiated) {
                try? adapter.analyze(orderedMoves: moves)
            }.value
            guard let self else { return }
            self.thinking = false
            guard self.active else { return }
            guard self.generation == id else { self.scheduleAI(); return }
            guard let result, self.board.apply(index: Int(result.move), actor: self.human.opponent) else {
                self.message = "F3 搜索未返回合法落点。没有调用其他模型。"; return
            }
            self.history.append(result.move); self.last = result; self.message = "F3 原生推理完成"
        }
    }
}

@MainActor
struct GomokuFusionResearchView: View {
    @StateObject private var session = GomokuFusionResearchSession()
    @State private var importing = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("ECLIPSE ASTRA / FUSION F3").font(.caption.monospaced().weight(.bold))
                    Text("实验模型 · 独立对局").font(.title2.bold())
                    Text("7 Heads · 1,101 Trees · 离线原生推理").font(.caption.monospaced())
                    Button(session.loaded ? "导入备用 F3 权重（可选）" : "导入备用 .gmk 权重", systemImage: "square.and.arrow.down") { importing = true }
                        .disabled(session.thinking)
                        .accessibilityIdentifier("gomoku.fusion.import")
                    Text(session.message).font(.footnote)
                    if session.loaded {
                        Picker("你的棋子", selection: Binding(get: { session.human }, set: { session.reset(side: $0) })) {
                            Text("黑 · 先手").tag(MiniGamePlayer.host)
                            Text("白 · 后手").tag(MiniGamePlayer.guest)
                        }.pickerStyle(.segmented)
                        GomokuBoardView(state: session.board, localPlayer: session.human, enabled: session.canPlay,
                            eclipseThinking: session.thinking, onMove: { session.play($0) })
                        if session.thinking { ProgressView("F3 思考中") }
                        if let result = session.last {
                            Text("\(result.elapsed_ms) ms · \(result.nodes) 节点 · 完成深度 \(result.completed_depth)")
                                .font(.caption.monospacedDigit())
                        }
                        if let winner = session.board.winner { Text(winner == session.human ? "你获胜" : "F3 获胜").font(.headline) }
                        else if session.board.isDraw { Text("和棋").font(.headline) }
                        if !session.thinking && !session.finished && session.board.currentPlayer != session.human {
                            Button("重新尝试 F3 搜索") { session.retry() }
                        }
                        Button("重开实验对局") { session.reset(side: session.human) }
                    }
                    Text("完整 F3 权重已内置，无需手动导入。实验对局与正式训练及棋谱归属隔离。")
                        .font(.caption).foregroundStyle(.secondary)
                }.padding()
            }
            .navigationTitle("Fusion F3")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("关闭") { dismiss() } } }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.data]) { result in
                if case let .success(url) = result { session.install(url) }
            }
            .onAppear { session.activate() }
            .onDisappear { session.deactivate() }
            .onChange(of: phase) { _, value in
                if value == .active { session.activate() } else { session.deactivate() }
            }
        }
    }
}
