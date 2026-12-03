import SwiftUI

/// Interactive night-sky overlay displaying a god's mythological constellations.
public struct ConstellationCanvasView: View {
    let constellations: [ConstellationSpec]
    let litCount: Int
    let selectedConstellation: ConstellationSpec?
    let isOperationRunning: Bool
    let reduceMotion: Bool
    let onSelect: (ConstellationSpec) -> Void

    public init(
        constellations: [ConstellationSpec],
        litCount: Int,
        selectedConstellation: ConstellationSpec?,
        isOperationRunning: Bool = false,
        reduceMotion: Bool,
        onSelect: @escaping (ConstellationSpec) -> Void
    ) {
        self.constellations = constellations
        self.litCount = litCount
        self.selectedConstellation = selectedConstellation
        self.isOperationRunning = isOperationRunning
        self.reduceMotion = reduceMotion
        self.onSelect = onSelect
    }

    public var body: some View {
        GeometryReader { geo in
            let isCompact = selectedConstellation != nil
            let cardWidth: CGFloat = min(210, max(155, geo.size.width * 0.19))
            let cardHeight: CGFloat = isCompact ? 104 : 168

            ZStack {
                ForEach(Array(constellations.enumerated()), id: \.element.id) { index, spec in
                    let isLit = index < litCount
                    let isSelected = selectedConstellation?.id == spec.id
                    let yFraction = isCompact ? (0.34 + (spec.anchorY - 0.30) * 0.55) : spec.anchorY

                    ConstellationNodeView(
                        spec: spec,
                        isLit: isLit,
                        isSelected: isSelected,
                        isPulseActive: isSelected && isOperationRunning,
                        reduceMotion: reduceMotion,
                        width: cardWidth,
                        height: cardHeight,
                        onTap: { onSelect(spec) }
                    )
                    .position(
                        x: geo.size.width * CGFloat(spec.anchorX),
                        y: geo.size.height * CGFloat(yFraction)
                    )
                }
            }
        }
    }
}

private struct ConstellationNodeView: View {
    let spec: ConstellationSpec
    let isLit: Bool
    let isSelected: Bool
    let isPulseActive: Bool
    let reduceMotion: Bool
    let width: CGFloat
    let height: CGFloat
    let onTap: () -> Void

    @State private var isHovered = false
    @State private var illuminatedEdgesCount = 0
    @State private var hoverSweepTask: Task<Void, Never>?
    @State private var pulsePhase = false

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 8) {
                ZStack {
                    if isSelected || isHovered {
                        RoundedRectangle(cornerRadius: 14)
                            .fill(
                                (spec.isPrimaryBright ? HorizonTheme.goldAccent : HorizonTheme.skyBlue)
                                    .opacity(isSelected ? 0.14 : 0.07)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 14)
                                    .stroke(
                                        (spec.isPrimaryBright ? HorizonTheme.goldAccent : HorizonTheme.skyBlue)
                                            .opacity(isSelected ? 0.65 : 0.32),
                                        lineWidth: 1
                                    )
                            )
                    }

                    constellationDiagram
                        .padding(12)
                }
                .frame(width: width, height: height)

                VStack(spacing: 3) {
                    Text(spec.constellationName)
                        .font(HorizonTheme.monoLabel(10, weight: .semibold))
                        .tracking(1.5)
                        .foregroundStyle(
                            spec.isPrimaryBright ? HorizonTheme.goldAccent : HorizonTheme.textSecondary
                        )

                    Text(spec.localizedOperationTitle)
                        .font(HorizonTheme.monoData(12, weight: .semibold))
                        .foregroundStyle(HorizonTheme.textPrimary)
                        .lineLimit(1)

                    Text(spec.cliHint)
                        .font(HorizonTheme.monoLabel(10))
                        .foregroundStyle(HorizonTheme.monoMuted)
                        .lineLimit(1)
                }
            }
        }
        .buttonStyle(.plain)
        .opacity(isLit ? 1.0 : 0.0)
        .scaleEffect(isLit ? (isHovered ? 1.04 : (isPulseActive && pulsePhase ? 1.03 : 1.0)) : 0.88)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.34), value: isLit)
        .animation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.78), value: isHovered)
        .animation(
            (isPulseActive && !reduceMotion) ? .easeInOut(duration: 0.65).repeatForever(autoreverses: true) : .default,
            value: pulsePhase
        )
        .onChange(of: isPulseActive) { _, active in
            pulsePhase = active
        }
        .onHover { hovering in
            isHovered = hovering
            updateHoverSweep(hovering: hovering)
        }
        .onDisappear {
            hoverSweepTask?.cancel()
            hoverSweepTask = nil
        }
    }

    private var constellationDiagram: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height

            ZStack {
                ForEach(Array(spec.edges.enumerated()), id: \.element.id) { edgeIndex, edge in
                    if spec.stars.indices.contains(edge.from), spec.stars.indices.contains(edge.to) {
                        let p1 = CGPoint(x: spec.stars[edge.from].x * w, y: spec.stars[edge.from].y * h)
                        let p2 = CGPoint(x: spec.stars[edge.to].x * w, y: spec.stars[edge.to].y * h)
                        let edgeBright = isSelected || (isHovered && edgeIndex < illuminatedEdgesCount)

                        Path { path in
                            path.move(to: p1)
                            path.addLine(to: p2)
                        }
                        .stroke(
                            edgeStrokeColor(bright: edgeBright),
                            style: StrokeStyle(lineWidth: edgeBright ? 2.0 : 1.1, lineCap: .square)
                        )
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.22), value: edgeBright)
                    }
                }

                ForEach(spec.stars) { star in
                    let point = CGPoint(x: star.x * w, y: star.y * h)
                    let baseSize: CGFloat = star.magnitude >= 1.25 ? 6 : (star.magnitude >= 1.05 ? 4.5 : 3.5)
                    let isBoosted = isHovered || isSelected || spec.isPrimaryBright
                    let starSize: CGFloat = isBoosted ? baseSize + 1 : baseSize

                    ZStack {
                        if spec.isPrimaryBright || isHovered || isSelected {
                            Circle()
                                .fill(starColor.opacity(0.28))
                                .frame(width: starSize + 10, height: starSize + 10)
                        }
                        Circle()
                            .fill(starColor)
                            .frame(width: starSize, height: starSize)
                    }
                    .position(point)
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: isHovered)
                }
            }
        }
    }

    private var starColor: Color {
        if spec.isPrimaryBright || isSelected {
            return HorizonTheme.goldAccent
        }
        return isHovered ? .white : HorizonTheme.sandHorizon.opacity(0.88)
    }

    private func edgeStrokeColor(bright: Bool) -> Color {
        if bright {
            return spec.isPrimaryBright ? HorizonTheme.goldAccent : HorizonTheme.skyBlue.opacity(0.95)
        }
        return spec.isPrimaryBright
            ? HorizonTheme.goldAccent.opacity(0.45)
            : Color.white.opacity(0.24)
    }

    private func updateHoverSweep(hovering: Bool) {
        hoverSweepTask?.cancel()
        hoverSweepTask = nil

        guard hovering else {
            illuminatedEdgesCount = 0
            return
        }

        if reduceMotion {
            illuminatedEdgesCount = spec.edges.count
            return
        }

        illuminatedEdgesCount = 0
        let total = spec.edges.count
        hoverSweepTask = Task {
            for idx in 1...max(1, total) {
                if Task.isCancelled { break }
                illuminatedEdgesCount = idx
                try? await Task.sleep(for: .milliseconds(65))
            }
        }
    }
}
