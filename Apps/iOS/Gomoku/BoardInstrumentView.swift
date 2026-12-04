import SwiftUI
import UIKit

private struct VeilBoardTapSurface: UIViewRepresentable {
    let enabled: Bool
    let onTap: (CGPoint) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onTap: onTap)
    }

    func makeUIView(context: Context) -> UIView {
        let view = UIView(frame: .zero)
        view.backgroundColor = .clear
        let tap = UITapGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleTap(_:))
        )
        tap.cancelsTouchesInView = false
        tap.delegate = context.coordinator
        view.addGestureRecognizer(tap)
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        context.coordinator.onTap = onTap
        view.isUserInteractionEnabled = enabled
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var onTap: (CGPoint) -> Void

        init(onTap: @escaping (CGPoint) -> Void) {
            self.onTap = onTap
        }

        @objc func handleTap(_ recognizer: UITapGestureRecognizer) {
            guard recognizer.state == .ended, let view = recognizer.view else { return }
            onTap(recognizer.location(in: view))
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            true
        }
    }
}

/// Decorative motion shared by Swift, Astra and Fusion searches. It uses no
/// candidate coordinates, scores or predicted continuation from the engine.
private struct NativeBoardThinkingLights: View {
    let side: CGFloat
    let margin: CGFloat
    let step: CGFloat

    var body: some View {
        TimelineView(.animation(minimumInterval:
            ProcessInfo.processInfo.isLowPowerModeEnabled ? 1.0 / 12.0 : 1.0 / 30.0
        )) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            Canvas(opaque: false, rendersAsynchronously: false) { context, _ in
                let extent = side - margin * 2
                let center = CGPoint(x: side / 2, y: side / 2)
                let scanY = margin + extent * CGFloat(0.5 + 0.5 * sin(time * 2.4))
                let scanX = margin + extent * CGFloat(0.5 + 0.5 * cos(time * 1.7))
                var horizontal = Path()
                horizontal.move(to: CGPoint(x: margin, y: scanY))
                horizontal.addLine(to: CGPoint(x: side - margin, y: scanY))
                context.stroke(horizontal, with: .color(VeilTheme.goldBright.opacity(0.26)),
                               lineWidth: 1.4)
                var vertical = Path()
                vertical.move(to: CGPoint(x: scanX, y: margin))
                vertical.addLine(to: CGPoint(x: scanX, y: side - margin))
                context.stroke(vertical, with: .color(VeilTheme.paleMetal.opacity(0.20)),
                               lineWidth: 1.0)

                // Two breathing rings and twelve orbiting sparks add motion
                // without ever marking a candidate intersection.
                for ring in 0..<2 {
                    let phase = time * (ring == 0 ? 2.7 : -2.1)
                    let radius = step * CGFloat(2.0 + Double(ring) * 1.05
                        + 0.22 * sin(phase))
                    let circle = Path(ellipseIn: CGRect(
                        x: center.x - radius, y: center.y - radius,
                        width: radius * 2, height: radius * 2
                    ))
                    context.stroke(circle,
                                   with: .color(VeilTheme.goldBright.opacity(
                                    ring == 0 ? 0.18 : 0.12)),
                                   lineWidth: ring == 0 ? 1.2 : 0.8)
                }
                for spark in 0..<12 {
                    let angle = time * (spark.isMultiple(of: 2) ? 2.8 : -2.2)
                        + Double(spark) * .pi / 6
                    let orbit = step * CGFloat(spark.isMultiple(of: 3) ? 2.0 : 3.05)
                    let point = CGPoint(x: center.x + orbit * CGFloat(cos(angle)),
                                        y: center.y + orbit * CGFloat(sin(angle)))
                    let diameter: CGFloat = spark.isMultiple(of: 3) ? 3.6 : 2.2
                    context.fill(Path(ellipseIn: CGRect(
                        x: point.x - diameter / 2, y: point.y - diameter / 2,
                        width: diameter, height: diameter
                    )), with: .color((spark.isMultiple(of: 2)
                        ? VeilTheme.goldBright : VeilTheme.paleMetal).opacity(0.58)))
                }

                // Short moving edge traces frame the board but leave the
                // grid and stones readable at every phase.
                let edgePhase = CGFloat((time * 0.55).truncatingRemainder(dividingBy: 1))
                for edge in 0..<4 {
                    let start = margin + extent * edgePhase
                    let end = min(side - margin, start + step * 1.7)
                    var trace = Path()
                    switch edge {
                    case 0:
                        trace.move(to: CGPoint(x: start, y: margin))
                        trace.addLine(to: CGPoint(x: end, y: margin))
                    case 1:
                        trace.move(to: CGPoint(x: side - margin, y: start))
                        trace.addLine(to: CGPoint(x: side - margin, y: end))
                    case 2:
                        trace.move(to: CGPoint(x: side - end, y: side - margin))
                        trace.addLine(to: CGPoint(x: side - start, y: side - margin))
                    default:
                        trace.move(to: CGPoint(x: margin, y: side - end))
                        trace.addLine(to: CGPoint(x: margin, y: side - start))
                    }
                    context.stroke(trace,
                                   with: .color(VeilTheme.goldBright.opacity(0.50)),
                                   style: StrokeStyle(lineWidth: 2.0, lineCap: .round))
                }
                for (order, index) in [48, 56, 112, 168, 176].enumerated() {
                    let phase = time * 4.0 + Double(order) * 1.3
                    let radius = step * CGFloat(0.28 + 0.18 * (1 + sin(phase)))
                    let point = CGPoint(x: margin + CGFloat(index % 15) * step,
                                        y: margin + CGFloat(index / 15) * step)
                    let circle = Path(ellipseIn: CGRect(x: point.x - radius,
                                                        y: point.y - radius,
                                                        width: radius * 2,
                                                        height: radius * 2))
                    context.stroke(circle,
                                   with: .color(VeilTheme.goldBright.opacity(0.20 + 0.12 * (1 + sin(phase)))),
                                   lineWidth: 1.2)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct GomokuBoardView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("gomoku.eclipse.thinking-animation.v1") private var animationStyle = "vivid"
    @State private var impactIndex: Int?
    @State private var impactScale: CGFloat = 1
    let state: GomokuState
    let localPlayer: MiniGamePlayer
    let enabled: Bool
    var eclipseThinking = false
    var actualSearchStartedAt: Date? = nil
    var eclipseVisualizationEnabled = false
    var eclipseTraceStore: VeilEclipseSearchTraceStore? = nil
    var eclipseSessionID = ""
    var eclipseBoardTurn = 0
    var eclipseMatchPlaying = true
    /// Optional real C++ completed-depth candidate provider for live play
    /// and read-only teaching analysis.
    /// Keep native rank/PV review visible after read-only teaching analysis.
    /// Formal games display the same real evidence only while searching.
    var eclipseNativeTracePump: (() -> Void)? = nil
    var eclipseTeachingReviewAvailable = false
    var eclipseTeachingCandidate: (() -> Int?)? = nil
    var eclipseTeachingRootRanks: (() -> [Int])? = nil
    var eclipseTeachingPVPrefix: (() -> [Int])? = nil
    let onMove: (Int) -> Void

    private let starPoints = [48, 56, 112, 168, 176]

    var body: some View {
        VStack(spacing: 11) {
            GeometryReader { proxy in
                let side = min(proxy.size.width, proxy.size.height)
                let margin = side * 0.055
                let step = (side - margin * 2) / CGFloat(GomokuState.size - 1)

                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(Color(red: 0.42, green: 0.29, blue: 0.15).opacity(0.46))
                        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(VeilTheme.hairline, lineWidth: 1))

                    gomokuGrid(side: side, margin: margin, step: step)
                        .stroke(Color.white.opacity(0.27), lineWidth: 0.65)

                    ForEach(starPoints, id: \.self) { index in
                        let point = gomokuPoint(index: index, margin: margin, step: step)
                        Circle().fill(Color.white.opacity(0.42)).frame(width: 4.2, height: 4.2).position(point)
                    }

                    // Shared thinking animation for every native model, including
                    // F3. These moving lights are decorative, never move hints.
                    if eclipseThinking && animationStyle != "calm" && !reduceMotion {
                        NativeBoardThinkingLights(side: side, margin: margin, step: step)
                            .frame(width: side, height: side)
                    }

                    // Validated branches from the active search. Hypothetical
                    // stones cannot intercept touches or become played moves.
                    if eclipseThinking && eclipseVisualizationEnabled,
                       let eclipseTraceStore {
                        VeilEclipseBoardThoughtField(
                            isThinking: eclipseThinking,
                            actualSearchStartedAt: actualSearchStartedAt,
                            enabled: eclipseVisualizationEnabled,
                            searchTrace: eclipseTraceStore,
                            sessionID: eclipseSessionID,
                            turn: eclipseBoardTurn,
                            matchPlaying: eclipseMatchPlaying
                        )
                        .frame(width: side, height: side)
                        .allowsHitTesting(false)
                    }

                    // THE ORIGINAL VeilLink branch renderer is unchanged.
                    // This tiny bridge only pumps the actual C++ root/reply
                    // paths into its pre-existing session-checked trace store.
                    if eclipseThinking && eclipseVisualizationEnabled,
                       let pump = eclipseNativeTracePump {
                        EclipseNativeVeilLinkTracePump(onTick: pump)
                            .frame(width: 1, height: 1)
                            .allowsHitTesting(false)
                    }

                    // Real native root shortlist in rank order, cap 16.
                    // This is NOT a probability heatmap: ordinal intensity
                    // merely reflects which roots the search considered first.
                    // Rate-limited to the HUD budget; never intercepts touches.
                    if (eclipseThinking || eclipseTeachingReviewAvailable)
                       && eclipseVisualizationEnabled,
                       let ranksProvider = eclipseTeachingRootRanks {
                        TimelineView(.periodic(
                            from: .now, by: ProcessInfo.processInfo.isLowPowerModeEnabled
                                || reduceMotion ? 1.0 : 0.5
                        )) { _ in
                            let ranked = ranksProvider()
                            Canvas(opaque: false, rendersAsynchronously: false) { context, _ in
                                for (rank, index) in ranked.prefix(16).enumerated() {
                                    guard (0..<225).contains(index),
                                          state.value(at: index) == 0 else { continue }
                                    let point = gomokuPoint(
                                        index: index, margin: margin, step: step
                                    )
                                    let intensity = 1.0 - Double(rank) / 16.0
                                    let radius = step * 0.36
                                    let halo = Path(ellipseIn: CGRect(
                                        x: point.x - radius, y: point.y - radius,
                                        width: radius * 2, height: radius * 2
                                    ))
                                    context.fill(halo, with: .color(
                                        VeilTheme.goldBright.opacity(0.08 + 0.35 * intensity)
                                    ))
                                }
                            }
                            .frame(width: side, height: side)
                        }
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                    }

                    // Real, board-replayed native exact-TT principal
                    // variation PREFIX. Every hop is hypothetical, never
                    // presented as a forced win or an actual played stone.
                    if (eclipseThinking || eclipseTeachingReviewAvailable)
                       && eclipseVisualizationEnabled,
                       let pvProvider = eclipseTeachingPVPrefix {
                        TimelineView(.periodic(
                            from: .now, by: ProcessInfo.processInfo.isLowPowerModeEnabled
                                || reduceMotion ? 1.0 : 0.5
                        )) { _ in
                            let pv = pvProvider()
                            Canvas(opaque: false, rendersAsynchronously: false) { context, _ in
                                let verified = Array(pv.prefix(16).filter {
                                    (0..<225).contains($0) && state.value(at: $0) == 0
                                })
                                guard !verified.isEmpty else { return }
                                var path = Path()
                                for (offset, index) in verified.enumerated() {
                                    let point = gomokuPoint(
                                        index: index, margin: margin, step: step
                                    )
                                    if offset == 0 { path.move(to: point) }
                                    else { path.addLine(to: point) }
                                    let radius = step * 0.22
                                    let ring = Path(ellipseIn: CGRect(
                                        x: point.x - radius, y: point.y - radius,
                                        width: radius * 2, height: radius * 2
                                    ))
                                    context.stroke(ring, with: .color(
                                        VeilTheme.paleMetal.opacity(0.9)
                                    ), lineWidth: 1.5)
                                }
                                context.stroke(path, with: .color(
                                    VeilTheme.paleMetal.opacity(0.6)
                                ), style: StrokeStyle(
                                    lineWidth: 1, lineCap: .round, dash: [2, 3]
                                ))
                            }
                            .frame(width: side, height: side)
                        }
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                    }

                    // Native completed-depth candidate on the original board.
                    // Do not invent a best move before one full depth finishes.
                    if (eclipseThinking || eclipseTeachingReviewAvailable)
                       && eclipseVisualizationEnabled,
                       let candidateProvider = eclipseTeachingCandidate {
                        TimelineView(.periodic(
                            from: .now, by: ProcessInfo.processInfo.isLowPowerModeEnabled
                                || reduceMotion ? 1.0 : 0.5
                        )) { _ in
                            if let index = candidateProvider(),
                               (0..<225).contains(index),
                               state.value(at: index) == 0 {
                                let point = gomokuPoint(
                                    index: index, margin: margin, step: step
                                )
                                Circle()
                                    .stroke(
                                        VeilTheme.goldBright.opacity(0.85),
                                        style: StrokeStyle(lineWidth: 1.3, dash: [3, 3])
                                    )
                                    .frame(width: step * 0.9, height: step * 0.9)
                                    .position(point)
                                    .accessibilityLabel("真实搜索：已完成深度的当前最佳候选，尚未落子")
                            }
                        }
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                    }

                    if state.winningLine.count >= 5,
                       let first = state.winningLine.first,
                       let last = state.winningLine.last {
                        Path { path in
                            path.move(to: gomokuPoint(index: first, margin: margin, step: step))
                            path.addLine(to: gomokuPoint(index: last, margin: margin, step: step))
                        }
                        .stroke(VeilTheme.gold.opacity(0.9), style: StrokeStyle(lineWidth: max(2, step * 0.12), lineCap: .round))
                    }

                    ForEach(0..<(GomokuState.size * GomokuState.size), id: \.self) { index in
                        let value = state.value(at: index)
                        if value != 0 {
                            let point = gomokuPoint(index: index, margin: margin, step: step)
                            Circle()
                                .fill(value == 1 ? Color.black.opacity(0.96) : Color.white.opacity(0.96))
                                .frame(width: step * 0.82, height: step * 0.82)
                                .overlay(
                                    Circle().stroke(state.lastMove == index ? VeilTheme.gold : (value == 1 ? Color.white.opacity(0.16) : Color.black.opacity(0.24)), lineWidth: state.lastMove == index ? 2 : 0.7)
                                )
                                .shadow(color: Color.black.opacity(0.28), radius: 1.4, x: 0, y: 1)
                                .position(point)
                                .transition(.scale.combined(with: .opacity))
                        }
                    }

                    // Original VeilLink R17: a single event-bound impact pulse.
                    // It never displays a candidate move or intercepts a drag.
                    if animationStyle != "calm" && !eclipseSessionID.isEmpty && !reduceMotion,
                       let index = impactIndex, state.lastMove == index {
                        let center = gomokuPoint(index: index, margin: margin, step: step)
                        Circle()
                            .stroke(VeilTheme.goldBright.opacity(Double(1 - impactScale)), lineWidth: 2)
                            .frame(width: step * (0.7 + 1.5 * impactScale),
                                   height: step * (0.7 + 1.5 * impactScale))
                            .position(center)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                        Circle()
                            .stroke(VeilTheme.paleMetal.opacity(Double(0.45 * (1 - impactScale))),
                                    lineWidth: 1)
                            .frame(width: step * (0.8 + 2.2 * impactScale),
                                   height: step * (0.8 + 2.2 * impactScale))
                            .position(center)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }

                    VeilBoardTapSurface(enabled: enabled) { location in
                        guard enabled, step > 0 else { return }
                        let col = Int(round((location.x - margin) / step))
                        let row = Int(round((location.y - margin) / step))
                        guard (0..<GomokuState.size).contains(row), (0..<GomokuState.size).contains(col) else { return }
                        let point = CGPoint(x: margin + CGFloat(col) * step, y: margin + CGFloat(row) * step)
                        let dx = location.x - point.x
                        let dy = location.y - point.y
                        guard hypot(dx, dy) <= step * 0.52 else { return }
                        let index = row * GomokuState.size + col
                        guard state.value(at: index) == 0 else { return }
                        onMove(index)
                    }
                }
                .frame(width: side, height: side)
                .animation(VeilMotionPolicy.animation(.resolve, reduceMotionRequested: reduceMotion), value: state.moveCount)
                .onChange(of: state.lastMove) { index in
                    guard animationStyle != "calm", !eclipseSessionID.isEmpty,
                          !reduceMotion, let index else {
                        impactIndex = nil
                        impactScale = 1
                        return
                    }
                    impactIndex = index
                    impactScale = 0
                    withAnimation(.easeOut(duration: 0.5)) { impactScale = 1 }
                }
            }
            .aspectRatio(1, contentMode: .fit)

            HStack {
                Text(localPlayer == .host ? "你执黑 · 先手" : "你执白 · 后手")
                Spacer()
                Text(enabled ? "轻触交叉点落子" : "等待对方")
            }
            .font(.caption)
            .foregroundColor(enabled ? VeilTheme.gold : VeilTheme.secondaryText)
        }
        .accessibilityRepresentation {
            VStack {
                Text("五子棋棋盘，已进行 \(state.moveCount) 手")
                ForEach(0..<GomokuState.size, id: \.self) { row in
                    HStack {
                        ForEach(0..<GomokuState.size, id: \.self) { col in
                            let index = row * GomokuState.size + col
                            let stone = state.value(at: index)
                            Button("第 \(row + 1) 行，第 \(col + 1) 列，\(stone == 1 ? "黑棋" : stone == 2 ? "白棋" : "空位")") {
                                if enabled && stone == 0 { onMove(index) }
                            }
                            .disabled(!enabled || stone != 0)
                        }
                    }
                }
            }
        }
    }

    private func gomokuPoint(index: Int, margin: CGFloat, step: CGFloat) -> CGPoint {
        CGPoint(x: margin + CGFloat(index % GomokuState.size) * step,
                y: margin + CGFloat(index / GomokuState.size) * step)
    }

    private func gomokuGrid(side: CGFloat, margin: CGFloat, step: CGFloat) -> Path {
        Path { path in
            for value in 0..<GomokuState.size {
                let offset = margin + CGFloat(value) * step
                path.move(to: CGPoint(x: margin, y: offset))
                path.addLine(to: CGPoint(x: side - margin, y: offset))
                path.move(to: CGPoint(x: offset, y: margin))
                path.addLine(to: CGPoint(x: offset, y: side - margin))
            }
        }
    }
}
