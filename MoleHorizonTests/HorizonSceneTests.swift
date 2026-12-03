import SpriteKit
import XCTest
@testable import MoleHorizon

@MainActor
final class HorizonSceneTests: XCTestCase {
    func testSmoothHorizonBackdropUsesNightSkyAndWarmSand() throws {
        let image = try XCTUnwrap(
            HorizonDitherTextureFactory.makeCGImage(pixelWidth: 64, pixelHeight: 160)
        )
        XCTAssertEqual(image.width, 64)
        XCTAssertEqual(image.height, 160)

        let data = try XCTUnwrap(image.dataProvider?.data as Data?)
        XCTAssertEqual(data.count, 64 * 160 * 4)

        // Top row should be deep night (#0A0D14, allowing 1px gradient sampling tolerance).
        XCTAssertLessThanOrEqual(data[0], 0x10)
        XCTAssertLessThanOrEqual(data[1], 0x14)
        XCTAssertLessThanOrEqual(data[2], 0x1E)

        // Bottom row should be warm sand tone.
        let lastRowOffset = (159 * 64) * 4
        let bottomR = data[lastRowOffset]
        XCTAssertGreaterThan(bottomR, 0xC8)
    }

    func testRefinedSpritesGeneratedAt48x48ForAllSevenGods() {
        XCTAssertEqual(MythGod.allCases.count, 7)
        for god in MythGod.allCases {
            let frames = PlaceholderSpriteFactory.makeAnimationFrames(for: god)
            XCTAssertEqual(frames.idle.count, 6)
            XCTAssertEqual(frames.hover.count, 4)
            XCTAssertEqual(frames.jump.count, 4)
            XCTAssertEqual(frames.celebrate.count, 6)
            for frame in frames.idle {
                XCTAssertEqual(frame.width, 48)
                XCTAssertEqual(frame.height, 48)
            }
        }
    }

    func testBundledGodSpritesExistWithAlpha() throws {
        for god in MythGod.allCases {
            let texture = PlaceholderSpriteFactory.loadBundledSpriteTexture(for: god)
            XCTAssertNotNil(texture, "Missing bundled sprite for \(god.rawValue)")
            let cgImage = texture?.cgImage()
            XCTAssertNotNil(cgImage)
            XCTAssertGreaterThan(cgImage?.width ?? 0, 100)
            XCTAssertGreaterThan(cgImage?.height ?? 0, 100)
        }
    }

    func testGodSpriteAnimatorProducesDistinctMultiFrameAnimationsForAllSevenGods() throws {
        for god in MythGod.allCases {
            let baseTex = try XCTUnwrap(PlaceholderSpriteFactory.loadBundledSpriteTexture(for: god))
            let cg = baseTex.cgImage()
            let animSet = GodSpriteAnimator.buildFrames(from: cg, for: god)
            XCTAssertEqual(animSet.idleFrames.count, 6)
            XCTAssertEqual(animSet.hoverFrames.count, 4)

            let f0Data = try XCTUnwrap(animSet.idleFrames[0].dataProvider?.data as Data?)
            let f3Data = try XCTUnwrap(animSet.idleFrames[3].dataProvider?.data as Data?)
            XCTAssertNotEqual(f0Data, f3Data, "Idle frames should visibly animate for \(god.rawValue)")
        }
    }

    func testConstellationCatalogHasValidBrightPrimaryConstellationPerGod() {
        for god in MythGod.allCases {
            let list = ConstellationCatalog.constellations(for: god)
            XCTAssertGreaterThanOrEqual(list.count, 3)
            XCTAssertEqual(list.first?.isPrimaryBright, true)

            for spec in list {
                XCTAssertFalse(spec.stars.isEmpty)
                for edge in spec.edges {
                    XCTAssertTrue(spec.stars.indices.contains(edge.from))
                    XCTAssertTrue(spec.stars.indices.contains(edge.to))
                }
            }
        }
    }

    func testCameraControllerReduceMotionAscendAndDescend() async throws {
        let controller = HorizonCameraController()
        XCTAssertEqual(controller.stage, .ground)
        XCTAssertEqual(controller.cameraProgress, 0.0)

        controller.ascend(to: .hercules, reduceMotion: true)
        try await waitUntil { controller.stage == .starfield }

        XCTAssertEqual(controller.stage, .starfield)
        XCTAssertEqual(controller.activeGod, .hercules)
        XCTAssertEqual(controller.cameraProgress, 1.0)
        XCTAssertEqual(controller.constellationsLitCount, 4)

        controller.descendToGround(reduceMotion: true)
        try await waitUntil { controller.stage == .ground }

        XCTAssertEqual(controller.stage, .ground)
        XCTAssertNil(controller.activeGod)
        XCTAssertEqual(controller.cameraProgress, 0.0)
        XCTAssertEqual(controller.constellationsLitCount, 0)
    }

    /// Regression: zooming the window to full screen width left the backdrop at the old width,
    /// because only SwiftUI's `updateNSView` relaid the world out.
    func testSceneRelayoutsWhenViewResizesWithoutSwiftUIUpdate() {
        let skView = SKView(frame: CGRect(x: 0, y: 0, width: 1120, height: 760))
        let scene = HorizonWorldScene(size: CGSize(width: 1120, height: 760))
        scene.scaleMode = .resizeFill
        skView.presentScene(scene)
        XCTAssertEqual(scene.laidOutViewportSize, CGSize(width: 1120, height: 760))

        // Equivalent of a window zoom: the SKView grows, nothing calls updateViewportSize.
        skView.setFrameSize(CGSize(width: 1512, height: 889))
        XCTAssertEqual(scene.size, CGSize(width: 1512, height: 889))
        XCTAssertEqual(scene.laidOutViewportSize, CGSize(width: 1512, height: 889))
    }

    /// Polls `condition` on the main actor until it holds or `timeout` elapses.
    /// The hosted app shares the main actor, so fixed sleeps are flaky under load.
    private func waitUntil(
        timeout: Duration = .seconds(5),
        _ condition: () -> Bool
    ) async throws {
        let deadline = ContinuousClock.now + timeout
        while !condition() {
            if ContinuousClock.now >= deadline {
                XCTFail("Timed out after \(timeout) waiting for condition")
                return
            }
            try await Task.sleep(for: .milliseconds(20))
        }
    }
}
