import SwiftUI
import UniformTypeIdentifiers
import UIKit

/// Standalone adaptation of VeilLink/UI/GameLobbyView.swift's LocalAIGameView.
/// Keep the original instrument hierarchy: status, ECLIPSE identity, quick controls,
/// board and a collapsed learning laboratory. Do not put training controls ahead
/// of the board or borrow the unrelated messenger/game-hall tab bar.
struct InstrumentHomeView: View {
    @StateObject private var engine = NativeGomokuAppController()
    @State private var choosingMatch = false
    @State private var showingDeveloperLab = false
    @State private var showingCoach = false
    @State private var showsAdvanced = false
    @AppStorage("gomoku.eclipse.measured-instruments.expanded.v1") private var showsMeasuredInstruments = true
    @State private var showsEclipseTrace = false
    @State private var showsModelSelection = false
    @State private var pendingModel: EclipseModelID?
    @State private var pendingCompute: EclipseComputeTier?
    @State private var matchExportURL: URL?
    @AppStorage("gomoku.eclipse.thinking-animation.v1") private var thinkingAnimationStyle = "vivid"

    @Environment(\.colorScheme) private var scheme
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var appearance = VeilAppearanceController.shared

    private var showingSearch: Bool { scenePhase == .active && engine.isThinking }
    private var canPlaceStone: Bool {
        engine.status == 0 && !engine.isThinking &&
        (engine.developerTeachingMode || engine.toMove == engine.humanColor)
    }

    var body: some View {
        NavigationView {
            ScrollView {
                // Faithful to VeilLink/UI/GameLobbyView.swift LocalAIGameView:
                // status → ECLIPSE identity → live runtime → controls → board.
                // The original VeilLink source, not a redesigned dashboard,
                // is the authority for hierarchy and materials.
                VStack(spacing: 14) {
                    statusCard
                    eclipseIdentity
                    // One VeilLink R17 runtime card. Thinking HUD lives
                    // inside the existing original material and layout,
                    // not as a second invented instrument or board overlay.
                    VStack(alignment: .leading, spacing: 8) {
                        // Preserve VeilLink's ORIGINAL widget byte-for-byte;
                        // only its host instrument disclosure is new.
                        Button {
                            showsMeasuredInstruments.toggle()
                        } label: {
                            HStack(spacing: 8) {
                                Label("实测仪表", systemImage: "cpu.fill")
                                    .font(.caption.monospaced().weight(.semibold))
                                    .foregroundColor(VeilTheme.goldBright)
                                Spacer(minLength: 3)
                                Text(showsMeasuredInstruments ? "收起" : "展开")
                                    .font(.caption2)
                                    .foregroundColor(VeilTheme.secondaryText)
                                Image(systemName: showsMeasuredInstruments
                                      ? "chevron.up" : "chevron.down")
                                    .font(.caption2)
                                    .foregroundColor(VeilTheme.goldBright)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("gomoku.eclipse.measured-instruments.toggle")
                        .accessibilityValue(showsMeasuredInstruments ? "已展开" : "已折叠")
                        // Keep the analysis action above the variable-height instruments,
                        // reachable even when the runtime card expands.
                        Button {
                            showsEclipseTrace = true
                        } label: {
                            Label("完整分析", systemImage: "arrow.up.right.square")
                                .font(.caption.weight(.medium))
                                .foregroundColor(VeilTheme.goldBright)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("gomoku.eclipse.visualization.open-analysis")
                        if showsMeasuredInstruments {
                            VeilEclipseRuntimeInstruments(
                                running: showingSearch,
                                start: showingSearch ? engine.searchStartedAt : nil,
                                lastNodes: engine.lastDecisionNodes,
                                lastMilliseconds: engine.lastDecisionMilliseconds,
                                trainedGames: engine.trainedGames
                            )
                        }
                        // THINKING HUD remains visible even with the instruments folded.
                        EclipseThinkingHUDView(engine: engine)
                    }
                    .veilCard()
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("gomoku.eclipse.runtime-source-card")
                    boardQuickControls
                    thinkingIntensityControls
                    board
                    if engine.status != 0 { resultCard }
                    advancedPanel
                }
                .padding(14)
            }
            .background(VeilAmbientBackground())
            .navigationTitle("五子棋 · 人机")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        showsModelSelection = true
                    } label: {
                        Label("模型", systemImage: "cpu")
                    }
                    .accessibilityIdentifier("gomoku.eclipse.model.open")
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("重开") { engine.reset() }
                        .foregroundColor(VeilTheme.goldBright)
                        .accessibilityIdentifier("gomoku.match.restart")
                }
            }
        }
        .foregroundColor(VeilTheme.text)
        .tint(VeilTheme.gold)
        .preferredColorScheme(appearance.preferredColorScheme)
        .onAppear { appearance.update(colorScheme: scheme) }
        .onChange(of: scheme) { appearance.update(colorScheme: $0) }
        .sheet(isPresented: $showsEclipseTrace) {
            EclipseAnalysisPresentation(engine: engine)
        }
        .sheet(isPresented: $showsModelSelection) {
            modelSelectionSheet
        }
        .confirmationDialog(
            "更改算力将结束当前对局并重开",
            isPresented: Binding(
                get: { pendingCompute != nil },
                set: { if !$0 { pendingCompute = nil } }
            )
        ) {
            if let tier = pendingCompute {
                Button("切换至 \(tier.title)算力并重开") {
                    engine.selectComputeTier(tier)
                    pendingCompute = nil
                }
            }
            Button("取消", role: .cancel) { pendingCompute = nil }
        } message: {
            Text("选择后将重新启动一局棋，旧棋局数据仍保持原来的模型和算力归属。")
        }
        .sheet(isPresented: $showingCoach) {
            GomokuCoachView(engine: engine)
        }
        .sheet(isPresented: $showingDeveloperLab) {
            GomokuDeveloperLearningLabView(
                engine: engine, authorization: engine.developerAuthorization
            )
        }
        .fileImporter(isPresented: $choosingMatch, allowedContentTypes: [.json]) { result in
            if case let .success(url) = result {
                engine.importMatch(from: url)
            }
        }
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            Picker("你的棋子", selection: Binding(
                get: { engine.humanIsBlack },
                set: { if $0 != engine.humanIsBlack { engine.toggleSide() } }
            )) {
                Text("黑 · 先手").tag(true)
                Text("白 · 后手").tag(false)
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("gomoku.match.side")

            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(statusText)
                        .font(.headline)
                        .foregroundColor(canPlaceStone ? VeilTheme.goldBright : VeilTheme.text)
                    Text("你 vs ECLIPSE \(engine.selectedModel.name) · 离线对局")
                        .font(.caption)
                        .foregroundColor(VeilTheme.secondaryText)
                }
                Spacer(minLength: 4)
                if showingSearch {
                    ProgressView()
                        .controlSize(.small)
                        .accessibilityLabel("ECLIPSE 正在计算")
                } else {
                    VeilIndicatorLamp(active: canPlaceStone, color: VeilTheme.goldBright)
                }
            }
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 84), spacing: 8)],
                spacing: 8
            ) {
                statusMetric("引擎", engine.activeThinkingRun?.backend
                    ?? engine.lastExecutionBackend
                    ?? engine.selectedModel.backendDescription)
                statusMetric("联网", "不需要")
                statusMetric("耗时", engine.lastDecisionMilliseconds.map { "\($0)ms" } ?? "—")
            }
            matchMoment
            if let executed = engine.lastExecutedModel {
                Text("上一手：\(executed.name) · \(engine.lastExecutionBackend ?? "Swift")")
                    .font(.caption2.monospacedDigit())
                    .foregroundColor(VeilTheme.secondaryText)
                    .accessibilityIdentifier("gomoku.eclipse.last-executed-model")
            }
            if engine.recoveryAvailable {
                Button {
                    _ = engine.restoreLastPlayingSession()
                } label: {
                    Label("恢复上次未完成棋局", systemImage: "arrow.counterclockwise.circle")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.plain)
                .foregroundColor(VeilTheme.goldBright)
                .accessibilityIdentifier("gomoku.match.resume")
            }
            if let warning = engine.fallbackWarning ?? engine.trainingWarning ?? engine.archiveWarning {
                Label(warning, systemImage: "exclamationmark.triangle")
                    .font(.caption2)
                    .foregroundColor(VeilTheme.danger)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .veilCard(emphasized: true)
        .accessibilityIdentifier("gomoku.instrument.status")
    }

    private var matchMoment: some View {
        let moment = currentMatchMoment
        return HStack(alignment: .top, spacing: 9) {
            Image(systemName: moment.icon)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(VeilTheme.goldBright)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 4) {
                Text(moment.title)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(VeilTheme.text)
                Text(moment.detail)
                    .font(.caption2)
                    .foregroundColor(VeilTheme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if engine.status != 0 {
                Button("回看") { showsEclipseTrace = true }
                    .font(.caption.weight(.semibold))
                    .buttonStyle(.plain)
                    .foregroundColor(VeilTheme.goldBright)
                    .accessibilityIdentifier("gomoku.match.moment.review")
            }
        }
        .padding(9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(VeilTheme.subtleFill,
                    in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("gomoku.match.moment")
    }

    private var currentMatchMoment: (title: String, detail: String, icon: String) {
        if engine.status == 3 {
            return ("势均力敌，平局。", "点 ECLIPSE 卡片回看这局，下一局再试一种走法。", "equal.circle")
        }
        if engine.status != 0 {
            if engine.status == engine.humanColor {
                return ("这局你赢了！", "点 ECLIPSE 卡片回看关键几手，记住自己的好棋。", "sparkles")
            }
            return ("这局有点难。", "回看最后几手，再找找可以提前防守的位置。", "arrow.uturn.backward.circle")
        }
        if engine.developerTeachingMode {
            return ("教学局面已就绪", "可查看真实搜索数据，也可以点棋盘交叉点演示。", "lightbulb")
        }
        if engine.isThinking {
            return ("ECLIPSE 正在接招", "\(engine.selectedModel.name) 正在搜索第 \(engine.state.moveCount + 1) 手；下方显示实际计算数据。", "bolt.heart")
        }
        if !canPlaceStone {
            return ("等待 ECLIPSE 落子", "如果搜索遇到问题，状态卡片会显示原因；你可以重开或切换模型。", "hourglass")
        }
        if engine.state.moveCount == 0 {
            return ("轮到你开局", "点棋盘交叉点落子；中部通常留有更多延伸方向。", "hand.point.up.left")
        }
        if let index = engine.state.lastMove {
            let move = "第 \(index / 15 + 1) 行、第 \(index % 15 + 1) 列"
            return ("轮到你了", "对手刚落在\(move)。先看看有没有必须应对的连四。", "eye")
        }
        return ("轮到你了", "先确认是否需要防守，再寻找自己的连线。", "eye")
    }

    // Same three-cell readout typography and surface as VeilLink game UI.
    private func statusMetric(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(.caption2, design: .monospaced).weight(.bold))
                .foregroundColor(VeilTheme.tertiaryText)
            Text(value)
                .font(.system(.caption2, design: .monospaced).weight(.semibold))
                .foregroundColor(VeilTheme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .background(VeilTheme.subtleFill)
        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var eclipseIdentity: some View {
        // Only the instrument header is periodically redrawn; the board and
        // its tap surface are not rebuilt at the telemetry refresh cadence.
        TimelineView(.periodic(from: .now,
                               by: showingSearch && !reduceMotion ? 0.5 : 5)) { _ in
            VeilEclipseIdentityCard(
                isThinking: showingSearch,
                matchFinished: engine.status != 0,
                lastCompletedMilliseconds: engine.lastDecisionMilliseconds,
                actualSearchStartedAt: showingSearch ? engine.searchStartedAt : nil,
                difficultyTitle: engine.selectedModel.name,
                liveMetrics: engine.realSearchMetrics,
                openTrace: { showsEclipseTrace = true }
            )
            .veilCard()
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("gomoku.eclipse.upper-compute-console")
        }
    }

    /// In regular widths the same compact VeilLink row is retained; larger
    /// content sizes and narrow split-screen layouts fall back to two rows
    /// instead of clipping the 6× tier or intercepting the board below.
    private var boardQuickControls: some View {
        VStack(alignment: .leading, spacing: 11) {
            if #available(iOS 16.0, *) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    modelSelector
                    Spacer(minLength: 3)
                    computeSelector
                    deepSearchToggle
                }
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 12) {
                        modelSelector
                        Spacer(minLength: 4)
                        computeSelector
                    }
                    deepSearchToggle
                }
            }
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 12) {
                        modelSelector
                        Spacer(minLength: 4)
                        computeSelector
                    }
                    deepSearchToggle
                }
            }
            HStack(spacing: 10) {
                Toggle(isOn: $engine.eclipseVisualizationEnabled) {
                    Label("AI 思考可视化", systemImage: "waveform.path.ecg")
                        .font(.caption.weight(.semibold))
                }
                .tint(VeilTheme.gold)
                .accessibilityIdentifier("gomoku.eclipse.visualization.quick-toggle")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(VeilTheme.elevated.opacity(0.82),
                    in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("gomoku.instrument.quick-controls")
    }

    /// Model identity is not the same thing as a generic difficulty slider.
    /// The chosen model is a real runtime dispatch policy with a stable ID,
    /// persisted across launches and (without modifying legacy records) games.
    private var modelSelector: some View {
        Button {
            showsModelSelection = true
        } label: {
            Label(engine.selectedModel.name, systemImage: "cpu")
                .font(.subheadline.weight(.semibold))
                .foregroundColor(VeilTheme.goldBright)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .buttonStyle(.plain)
        .fixedSize(horizontal: true, vertical: false)
        .accessibilityIdentifier("gomoku.eclipse.model.selector")
        .accessibilityLabel("选择模型，当前 \(engine.selectedModel.name)")
    }

    private var modelSelectionSheet: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        Image(systemName: "cpu.fill")
                            .foregroundColor(VeilTheme.goldBright)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("ECLIPSE / MODEL LIBRARY")
                                .font(.caption.monospaced().weight(.bold))
                                .foregroundColor(VeilTheme.goldBright)
                            Text("选择实际执行的搜索模型")
                                .font(.headline)
                                .foregroundColor(VeilTheme.text)
                        }
                    }
                    .padding(.bottom, 6)

                    if !engine.verifiedSelectableModels.contains(.astra30),
                       let generation3 = EclipseGeneration3ResearchCatalog.bundled,
                       let candidate = generation3.preferredResearchCandidate {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 8) {
                                Text(generation3.flagshipAliasName)
                                    .font(.headline)
                                    .foregroundColor(VeilTheme.text)
                                Spacer(minLength: 6)
                                Label("研究版 · 暂不可对弈", systemImage: "lock.fill")
                                    .font(.caption2.monospaced())
                                    .foregroundColor(VeilTheme.secondaryText)
                            }
                            Text("ECLIPSE 3.0 / \(candidate.researchRevision) · \(candidate.trees) 树 · \(candidate.features)D")
                                .font(.caption.monospaced())
                                .foregroundColor(VeilTheme.goldBright)
                            Text("SHA-256: \(String(candidate.sha256.prefix(16)))…")
                                .font(.caption.monospaced())
                                .foregroundColor(VeilTheme.goldBright)
                            Text("R07-249 研究检查点未完成原生加载核验；需要核验成功后才能选择，不能冒充 Astra/Sol 2.0。")
                                .font(.caption)
                                .foregroundColor(VeilTheme.secondaryText)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            VeilTheme.subtleFill,
                            in: RoundedRectangle(cornerRadius: 13, style: .continuous)
                        )
                        .accessibilityIdentifier("gomoku.eclipse.model.astra30.research-unavailable")
                    }

                    ForEach(engine.availableModels) { model in
                        Button {
                            requestModelSelection(model)
                        } label: {
                            HStack(spacing: 10) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(model.name)
                                        .font(.headline)
                                        .foregroundColor(VeilTheme.text)
                                    Text(model.description)
                                        .font(.caption)
                                        .foregroundColor(VeilTheme.secondaryText)
                                        .multilineTextAlignment(.leading)
                                    Text(model.backendDescription)
                                        .font(.caption2.monospaced())
                                        .foregroundColor(VeilTheme.goldBright)
                                        .multilineTextAlignment(.leading)
                                }
                                Spacer(minLength: 2)
                                VStack(alignment: .trailing, spacing: 6) {
                                    if model == engine.selectedModel {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundColor(VeilTheme.goldBright)
                                            .accessibilityLabel("当前模型")
                                    }
                                    Text("策略可更新")
                                        .font(.caption2.monospaced())
                                        .foregroundColor(VeilTheme.secondaryText)
                                }
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                model == engine.selectedModel
                                    ? VeilTheme.subtleFillStrong : VeilTheme.subtleFill,
                                in: RoundedRectangle(cornerRadius: 13, style: .continuous)
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("gomoku.eclipse.model.\(model.rawValue)")
                    }

                    Text("模型代际与应用版本、四档算力彼此独立。每个档位以原模型核准预算为上限，实际原生搜索深度、节点、宽度与时间均随档位变化。3.0 Astra 为 R07-249 实验可玩版，前 26D 特征仍待独立研究一致性验证。")
                        .font(.caption2)
                        .foregroundColor(VeilTheme.secondaryText)
                        .padding(.top, 6)
                }
                .padding(16)
            }
            .background(VeilInstrumentBackground())
            .navigationTitle("ECLIPSE 模型")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") { showsModelSelection = false }
                        .foregroundColor(VeilTheme.goldBright)
                }
            }
        }
        .modifier(EclipseLegacySheetDetents())
        .confirmationDialog(
            "切换模型将结束当前对局并重开",
            isPresented: Binding(
                get: { pendingModel != nil },
                set: { if !$0 { pendingModel = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let model = pendingModel {
                Button("切换至 \(model.name) 并重开") {
                    engine.selectModel(model)
                    pendingModel = nil
                    showsModelSelection = false
                }
            }
            Button("取消", role: .cancel) {
                pendingModel = nil
            }
        } message: {
            Text("这是一次真实的模型策略切换；旧对局保留在历史记录中，不会把两种模型的落子混成一局训练证据。")
        }
    }

    private func requestModelSelection(_ model: EclipseModelID) {
        guard model != engine.selectedModel else {
            showsModelSelection = false
            return
        }
        if engine.state.moveCount > 0 || engine.isThinking {
            pendingModel = model
        } else {
            engine.selectModel(model)
            showsModelSelection = false
        }
    }

    private var computeSelector: some View {
        Menu {
            ForEach(EclipseComputeTier.allCases) { tier in
                Button {
                    guard tier != engine.computeTier else { return }
                    if engine.state.moveCount > 0 || engine.isThinking {
                        pendingCompute = tier
                    } else {
                        engine.selectComputeTier(tier)
                    }
                } label: {
                    if tier == engine.computeTier {
                        Label(tier.title, systemImage: "checkmark")
                    } else {
                        Text(tier.title)
                    }
                }
            }
        } label: {
            HStack(spacing: 5) {
                Text("算力")
                Text(engine.computeTier.title)
                    .foregroundColor(VeilTheme.goldBright)
                Image(systemName: "chevron.up.chevron.down")
            }
            .font(.caption.weight(.medium))
            .foregroundColor(VeilTheme.text)
        }
        .accessibilityHint("四档算力真实调整当前模型的搜索深度、分支宽度、时间与节点预算；切换将重新开始对局")
        .accessibilityIdentifier("gomoku.eclipse.compute.selector")
    }

    // The original screenshot has an independent 1..10 THINKING STRENGTH
    // control. This augments the four coarse tiers; both alter native search
    // budgets, while model identity and compulsory tactical safety remain fixed.
    private var thinkingIntensityControls: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "brain.head.profile")
                    .foregroundColor(VeilTheme.goldBright)
                Text("思考强度")
                    .font(.headline.weight(.semibold))
                    .foregroundColor(VeilTheme.goldBright)
                Spacer()
                Text("\(engine.thinkingIntensity) / 10")
                    .font(.subheadline.monospacedDigit().weight(.semibold))
                    .foregroundColor(VeilTheme.secondaryText)
            }
            Slider(value: Binding(
                get: { Double(engine.thinkingIntensity) },
                set: { engine.thinkingIntensity = min(10, max(1, Int($0.rounded()))) }
            ), in: 1...10, step: 1)
            .tint(VeilTheme.goldBright)
            .accessibilityIdentifier("gomoku.eclipse.thinking-intensity.slider")
            Toggle(isOn: $engine.noSingleMoveTimeCutoff) {
                Text("取消单步搜索时间截止")
                    .font(.subheadline.weight(.medium))
            }
            .tint(VeilTheme.goldBright)
            .accessibilityIdentifier("gomoku.eclipse.thinking-intensity.no-time-cutoff")
            Text("滑块真实调整搜索深度、宽度与节点预算，下一手生效。取消时间截止后仍受搜索深度、节点上限和取消控制约束。")
                .font(.caption)
                .foregroundColor(VeilTheme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .background(VeilTheme.elevated.opacity(0.84),
                    in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("gomoku.eclipse.thinking-intensity")
    }

    private var deepSearchToggle: some View {
        Toggle(isOn: Binding(
            get: { engine.searchMode == .full },
            set: { engine.searchMode = $0 ? .full : .economy }
        )) {
            Text("深度搜索").font(.caption.weight(.semibold))
        }
        .tint(VeilTheme.gold)
        .fixedSize(horizontal: true, vertical: false)
        .accessibilityIdentifier("gomoku.eclipse.search-mode")
    }

    private var board: some View {
        GomokuBoardView(
            state: engine.state,
            localPlayer: engine.humanIsBlack ? .host : .guest,
            enabled: canPlaceStone,
            eclipseThinking: showingSearch,
            actualSearchStartedAt: engine.searchStartedAt,
            eclipseVisualizationEnabled: engine.eclipseVisualizationEnabled,
            eclipseTraceStore: engine.eclipseTraceStore,
            eclipseSessionID: engine.sessionID,
            eclipseBoardTurn: engine.state.moveCount,
            eclipseMatchPlaying: engine.status == 0,
            eclipseNativeTracePump: { engine.ingestNativeVeilLinkBranches() },
            eclipseTeachingReviewAvailable:
                engine.thinkingHUDSnapshot().hasTeachingReview,
            eclipseTeachingCandidate: {
                guard engine.eclipseVisualizationEnabled else { return nil }
                return engine.thinkingHUDSnapshot().visibleTeachingCandidate
            },
            eclipseTeachingRootRanks: {
                guard engine.eclipseVisualizationEnabled else { return [] }
                if engine.developerTeachingMode
                    && engine.developerAuthorization.isAuthorized {
                    return engine.thinkingHUDSnapshot().visibleTeachingRanks
                }
                // Real C++ ranked roots: no fabricated heatmap or probability.
                return engine.liveVisualizationRootRanks()
            },
            eclipseTeachingPVPrefix: {
                guard engine.eclipseVisualizationEnabled else { return [] }
                return engine.visualizationPVPreview()
            },
            onMove: { engine.play($0) }
        )
        // The wood board already owns its material and 5.5% edge-safe grid
        // inset. Adding a second 16pt-padded instrument plate wasted 32pt of
        // usable width on small phones, shrinking stones and tap targets.
        // Keep the ScrollView's outer 14pt gutter, without a nested frame.
        .frame(maxWidth: .infinity)
        .accessibilityIdentifier("gomoku.instrument.board")
    }

    private var resultCard: some View {
        HStack(spacing: 9) {
            Image(systemName: engine.status == 3 ? "equal.circle" : "flag.checkered")
                .foregroundColor(VeilTheme.goldBright)
            Text(statusText).font(.subheadline.weight(.semibold))
            Spacer()
            Button("再来一局") { engine.reset() }
                .font(.caption.weight(.semibold))
                .foregroundColor(VeilTheme.goldBright)
        }
        .veilCard()
    }

    private var advancedPanel: some View {
        VStack(spacing: 9) {
            Button {
                showsAdvanced.toggle()
                if showsAdvanced { engine.refreshCoachProfile() }
            } label: {
                HStack(spacing: 9) {
                    Image(systemName: "slider.horizontal.3")
                        .foregroundColor(VeilTheme.gold)
                    Text("训练与高级设置")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(VeilTheme.text)
                    Spacer(minLength: 6)
                    Text("已验证 \(engine.trainedGames) 局")
                        .font(.caption2.monospacedDigit())
                        .foregroundColor(VeilTheme.secondaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Image(systemName: showsAdvanced ? "chevron.up" : "chevron.down")
                        .font(.caption.bold())
                        .foregroundColor(VeilTheme.goldBright)
                }
                .padding(12)
                .background(VeilTheme.elevated.opacity(0.82),
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("gomoku.training.advanced.toggle")
            .accessibilityValue(showsAdvanced ? "已展开" : "已收起")

            if showsAdvanced {
                learningCard
                historyCard
                appearanceCard
            }
        }
    }

    private var learningCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "brain.head.profile")
                    .foregroundColor(VeilTheme.gold)
                VStack(alignment: .leading, spacing: 3) {
                    Text("本地自学习棋手")
                        .font(.subheadline.weight(.bold))
                    Text(learningSummary)
                        .font(.caption.monospacedDigit())
                        .foregroundColor(VeilTheme.goldBright)
                }
                Spacer(minLength: 0)
                if engine.isCoachLoading || engine.isInitialTrainingAuditRunning {
                    ProgressView().controlSize(.mini)
                }
            }
            Text("仅使用本机校验通过的五子棋记录；导入的棋谱不会自动冒充本机训练经验。")
                .font(.caption)
                .foregroundColor(VeilTheme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)

            Toggle(isOn: $engine.eclipseVisualizationEnabled) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("棋盘思考可视化").font(.caption.weight(.semibold))
                    Text("正式对局也可显示真实分支、已完成深度候选与主变；未提供的数据保持空白。")
                        .font(.caption2)
                        .foregroundColor(VeilTheme.secondaryText)
                }
            }
            .tint(VeilTheme.gold)
            .accessibilityIdentifier("gomoku.eclipse.live-trace.toggle")

            Toggle("增强思考动画", isOn: Binding(
                get: { thinkingAnimationStyle != "calm" },
                set: { thinkingAnimationStyle = $0 ? "vivid" : "calm" }
            ))
            .tint(VeilTheme.gold)
            .accessibilityIdentifier("gomoku.eclipse.animation.detail")

            HStack(spacing: 8) {
                Image(systemName: "cpu").foregroundColor(VeilTheme.goldBright)
                VStack(alignment: .leading, spacing: 2) {
                    Text("ECLIPSE 原生搜索")
                        .font(.caption.weight(.semibold))
                    Text("统一原生战术安全门、训练排序与深度搜索")
                        .font(.caption2)
                        .foregroundColor(VeilTheme.secondaryText)
                }
            }

            Menu {
                ForEach(GomokuFormationMode.allCases) { mode in
                    Button {
                        engine.formationMode = mode
                    } label: {
                        if mode == engine.formationMode {
                            Label(mode.title, systemImage: "checkmark")
                        } else {
                            Text(mode.title)
                        }
                    }
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "brain.head.profile")
                    Text("阵法学习").font(.caption.weight(.semibold))
                    Spacer(minLength: 0)
                    Text(engine.formationMode.title)
                        .font(.caption2)
                    Image(systemName: "chevron.up.chevron.down")
                }
                .foregroundColor(VeilTheme.goldBright)
                .padding(10)
                .background(VeilTheme.subtleFillStrong,
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .accessibilityIdentifier("gomoku.formation.menu")
            Text("阵法偏好通过原生引擎影响排序，不提供未发生落点建议。")
                .font(.caption2)
                .foregroundColor(VeilTheme.secondaryText)
            trainingSection
            coachSection

            Button {
                showingDeveloperLab = true
            } label: {
                Label("开发训练室 · 设备身份验证", systemImage: "lock.shield")
                    .font(.caption.weight(.semibold))
            }
            .buttonStyle(VeilPhysicalButtonStyle())
        }
        .veilCard()
        .accessibilityIdentifier("gomoku.training.learning-card")
    }

    private var learningSummary: String {
        if let profile = engine.coachProfile {
            return "已验证 \(profile.verifiedSelfPlayGames) 局 · \(profile.rememberedPositions) 个局面"
        }
        return engine.isInitialTrainingAuditRunning
            ? "正在核验本机训练库"
            : "已验证 \(engine.trainedGames) 局 · 局面统计待载入"
    }

    private var trainingSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                Image(systemName: "repeat.circle")
                    .foregroundColor(VeilTheme.gold)
                Text("原生 Bot 自对弈训练")
                    .font(.caption.weight(.bold))
                Spacer(minLength: 0)
                Text("已验证 \(engine.trainedGames) 局")
                    .font(.caption2.monospacedDigit())
                    .foregroundColor(VeilTheme.goldBright)
            }
            Text("本机离线自对弈；仅经完整胜负验证及去重的记录计数。")
                .font(.caption2)
                .foregroundColor(VeilTheme.secondaryText)
            Toggle("允许原生 Bot 使用已保存的自对弈经验",
                   isOn: $engine.selfPlayLearningEnabled)
                .font(.caption)
                .tint(VeilTheme.gold)

            if engine.isNativeTraining {
                ProgressView(value: Double(engine.trainingAttempted),
                             total: Double(max(1, engine.trainingTarget)))
                HStack {
                    Text("\(engine.trainingAttempted) / \(engine.trainingTarget) · 拒收 \(engine.trainingRejected)")
                        .font(.caption.monospacedDigit())
                    Spacer()
                    Button("停止训练") { engine.stopNativeSelfPlay() }
                        .font(.caption.weight(.semibold))
                        .foregroundColor(VeilTheme.goldBright)
                }
            } else {
                Menu {
                    Button("原生自对弈 10 局") {
                        engine.beginNativeSelfPlay(games: 10)
                    }
                    Button("原生自对弈 100 局") {
                        engine.beginNativeSelfPlay(games: 100)
                    }
                    Button("原生自对弈 1000 局（长时间前台运行）") {
                        engine.beginNativeSelfPlay(games: 1000)
                    }
                } label: {
                    Label("开始真正的 Bot 自对弈", systemImage: "play.circle.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(VeilTheme.goldBright)
                }
                .disabled(engine.isBootstrappingSeed || engine.isInitialTrainingAuditRunning)
            }
            Button {
                engine.prepareNativeTrainingExport()
            } label: {
                Label(engine.isExportingNativeTraining
                      ? "正在复验并导出训练记录"
                      : "导出自对弈明细（逐手棋谱）",
                      systemImage: "square.and.arrow.up")
                    .font(.caption.weight(.semibold))
            }
            .buttonStyle(VeilPhysicalButtonStyle())
            .disabled(engine.isExportingNativeTraining || engine.isNativeTraining
                      || engine.isInitialTrainingAuditRunning || engine.trainedGames == 0)
            .accessibilityIdentifier("gomoku.training.export.verified")
            if let exported = engine.nativeTrainingExportURL {
                if #available(iOS 16.0, *) {
                    ShareLink(item: exported) {
                        Label("分享已验证的自对弈 JSON", systemImage: "square.and.arrow.up")
                            .font(.caption.weight(.semibold))
                    }
                    .accessibilityIdentifier("gomoku.training.share.verified")
                } else {
                    EclipseLegacyShareButton(url: exported,
                        title: "分享已验证的自对弈 JSON")
                        .accessibilityIdentifier("gomoku.training.share.verified")
                }
            }
            if let warning = engine.trainingWarning {
                Text(warning)
                    .font(.caption2)
                    .foregroundColor(VeilTheme.danger)
            }
        }
        .padding(10)
        .background(VeilTheme.subtleFillStrong,
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .accessibilityIdentifier("gomoku.training.native-selfplay")
    }

    private var coachSection: some View {
        VStack(alignment: .leading, spacing: 5) {
            if let profile = engine.coachProfile {
                Text("个性化教练 · Lv\(profile.level) · \(profile.favoriteOpening)")
                    .font(.caption.weight(.semibold))
                Text(profile.nextLesson)
                    .font(.caption2)
                    .foregroundColor(VeilTheme.secondaryText)
                Text(profile.reviewFocus)
                    .font(.caption2)
                    .foregroundColor(VeilTheme.secondaryText)
            } else {
                Text("个人教练 · 等待本机数据分析")
                    .font(.caption.weight(.semibold))
            }
            Button("查看个人教练与真实学习统计") {
                showingCoach = true
            }
            .font(.caption.weight(.semibold))
            .foregroundColor(VeilTheme.goldBright)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(VeilTheme.gold.opacity(0.08),
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var historyCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("棋谱与本机档案")
                .font(.subheadline.weight(.semibold))
            Text("已归档 \(engine.archivedGames) 局 · 棋谱导入只进入档案，不自动生成本机学习证据。")
                .font(.caption)
                .foregroundColor(VeilTheme.secondaryText)
            HStack(spacing: 10) {
                Button {
                    choosingMatch = true
                } label: {
                    Label("导入棋谱", systemImage: "square.and.arrow.down")
                }
                Button {
                    matchExportURL = engine.exportRecentMatch()
                } label: {
                    Label("准备导出", systemImage: "square.and.arrow.up")
                }
            }
            .font(.caption.weight(.semibold))
            .buttonStyle(VeilPhysicalButtonStyle())
            if let matchExportURL {
                if #available(iOS 16.0, *) {
                    ShareLink(item: matchExportURL) {
                        Label("分享最新棋谱", systemImage: "square.and.arrow.up")
                            .font(.caption.weight(.semibold))
                    }
                    .accessibilityIdentifier("gomoku.match.share")
                } else {
                    EclipseLegacyShareButton(url: matchExportURL, title: "分享最新棋谱")
                        .accessibilityIdentifier("gomoku.match.share")
                }
            }
        }
        .veilCard()
    }

    private var appearanceCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("拟物仪器外观", systemImage: "circle.lefthalf.filled")
                .font(.subheadline.weight(.semibold))
            Picker("颜色模式", selection: $appearance.colorMode) {
                ForEach(VeilColorMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("gomoku.instrument.appearance")
            Text("仪器风格固定；仅切换浅色、深色或跟随系统。")
                .font(.caption2)
                .foregroundColor(VeilTheme.secondaryText)
            Text("Gomoku V\(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—") \("RC1") · Build \(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—")")
                .font(.caption2.monospacedDigit())
                .foregroundColor(VeilTheme.secondaryText)
                .accessibilityIdentifier("gomoku.app.version")
        }
        .veilCard()
    }

    private var statusText: String {
        switch engine.status {
        case 1: return "黑方获胜"
        case 2: return "白方获胜"
        case 3: return "平局"
        default:
            if engine.developerTeachingMode { return "私有阵法教学进行中" }
            if engine.isThinking { return "ECLIPSE 正在思考" }
            return canPlaceStone ? "轮到你落子" : "等待 ECLIPSE 落子"
        }
    }
}

private struct EclipseLegacySheetDetents: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 16.0, *) {
            content.presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        } else {
            content
        }
    }
}

private struct EclipseAnalysisPresentation: View {
    @ObservedObject var engine: NativeGomokuAppController
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        let active = scenePhase == .active && engine.isThinking
        TimelineView(.periodic(from: .now, by: active ? 0.5 : 30)) { _ in
            VeilEclipseTraceSheet(
                isThinking: active,
                matchFinished: engine.status != 0,
                lastCompletedMilliseconds: engine.lastDecisionMilliseconds,
                actualSearchStartedAt: active ? engine.searchStartedAt : nil,
                committedMoves: engine.completedMoves,
                difficultyTitle: engine.selectedModel.name,
                searchModeTitle: engine.searchMode.title,
                liveMetrics: engine.realSearchMetrics,
                archivedMatchPage: engine.historyPage(offset:limit:)
            )
        }
    }
}

struct EclipseLegacyShareButton: View {
    let url: URL
    let title: String
    @State private var sharing = false

    var body: some View {
        Button {
            sharing = true
        } label: {
            Label(title, systemImage: "square.and.arrow.up")
                .font(.caption.weight(.semibold))
        }
        .sheet(isPresented: $sharing) {
            EclipseLegacyActivityShare(url: url)
        }
    }
}

private struct EclipseLegacyActivityShare: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
