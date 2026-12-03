import CoreGraphics
import Foundation
import SpriteKit

/// Vertical SpriteKit world spanning Ground (sand horizon + 7 pixel gods) up to Starfield night sky.
@MainActor
public final class HorizonWorldScene: SKScene {
    private let cameraNode = SKCameraNode()
    private var backdropNode: SKSpriteNode?
    private var starLayer = SKNode()
    private var groundDetailLayer = SKNode()
    private var characterNodes: [MythGod: SKSpriteNode] = [:]
    private var haloNodes: [MythGod: SKShapeNode] = [:]
    private var effectNodes: [MythGod: SKNode] = [:]
    private var spriteTextures: [MythGod: [GodSpriteAnimationKind: [SKTexture]]] = [:]
    private var animatedBundledIdle: [MythGod: [SKTexture]] = [:]
    private var animatedBundledHover: [MythGod: [SKTexture]] = [:]
    private var baseBundledTextures: [MythGod: SKTexture] = [:]
    private var usesBundledSprite: [MythGod: Bool] = [:]

    private var viewportSize: CGSize = CGSize(width: 1120, height: 760)
    private var worldHeight: CGFloat = 2052
    private var currentProgress: Double = 0.0
    private var hoveredGod: MythGod?
    private var jumpingGod: MythGod?
    private var reduceMotionEnabled: Bool = false
    private var operationRunning: Bool = false

    private static let shootingStarActionKey = "horizon.shootingStars"
    private static let activeProgressActionKey = "horizon.activeProgressStars"

    /// Frame-timing recorder for 60 fps verification (`--fps-probe`); nil in normal use.
    public var frameProbe: FrameRateProbe?

    public override func update(_ currentTime: TimeInterval) {
        frameProbe?.recordFrame(at: currentTime)
    }

    public override func didMove(to view: SKView) {
        backgroundColor = NSColor(red: 0x0A / 255.0, green: 0x0D / 255.0, blue: 0x14 / 255.0, alpha: 1.0)
        scaleMode = .resizeFill

        if camera == nil {
            addChild(cameraNode)
            camera = cameraNode
        }

        if backdropNode == nil {
            buildWorld()
        }
        layoutWorld(for: size.width > 0 ? size : viewportSize)
    }

    /// With `.resizeFill`, SpriteKit resizes the scene whenever the SKView changes size
    /// (window resize, zoom, full screen). SwiftUI's `updateNSView` does not fire for a plain
    /// window resize, so relayout here or the backdrop stays at the old width.
    public override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        guard backdropNode != nil else { return } // world not built yet (init / before didMove)
        updateViewportSize(size)
    }

    /// Current laid-out viewport size (exposed for tests).
    var laidOutViewportSize: CGSize { viewportSize }

    public func updateViewportSize(_ newSize: CGSize) {
        guard newSize.width > 10, newSize.height > 10 else { return }
        if abs(newSize.width - viewportSize.width) < 0.5 && abs(newSize.height - viewportSize.height) < 0.5 {
            return
        }
        layoutWorld(for: newSize)
    }

    public func setReduceMotion(_ enabled: Bool) {
        let changed = (reduceMotionEnabled != enabled)
        reduceMotionEnabled = enabled
        if enabled {
            removeAction(forKey: Self.shootingStarActionKey)
            removeAction(forKey: Self.activeProgressActionKey)
            starLayer.children.forEach { $0.removeAllActions() }
            for god in MythGod.allCases {
                characterNodes[god]?.removeAction(forKey: "god.anim")
                if let base = baseBundledTextures[god] {
                    characterNodes[god]?.texture = base
                }
                effectNodes[god]?.removeAllActions()
                effectNodes[god]?.removeAllChildren()
            }
        } else {
            startAmbientSkyEffects()
            updateActiveProgressCadence()
            if changed {
                for god in MythGod.allCases where god != jumpingGod {
                    applyAnimation(hoveredGod == god ? .hover : .idle, to: god)
                }
            }
        }
    }

    public func setOperationRunning(_ running: Bool) {
        guard operationRunning != running else { return }
        operationRunning = running
        updateActiveProgressCadence()
    }

    private func updateActiveProgressCadence() {
        removeAction(forKey: Self.activeProgressActionKey)
        guard operationRunning, !reduceMotionEnabled else { return }
        let spawn = SKAction.run { [weak self] in
            self?.spawnShootingStar()
        }
        let wait = SKAction.wait(forDuration: 0.9, withRange: 0.5)
        run(SKAction.repeatForever(SKAction.sequence([spawn, wait])), withKey: Self.activeProgressActionKey)
    }

    public func setHoveredGod(_ god: MythGod?) {
        guard hoveredGod != god else { return }
        let previous = hoveredGod
        hoveredGod = god

        if let previous, previous != jumpingGod {
            applyAnimation(.idle, to: previous)
            haloNodes[previous]?.isHidden = true
        }
        if let god, god != jumpingGod {
            applyAnimation(.hover, to: god)
            haloNodes[god]?.isHidden = false
        }
    }

    public func snapCamera(progress: Double, activeGod: MythGod?) {
        cameraNode.removeAllActions()
        currentProgress = min(max(progress, 0.0), 1.0)
        updateCameraPosition()

        if let prev = jumpingGod {
            jumpingGod = nil
            resetGodPosition(prev)
            applyAnimation(.idle, to: prev)
        }
        if let activeGod, currentProgress > 0.25 {
            jumpingGod = activeGod
            if let node = characterNodes[activeGod] {
                node.position.y = groundCharacterBaseY + CGFloat(currentProgress * 240.0)
                applyAnimation(.jump, to: activeGod)
            }
        }
    }

    public func playAscendSequence(
        for god: MythGod,
        duration: TimeInterval,
        onProgress: @escaping @MainActor (Double) -> Void,
        completion: @escaping @MainActor () -> Void
    ) {
        cameraNode.removeAllActions()
        jumpingGod = god
        haloNodes[god]?.isHidden = true
        applyAnimation(.jump, to: god)

        if let sprite = characterNodes[god] {
            let startY = groundCharacterBaseY
            let squash = SKAction.group([
                SKAction.scaleX(to: 1.08, duration: 0.08),
                SKAction.scaleY(to: 0.88, duration: 0.08),
            ])
            let leap = SKAction.group([
                SKAction.moveTo(y: startY + 240, duration: min(0.55, duration * 0.45)),
                SKAction.scaleX(to: 0.95, duration: 0.14),
                SKAction.scaleY(to: 1.06, duration: 0.14),
            ])
            leap.timingMode = .easeOut
            sprite.run(SKAction.sequence([squash, leap]), withKey: "god.ascendLeap")
            spawnAscentSparkles(from: CGPoint(x: sprite.position.x, y: sprite.position.y + 72))
        }

        let startProgress = currentProgress
        let cameraAction = SKAction.customAction(withDuration: duration) { [weak self] _, elapsed in
            guard let self else { return }
            let rawT = min(max(Double(elapsed) / duration, 0.0), 1.0)
            let easedT = Self.cubicEaseInOut(rawT)
            let nextProgress = startProgress + (1.0 - startProgress) * easedT
            self.currentProgress = nextProgress
            self.updateCameraPosition()
            onProgress(nextProgress)
        }

        cameraNode.run(cameraAction) { [weak self] in
            self?.currentProgress = 1.0
            self?.updateCameraPosition()
            onProgress(1.0)
            completion()
        }
    }

    public func playDescendSequence(
        duration: TimeInterval,
        onProgress: @escaping @MainActor (Double) -> Void,
        completion: @escaping @MainActor () -> Void
    ) {
        cameraNode.removeAllActions()
        let startProgress = currentProgress

        let cameraAction = SKAction.customAction(withDuration: duration) { [weak self] _, elapsed in
            guard let self else { return }
            let rawT = min(max(Double(elapsed) / duration, 0.0), 1.0)
            let easedT = Self.cubicEaseInOut(rawT)
            let nextProgress = startProgress * (1.0 - easedT)
            self.currentProgress = nextProgress
            self.updateCameraPosition()
            onProgress(nextProgress)
        }

        if let active = jumpingGod, let sprite = characterNodes[active] {
            let landAction = SKAction.moveTo(y: groundCharacterBaseY, duration: duration * 0.72)
            landAction.timingMode = .easeInEaseOut
            sprite.run(landAction, withKey: "god.ascendLeap")
        }

        cameraNode.run(cameraAction) { [weak self] in
            guard let self else { return }
            self.currentProgress = 0.0
            self.updateCameraPosition()
            if let active = self.jumpingGod {
                self.jumpingGod = nil
                self.resetGodPosition(active)
                self.applyAnimation(.idle, to: active)
            }
            onProgress(0.0)
            completion()
        }
    }

    public func playCelebrate(for god: MythGod) {
        guard let sprite = characterNodes[god] else { return }
        applyAnimation(.celebrate, to: god)
        let hopUp = SKAction.moveBy(x: 0, y: 16, duration: 0.18)
        hopUp.timingMode = .easeOut
        let hopDown = SKAction.moveBy(x: 0, y: -16, duration: 0.18)
        hopDown.timingMode = .easeIn
        let sequence = SKAction.sequence([hopUp, hopDown, hopUp, hopDown])
        sprite.run(sequence) { [weak self] in
            self?.applyAnimation(.idle, to: god)
        }
    }

    #if DEBUG
    /// Captures the currently framed camera viewport cleanly from SpriteKit's GPU renderer.
    public func renderVisibleViewportCGImage(in skView: SKView) -> CGImage? {
        let halfH = viewportSize.height * 0.5
        let cropRect = CGRect(
            x: 0,
            y: cameraNode.position.y - halfH,
            width: viewportSize.width,
            height: viewportSize.height
        )
        return skView.texture(from: self, crop: cropRect)?.cgImage()
    }

    /// Triggers an immediate burst of each god's ambient effect so snapshot tests show active motion.
    public func triggerAmbientEffectsForSnapshot() {
        guard !reduceMotionEnabled else { return }
        for god in MythGod.allCases {
            spawnAmbientEffect(for: god)
        }
    }
    #endif

    // MARK: - World Construction & Layout

    private var groundCharacterBaseY: CGFloat {
        GodGroundLayout.pedestalOffsetFromBottom
    }

    private func buildWorld() {
        if let texture = HorizonDitherTextureFactory.makeSKTexture(pixelWidth: 1120, pixelHeight: 2000) {
            let bg = SKSpriteNode(texture: texture)
            bg.zPosition = 0
            addChild(bg)
            backdropNode = bg
        }

        starLayer.zPosition = 5
        addChild(starLayer)

        groundDetailLayer.zPosition = 10
        addChild(groundDetailLayer)

        for god in MythGod.allCases {
            let bundledTex = PlaceholderSpriteFactory.loadBundledSpriteTexture(for: god)
            let texSet = PlaceholderSpriteFactory.makeSKTextures(for: god)
            spriteTextures[god] = texSet
            usesBundledSprite[god] = (bundledTex != nil)

            var displayTexture = bundledTex ?? texSet[.idle]?.first
            if let bundledTex, let cg = bundledTex.cgImage() as CGImage? {
                baseBundledTextures[god] = bundledTex
                let animSet = GodSpriteAnimator.makeSKTextureSet(from: cg, for: god)
                animatedBundledIdle[god] = animSet.idle
                animatedBundledHover[god] = animSet.hover
                if let firstAnim = animSet.idle.first {
                    displayTexture = firstAnim
                }
            }

            let sprite = SKSpriteNode(texture: displayTexture)
            sprite.anchorPoint = CGPoint(x: 0.5, y: 0.0)
            if let displayTexture, bundledTex != nil {
                let rawSize = displayTexture.size()
                let scale = min(
                    GodGroundLayout.spriteMaxDisplayHeight / max(1, rawSize.height),
                    GodGroundLayout.spriteMaxDisplayWidth / max(1, rawSize.width)
                )
                sprite.size = CGSize(width: rawSize.width * scale, height: rawSize.height * scale)
            } else {
                sprite.size = CGSize(
                    width: GodGroundLayout.spriteDisplaySize,
                    height: GodGroundLayout.spriteDisplaySize
                )
            }
            sprite.zPosition = 20
            addChild(sprite)
            characterNodes[god] = sprite

            let effectContainer = SKNode()
            effectContainer.zPosition = 22
            addChild(effectContainer)
            effectNodes[god] = effectContainer

            let halo = SKShapeNode(ellipseOf: CGSize(width: 108, height: 22))
            halo.fillColor = NSColor(red: 0xF5 / 255.0, green: 0xC9 / 255.0, blue: 0x7B / 255.0, alpha: 0.28)
            halo.strokeColor = NSColor(red: 0xF5 / 255.0, green: 0xC9 / 255.0, blue: 0x7B / 255.0, alpha: 0.85)
            halo.lineWidth = 1.5
            halo.zPosition = 15
            halo.isHidden = true
            addChild(halo)
            haloNodes[god] = halo

            applyAnimation(.idle, to: god)
        }
    }

    private func layoutWorld(for size: CGSize) {
        viewportSize = size
        worldHeight = max(size.height * 2.7, 2000)

        if let bg = backdropNode {
            bg.size = CGSize(width: size.width, height: worldHeight)
            bg.position = CGPoint(x: size.width * 0.5, y: worldHeight * 0.5)
        }

        rebuildStars()
        rebuildGroundDetails()

        for god in MythGod.allCases {
            resetGodPosition(god)
        }

        updateCameraPosition()
        if !reduceMotionEnabled {
            startAmbientSkyEffects()
        }
    }

    private func resetGodPosition(_ god: MythGod) {
        let x = GodGroundLayout.centerX(for: god, inWidth: viewportSize.width)
        characterNodes[god]?.position = CGPoint(x: x, y: groundCharacterBaseY)
        effectNodes[god]?.position = CGPoint(x: x, y: groundCharacterBaseY)
        haloNodes[god]?.position = CGPoint(x: x, y: GodGroundLayout.pedestalOffsetFromBottom + 4)
    }

    private func updateCameraPosition() {
        let groundY = viewportSize.height * 0.5
        let skyY = max(groundY, worldHeight - viewportSize.height * 0.5)
        let currentY = groundY + (skyY - groundY) * CGFloat(currentProgress)
        cameraNode.position = CGPoint(x: viewportSize.width * 0.5, y: currentY)
    }

    private func rebuildStars() {
        starLayer.removeAllChildren()
        var seed: UInt64 = 0x5EED_4012_9A7B_1234
        func nextRandom() -> Double {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Double((seed >> 32) & 0xFFFF) / 65536.0
        }

        let starColors: [NSColor] = [
            NSColor.white,
            NSColor(red: 0xEF / 255.0, green: 0xC7 / 255.0, blue: 0x94 / 255.0, alpha: 1),
            NSColor(red: 0x8F / 255.0, green: 0xC8 / 255.0, blue: 0xF5 / 255.0, alpha: 1),
            NSColor(red: 0xF5 / 255.0, green: 0xC9 / 255.0, blue: 0x7B / 255.0, alpha: 1),
        ]

        // Soft atmospheric sky haze bands in the blue transition zone.
        for hazeIdx in 0..<3 {
            let band = SKShapeNode(
                ellipseOf: CGSize(
                    width: viewportSize.width * CGFloat(0.7 + Double(hazeIdx) * 0.2),
                    height: 90
                )
            )
            band.fillColor = NSColor(red: 0x2F / 255.0, green: 0x8F / 255.0, blue: 0xD8 / 255.0, alpha: 0.055)
            band.strokeColor = .clear
            band.position = CGPoint(
                x: viewportSize.width * CGFloat(0.25 + Double(hazeIdx) * 0.26),
                y: worldHeight * CGFloat(0.32 + Double(hazeIdx) * 0.11)
            )
            starLayer.addChild(band)
        }

        // Distribute crisp pinpoint stars; denser near the top deep-night sky.
        for index in 0..<190 {
            let x = CGFloat(nextRandom()) * viewportSize.width
            let verticalBias = pow(nextRandom(), 0.72)
            let minY = worldHeight * 0.34
            let y = minY + CGFloat(verticalBias) * (worldHeight - minY - 24)
            let radius: CGFloat = (index % 11 == 0) ? 1.8 : ((index % 4 == 0) ? 1.25 : 0.85)

            let star = SKShapeNode(circleOfRadius: radius)
            star.fillColor = starColors[index % starColors.count]
            star.strokeColor = .clear
            let altitudeFactor = Double((y - minY) / max(1, worldHeight - minY))
            star.alpha = CGFloat(0.22 + 0.70 * altitudeFactor)
            star.position = CGPoint(x: x, y: y)
            star.name = "star_\(index)"
            starLayer.addChild(star)
        }
    }

    private func rebuildGroundDetails() {
        groundDetailLayer.removeAllChildren()
        for god in MythGod.allCases {
            let x = GodGroundLayout.centerX(for: god, inWidth: viewportSize.width)
            let shadow = SKShapeNode(ellipseOf: CGSize(width: 78, height: 12))
            shadow.fillColor = NSColor(red: 0x0A / 255.0, green: 0x0D / 255.0, blue: 0x14 / 255.0, alpha: 0.22)
            shadow.strokeColor = .clear
            shadow.position = CGPoint(x: x, y: GodGroundLayout.pedestalOffsetFromBottom + 8)
            groundDetailLayer.addChild(shadow)
        }
    }

    private func startAmbientSkyEffects() {
        for (idx, child) in starLayer.children.enumerated() {
            guard child.action(forKey: "twinkle") == nil else { continue }
            let period = 1.4 + Double(idx % 9) * 0.28
            let lowAlpha = max(0.18, child.alpha * 0.35)
            let highAlpha = min(1.0, child.alpha * 1.15)
            let pulse = SKAction.sequence([
                SKAction.fadeAlpha(to: lowAlpha, duration: period),
                SKAction.fadeAlpha(to: highAlpha, duration: period),
            ])
            let delayed = SKAction.sequence([
                SKAction.wait(forDuration: Double(idx % 5) * 0.25),
                SKAction.repeatForever(pulse),
            ])
            child.run(delayed, withKey: "twinkle")
        }

        if action(forKey: Self.shootingStarActionKey) == nil {
            let spawn = SKAction.run { [weak self] in
                self?.spawnShootingStar()
            }
            let wait = SKAction.wait(forDuration: 4.5, withRange: 2.5)
            run(SKAction.repeatForever(SKAction.sequence([wait, spawn])), withKey: Self.shootingStarActionKey)
        }
    }

    private func spawnShootingStar() {
        guard !reduceMotionEnabled else { return }
        let startX = CGFloat.random(in: viewportSize.width * 0.15...viewportSize.width * 0.85)
        let startY = CGFloat.random(in: worldHeight * 0.68...worldHeight * 0.94)

        let meteor = SKNode()
        meteor.zRotation = -.pi / 6
        meteor.position = CGPoint(x: startX, y: startY)
        meteor.zPosition = 8

        let tail = SKShapeNode(rectOf: CGSize(width: 28, height: 2), cornerRadius: 1)
        tail.fillColor = NSColor(red: 0xF5 / 255.0, green: 0xC9 / 255.0, blue: 0x7B / 255.0, alpha: 0.45)
        tail.strokeColor = .clear
        tail.position = CGPoint(x: -14, y: 0)
        meteor.addChild(tail)

        let head = SKShapeNode(circleOfRadius: 2.2)
        head.fillColor = NSColor(red: 0xFF / 255.0, green: 0xF6 / 255.0, blue: 0xE5 / 255.0, alpha: 1)
        head.strokeColor = .clear
        meteor.addChild(head)

        addChild(meteor)

        let move = SKAction.moveBy(x: 180, y: -104, duration: 0.55)
        let fade = SKAction.fadeOut(withDuration: 0.55)
        meteor.run(SKAction.sequence([SKAction.group([move, fade]), SKAction.removeFromParent()]))
    }

    private func spawnAscentSparkles(from origin: CGPoint) {
        for index in 0..<8 {
            let delay = Double(index) * 0.055
            let sparkle = SKSpriteNode(
                color: NSColor(red: 0xF5 / 255.0, green: 0xC9 / 255.0, blue: 0x7B / 255.0, alpha: 1),
                size: CGSize(width: 4, height: 4)
            )
            sparkle.position = CGPoint(
                x: origin.x + CGFloat((index % 2 == 0 ? -1 : 1) * (6 + index * 2)),
                y: origin.y + CGFloat(index * 16)
            )
            sparkle.zPosition = 18
            sparkle.alpha = 0
            addChild(sparkle)

            let act = SKAction.sequence([
                SKAction.wait(forDuration: delay),
                SKAction.fadeAlpha(to: 0.95, duration: 0.08),
                SKAction.group([
                    SKAction.moveBy(x: 0, y: -24, duration: 0.35),
                    SKAction.fadeOut(withDuration: 0.35),
                ]),
                SKAction.removeFromParent(),
            ])
            sparkle.run(act)
        }
    }

    private func applyAnimation(_ kind: GodSpriteAnimationKind, to god: MythGod) {
        guard let sprite = characterNodes[god] else { return }
        sprite.removeAction(forKey: "god.anim")
        sprite.removeAction(forKey: "god.hoverLift")

        if usesBundledSprite[god] == true {
            sprite.setScale(1.0)
            if reduceMotionEnabled {
                sprite.position.y = groundCharacterBaseY
                sprite.texture = baseBundledTextures[god] ?? animatedBundledIdle[god]?.first
                effectNodes[god]?.removeAllActions()
                effectNodes[god]?.removeAllChildren()
                return
            }

            switch kind {
            case .idle:
                sprite.position.y = groundCharacterBaseY
                if let frames = animatedBundledIdle[god], !frames.isEmpty {
                    let frameDuration: TimeInterval
                    switch god {
                    case .hermes: frameDuration = 0.11
                    case .hephaestus: frameDuration = 0.15
                    case .kronos: frameDuration = 0.21
                    default: frameDuration = 0.16
                    }
                    let offset = Double(god.slotNumber - 1) * 0.14
                    let anim = SKAction.repeatForever(
                        SKAction.animate(with: frames, timePerFrame: frameDuration, resize: false, restore: false)
                    )
                    sprite.run(SKAction.sequence([SKAction.wait(forDuration: offset), anim]), withKey: "god.anim")
                }
                startAmbientEffectLoop(for: god, boosted: false)

            case .hover:
                let lift = SKAction.group([
                    SKAction.moveTo(y: groundCharacterBaseY + 6, duration: 0.14),
                    SKAction.scaleX(to: 1.06, duration: 0.14),
                    SKAction.scaleY(to: 1.06, duration: 0.14),
                ])
                lift.timingMode = .easeOut
                sprite.run(lift, withKey: "god.hoverLift")

                if let frames = animatedBundledHover[god], !frames.isEmpty {
                    let anim = SKAction.repeatForever(
                        SKAction.animate(with: frames, timePerFrame: 0.11, resize: false, restore: false)
                    )
                    sprite.run(anim, withKey: "god.anim")
                }
                startAmbientEffectLoop(for: god, boosted: true)

            case .jump:
                effectNodes[god]?.removeAllActions()
                if let frame = animatedBundledHover[god]?.first {
                    sprite.texture = frame
                }

            case .celebrate:
                let stretchUp = SKAction.scaleY(to: 1.08, duration: 0.16)
                let settle = SKAction.scaleY(to: 1.0, duration: 0.16)
                sprite.run(SKAction.repeatForever(SKAction.sequence([stretchUp, settle])), withKey: "god.anim")
                startAmbientEffectLoop(for: god, boosted: true)
            }
            return
        }

        guard let frames = spriteTextures[god]?[kind], !frames.isEmpty else {
            return
        }
        let timePerFrame: TimeInterval
        switch kind {
        case .idle: timePerFrame = 0.28
        case .hover: timePerFrame = 0.16
        case .jump: timePerFrame = 0.14
        case .celebrate: timePerFrame = 0.14
        }

        if frames.count == 1 || kind == .jump {
            let animate = SKAction.animate(with: frames, timePerFrame: timePerFrame, resize: false, restore: false)
            sprite.run(animate, withKey: "god.anim")
        } else {
            let animate = SKAction.animate(with: frames, timePerFrame: timePerFrame, resize: false, restore: false)
            sprite.run(SKAction.repeatForever(animate), withKey: "god.anim")
        }
    }

    private func startAmbientEffectLoop(for god: MythGod, boosted: Bool) {
        guard let container = effectNodes[god] else { return }
        container.removeAllActions()
        guard !reduceMotionEnabled else { return }

        let baseInterval: TimeInterval
        switch god {
        case .hephaestus: baseInterval = 0.85
        case .hades: baseInterval = 0.45
        case .hermes: baseInterval = 0.38
        case .asclepius: baseInterval = 0.65
        case .athena: baseInterval = 1.05
        case .hercules: baseInterval = 1.15
        case .kronos: baseInterval = 0.95
        }

        let interval = boosted ? (baseInterval * 0.52) : baseInterval
        let spawn = SKAction.run { [weak self] in
            self?.spawnAmbientEffect(for: god)
        }
        let wait = SKAction.wait(forDuration: interval, withRange: interval * 0.35)
        let loop = SKAction.repeatForever(SKAction.sequence([spawn, wait]))
        container.run(loop, withKey: "god.ambient")
    }

    private func spawnAmbientEffect(for god: MythGod) {
        guard let container = effectNodes[god] else { return }

        switch god {
        case .hercules:
            // Golden power spark drifting up near raised club.
            let spark = SKSpriteNode(
                color: NSColor(red: 0xF5 / 255.0, green: 0xC9 / 255.0, blue: 0x7B / 255.0, alpha: 0.95),
                size: CGSize(width: 3, height: 3)
            )
            spark.position = CGPoint(x: CGFloat.random(in: 14...36), y: CGFloat.random(in: 95...128))
            container.addChild(spark)
            spark.run(SKAction.sequence([
                SKAction.group([
                    SKAction.moveBy(x: CGFloat.random(in: -6...8), y: 24, duration: 0.55),
                    SKAction.fadeOut(withDuration: 0.55),
                ]),
                SKAction.removeFromParent(),
            ]))

        case .hades:
            // Rising spectral blue/smoke wisp around cloak & bident.
            let isIce = Bool.random()
            let wisp = SKSpriteNode(
                color: isIce
                    ? NSColor(red: 0x62 / 255.0, green: 0xC4 / 255.0, blue: 0xFF / 255.0, alpha: 0.85)
                    : NSColor(red: 0x1A / 255.0, green: 0x24 / 255.0, blue: 0x36 / 255.0, alpha: 0.65),
                size: CGSize(width: isIce ? 3 : 4, height: isIce ? 3 : 4)
            )
            wisp.position = CGPoint(
                x: isIce ? CGFloat.random(in: -52...(-32)) : CGFloat.random(in: -26...18),
                y: isIce ? CGFloat.random(in: 105...135) : CGFloat.random(in: 18...85)
            )
            container.addChild(wisp)
            wisp.run(SKAction.sequence([
                SKAction.group([
                    SKAction.moveBy(x: CGFloat.random(in: -6...6), y: 28, duration: 0.72),
                    SKAction.fadeOut(withDuration: 0.72),
                ]),
                SKAction.removeFromParent(),
            ]))

        case .hephaestus:
            // Anvil forge spark burst arcing outward and downward.
            let count = Int.random(in: 3...5)
            for _ in 0..<count {
                let ember = SKSpriteNode(
                    color: Bool.random()
                        ? NSColor(red: 1.0, green: 0.85, blue: 0.35, alpha: 1)
                        : NSColor(red: 1.0, green: 0.52, blue: 0.16, alpha: 1),
                    size: CGSize(width: 2.5, height: 2.5)
                )
                ember.position = CGPoint(x: CGFloat.random(in: 18...34), y: 58)
                container.addChild(ember)
                let vx = CGFloat.random(in: -18...26)
                let peakY = CGFloat.random(in: 14...28)
                let rise = SKAction.moveBy(x: vx * 0.45, y: peakY, duration: 0.22)
                rise.timingMode = .easeOut
                let fall = SKAction.moveBy(x: vx * 0.55, y: -peakY - 12, duration: 0.34)
                fall.timingMode = .easeIn
                ember.run(SKAction.sequence([
                    SKAction.group([SKAction.sequence([rise, fall]), SKAction.fadeOut(withDuration: 0.56)]),
                    SKAction.removeFromParent(),
                ]))
            }

        case .athena:
            // Crisp 4-point pixel star flash on spear tip or shield rim.
            let glint = SKNode()
            glint.position = Bool.random()
                ? CGPoint(x: -36, y: 122)
                : CGPoint(x: CGFloat.random(in: 20...34), y: CGFloat.random(in: 62...92))
            let hBar = SKSpriteNode(color: .white, size: CGSize(width: 8, height: 2))
            let vBar = SKSpriteNode(color: .white, size: CGSize(width: 2, height: 8))
            glint.addChild(hBar)
            glint.addChild(vBar)
            glint.setScale(0.3)
            container.addChild(glint)
            glint.run(SKAction.sequence([
                SKAction.scale(to: 1.15, duration: 0.16),
                SKAction.group([SKAction.scale(to: 0.2, duration: 0.28), SKAction.fadeOut(withDuration: 0.28)]),
                SKAction.removeFromParent(),
            ]))

        case .asclepius:
            // Rising glowing elixir bubbles above his potion flask.
            let bubble = SKSpriteNode(
                color: Bool.random()
                    ? NSColor(red: 0.92, green: 0.45, blue: 1.0, alpha: 0.95)
                    : NSColor(red: 0.40, green: 0.96, blue: 0.92, alpha: 0.95),
                size: CGSize(width: 3, height: 3)
            )
            bubble.position = CGPoint(x: CGFloat.random(in: 30...44), y: 84)
            container.addChild(bubble)
            bubble.run(SKAction.sequence([
                SKAction.group([
                    SKAction.moveBy(x: CGFloat.random(in: -5...5), y: 26, duration: 0.65),
                    SKAction.fadeOut(withDuration: 0.65),
                ]),
                SKAction.removeFromParent(),
            ]))

        case .kronos:
            // Slow floating golden sand/time motes around scythe & cloak.
            let mote = SKSpriteNode(
                color: NSColor(red: 0xF5 / 255.0, green: 0xC9 / 255.0, blue: 0x7B / 255.0, alpha: 0.82),
                size: CGSize(width: 2.5, height: 2.5)
            )
            mote.position = CGPoint(x: CGFloat.random(in: -28...38), y: CGFloat.random(in: 24...115))
            container.addChild(mote)
            mote.run(SKAction.sequence([
                SKAction.group([
                    SKAction.moveBy(x: CGFloat.random(in: -4...4), y: 18, duration: 0.85),
                    SKAction.fadeOut(withDuration: 0.85),
                ]),
                SKAction.removeFromParent(),
            ]))

        case .hermes:
            // Crisp horizontal wind speed streaks trailing backward behind wings/sandals.
            let streak = SKSpriteNode(
                color: NSColor(red: 0.92, green: 0.97, blue: 1.0, alpha: 0.85),
                size: CGSize(width: CGFloat.random(in: 12...20), height: 2)
            )
            streak.position = CGPoint(
                x: CGFloat.random(in: -48...(-26)),
                y: CGFloat.random(in: 18...112)
            )
            container.addChild(streak)
            streak.run(SKAction.sequence([
                SKAction.group([
                    SKAction.moveBy(x: -26, y: -2, duration: 0.34),
                    SKAction.fadeOut(withDuration: 0.34),
                ]),
                SKAction.removeFromParent(),
            ]))
        }
    }

    private static func cubicEaseInOut(_ t: Double) -> Double {
        if t < 0.5 {
            return 4.0 * t * t * t
        }
        let f = (2.0 * t) - 2.0
        return 0.5 * f * f * f + 1.0
    }
}
