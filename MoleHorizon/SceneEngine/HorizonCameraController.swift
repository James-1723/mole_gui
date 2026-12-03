import Foundation
import Observation
import SpriteKit
import SwiftUI

/// Coordinates vertical Ground <-> Starfield transitions, constellation reveal, and Reduce Motion fallback.
@MainActor
@Observable
public final class HorizonCameraController {
    public enum Stage: Equatable, Sendable {
        case ground
        case ascending
        case starfield
        case descending
    }

    public private(set) var stage: Stage = .ground
    public private(set) var activeGod: MythGod?
    public var hoveredGod: MythGod? {
        didSet {
            if hoveredGod != oldValue {
                scene?.setHoveredGod(hoveredGod)
            }
        }
    }
    public var selectedConstellation: ConstellationSpec?
    public private(set) var constellationsLitCount: Int = 0
    public private(set) var cameraProgress: Double = 0.0
    public var reduceMotionFadeOpacity: Double = 1.0

    @ObservationIgnored public weak var scene: HorizonWorldScene?
    #if DEBUG
    @ObservationIgnored public weak var debugSKView: SKView?
    #endif

    private var transitionTask: Task<Void, Never>?

    public init() {}

    public var isTransitioning: Bool {
        stage == .ascending || stage == .descending
    }

    public var hudPageIndicator: String {
        if let activeGod {
            return activeGod.pageIndicator
        }
        if let hoveredGod {
            return hoveredGod.pageIndicator
        }
        return "GROUND"
    }

    /// Transitions upward from the Ground horizon into the Starfield constellations for `god`.
    public func ascend(to god: MythGod, reduceMotion: Bool) {
        guard stage == .ground else { return }
        transitionTask?.cancel()

        activeGod = god
        hoveredGod = nil
        selectedConstellation = nil
        constellationsLitCount = 0

        if reduceMotion {
            stage = .ascending
            transitionTask = Task { [weak self] in
                guard let self else { return }
                withAnimation(.easeInOut(duration: 0.22)) {
                    self.reduceMotionFadeOpacity = 0.0
                }
                try? await Task.sleep(for: .milliseconds(220))
                guard !Task.isCancelled else { return }

                self.cameraProgress = 1.0
                self.scene?.snapCamera(progress: 1.0, activeGod: god)
                self.stage = .starfield
                let total = ConstellationCatalog.constellations(for: god).count
                self.constellationsLitCount = total

                withAnimation(.easeInOut(duration: 0.24)) {
                    self.reduceMotionFadeOpacity = 1.0
                }
            }
            return
        }

        stage = .ascending
        let duration: TimeInterval = 1.25
        transitionTask = Task { [weak self] in
            guard let self else { return }
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                if let scene = self.scene {
                    scene.playAscendSequence(for: god, duration: duration) { [weak self] progress in
                        self?.cameraProgress = progress
                    } completion: {
                        continuation.resume()
                    }
                } else {
                    self.cameraProgress = 1.0
                    continuation.resume()
                }
            }

            guard !Task.isCancelled else { return }
            self.cameraProgress = 1.0
            self.stage = .starfield

            // Sequentially illuminate constellations 1 -> N after arriving in the night sky.
            let total = ConstellationCatalog.constellations(for: god).count
            for step in 1...total {
                if Task.isCancelled { break }
                self.constellationsLitCount = step
                try? await Task.sleep(for: .milliseconds(160))
            }
        }
    }

    /// Reverses back down from the Starfield to the Ground horizon.
    public func descendToGround(reduceMotion: Bool) {
        guard stage == .starfield else { return }
        transitionTask?.cancel()

        selectedConstellation = nil
        constellationsLitCount = 0

        if reduceMotion {
            stage = .descending
            transitionTask = Task { [weak self] in
                guard let self else { return }
                withAnimation(.easeInOut(duration: 0.22)) {
                    self.reduceMotionFadeOpacity = 0.0
                }
                try? await Task.sleep(for: .milliseconds(220))
                guard !Task.isCancelled else { return }

                self.cameraProgress = 0.0
                self.scene?.snapCamera(progress: 0.0, activeGod: nil)
                self.stage = .ground
                self.activeGod = nil

                withAnimation(.easeInOut(duration: 0.24)) {
                    self.reduceMotionFadeOpacity = 1.0
                }
            }
            return
        }

        stage = .descending
        let duration: TimeInterval = 1.15
        transitionTask = Task { [weak self] in
            guard let self else { return }
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                if let scene = self.scene {
                    scene.playDescendSequence(duration: duration) { [weak self] progress in
                        self?.cameraProgress = progress
                    } completion: {
                        continuation.resume()
                    }
                } else {
                    self.cameraProgress = 0.0
                    continuation.resume()
                }
            }
            guard !Task.isCancelled else { return }
            self.cameraProgress = 0.0
            self.stage = .ground
            self.activeGod = nil
        }
    }

    public func triggerCelebrate(for god: MythGod) {
        scene?.playCelebrate(for: god)
    }

    #if DEBUG
    /// Deterministic state jump used for Phase 2 debug screenshot verification.
    public func jumpToDebugState(
        stage: Stage,
        god: MythGod?,
        hovered: MythGod? = nil,
        cameraProgress: Double,
        litCount: Int,
        selectedConstellation: ConstellationSpec? = nil
    ) {
        transitionTask?.cancel()
        self.stage = stage
        self.activeGod = god
        self.hoveredGod = hovered
        self.cameraProgress = cameraProgress
        self.constellationsLitCount = litCount
        self.selectedConstellation = selectedConstellation
        self.reduceMotionFadeOpacity = 1.0
        self.scene?.snapCamera(progress: cameraProgress, activeGod: god)
        self.scene?.setHoveredGod(hovered)
    }
    #endif
}
