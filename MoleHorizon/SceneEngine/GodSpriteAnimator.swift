import CoreGraphics
import Foundation
import SpriteKit

/// Synthesizes crisp, pixel-snapped multi-frame idle and hover animations from each god's sprite.
public enum GodSpriteAnimator {
    public struct AnimatedGodSpriteSet: Sendable {
        public let idleFrames: [CGImage]
        public let hoverFrames: [CGImage]
    }

    private struct RGBAPixel {
        var r: UInt8
        var g: UInt8
        var b: UInt8
        var a: UInt8

        static let clear = RGBAPixel(r: 0, g: 0, b: 0, a: 0)
    }

    /// Generates 6 idle frames and 4 hover frames with integer-pixel displacements and prop highlights.
    public static func buildFrames(from baseImage: CGImage, for god: MythGod) -> AnimatedGodSpriteSet {
        let srcW = baseImage.width
        let srcH = baseImage.height
        let padX = 4
        let padTop = 6
        let outW = srcW + padX * 2
        let outH = srcH + padTop

        var srcPixels = [UInt8](repeating: 0, count: srcW * srcH * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        if let ctx = CGContext(
            data: &srcPixels,
            width: srcW,
            height: srcH,
            bitsPerComponent: 8,
            bytesPerRow: srcW * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) {
            ctx.draw(baseImage, in: CGRect(x: 0, y: 0, width: srcW, height: srcH))
        }

        let idleFrames = (0..<6).compactMap { frame in
            renderFrame(
                srcPixels: srcPixels,
                srcW: srcW,
                srcH: srcH,
                outW: outW,
                outH: outH,
                padX: padX,
                padTop: padTop,
                god: god,
                frameIndex: frame,
                totalFrames: 6,
                isHover: false
            )
        }

        let hoverFrames = (0..<4).compactMap { frame in
            renderFrame(
                srcPixels: srcPixels,
                srcW: srcW,
                srcH: srcH,
                outW: outW,
                outH: outH,
                padX: padX,
                padTop: padTop,
                god: god,
                frameIndex: frame,
                totalFrames: 4,
                isHover: true
            )
        }

        return AnimatedGodSpriteSet(idleFrames: idleFrames, hoverFrames: hoverFrames)
    }

    @MainActor
    public static func makeSKTextureSet(
        from baseImage: CGImage,
        for god: MythGod
    ) -> (idle: [SKTexture], hover: [SKTexture]) {
        let set = buildFrames(from: baseImage, for: god)
        let idle = set.idleFrames.map { cg -> SKTexture in
            let t = SKTexture(cgImage: cg)
            t.filteringMode = .nearest
            return t
        }
        let hover = set.hoverFrames.map { cg -> SKTexture in
            let t = SKTexture(cgImage: cg)
            t.filteringMode = .nearest
            return t
        }
        return (idle, hover)
    }

    private static func renderFrame(
        srcPixels: [UInt8],
        srcW: Int,
        srcH: Int,
        outW: Int,
        outH: Int,
        padX: Int,
        padTop: Int,
        god: MythGod,
        frameIndex: Int,
        totalFrames: Int,
        isHover: Bool
    ) -> CGImage? {
        var outBytes = [UInt8](repeating: 0, count: outW * outH * 4)
        let phase = Double(frameIndex) / Double(max(1, totalFrames))
        let wave = sin(phase * .pi * 2.0)
        let amp: Double = isHover ? 1.5 : 1.0

        func sampleSource(sx: Int, sy: Int) -> RGBAPixel {
            guard sx >= 0, sx < srcW, sy >= 0, sy < srcH else { return .clear }
            let o = (sy * srcW + sx) * 4
            return RGBAPixel(r: srcPixels[o], g: srcPixels[o + 1], b: srcPixels[o + 2], a: srcPixels[o + 3])
        }

        for oy in 0..<outH {
            let baseY = oy - padTop
            let yNorm = Double(baseY) / Double(max(1, srcH - 1))

            for ox in 0..<outW {
                let baseX = ox - padX
                let xNorm = Double(baseX) / Double(max(1, srcW - 1))

                let (dx, dy) = displacement(
                    god: god,
                    xNorm: xNorm,
                    yNorm: yNorm,
                    frameIndex: frameIndex,
                    wave: wave,
                    amp: amp,
                    isHover: isHover
                )

                var pixel = sampleSource(sx: baseX - dx, sy: baseY - dy)
                if pixel.a > 24 {
                    pixel = applyHighlight(
                        pixel: pixel,
                        god: god,
                        xNorm: xNorm,
                        yNorm: yNorm,
                        phase: phase,
                        frameIndex: frameIndex,
                        isHover: isHover
                    )
                }

                let dstOffset = (oy * outW + ox) * 4
                outBytes[dstOffset] = pixel.r
                outBytes[dstOffset + 1] = pixel.g
                outBytes[dstOffset + 2] = pixel.b
                outBytes[dstOffset + 3] = pixel.a
            }
        }

        let data = Data(outBytes)
        guard let provider = CGDataProvider(data: data as CFData) else { return nil }
        return CGImage(
            width: outW,
            height: outH,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: outW * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )
    }

    private static func displacement(
        god: MythGod,
        xNorm: Double,
        yNorm: Double,
        frameIndex: Int,
        wave: Double,
        amp: Double,
        isHover: Bool
    ) -> (Int, Int) {
        // Keep sandals/boots anchored near the bottom (yNorm > 0.85) unless the god leaps/levitates.
        let torsoWeight = max(0.0, min(1.0, (0.86 - yNorm) / 0.42))

        switch god {
        case .hercules:
            // Chest & raised club arm pump up rhythmically; feet remain planted.
            let lift = Int(((-1.5 + wave * 1.5) * amp * torsoWeight).rounded())
            let clubBoost = (xNorm > 0.56 && yNorm < 0.45) ? Int((wave * 1.6 * amp).rounded()) : 0
            return (0, lift + clubBoost)

        case .hades:
            // Hades levitates softly while Cerberus (bottom-right) stays grounded on the sand.
            if xNorm > 0.56 && yNorm > 0.60 {
                // Cerberus subtle breathing growl
                let cerbBreath = (yNorm < 0.86) ? Int((wave * 0.9 * amp).rounded()) : 0
                return (0, cerbBreath)
            }
            let hoverY = Int(((-1.5 + wave * 1.5) * amp).rounded())
            let cloakSway = (yNorm > 0.45 && xNorm < 0.62)
                ? Int((sin(Double(frameIndex) * 1.1 + yNorm * 4.5) * 1.3 * amp).rounded())
                : 0
            return (cloakSway, hoverY)

        case .hephaestus:
            // Hammer strike cycle: windup (-3px) then sharp strike (+1px) onto steady anvil.
            if xNorm > 0.54 && yNorm > 0.48 {
                // Keep heavy anvil firmly rooted on the ground.
                return (0, 0)
            }
            let strikeCycle: [Int] = isHover ? [0, -3, -4, 1] : [0, -2, -3, -3, 1, 0]
            let rawStep = strikeCycle[frameIndex % strikeCycle.count]
            let hammerSideBoost = (xNorm < 0.58 && yNorm < 0.56) ? rawStep : Int((Double(rawStep) * 0.55).rounded())
            let dy = Int((Double(hammerSideBoost) * torsoWeight).rounded())
            return (0, dy)

        case .athena:
            // Poised breathing + subtle helmet plume sway.
            let breathY = Int(((-1.0 + wave * 1.0) * amp * torsoWeight).rounded())
            let plumeX = (yNorm < 0.24 && xNorm > 0.35 && xNorm < 0.65)
                ? Int((wave * 1.2 * amp).rounded())
                : 0
            return (plumeX, breathY)

        case .asclepius:
            // Gentle breathing + slight lift of the glowing elixir hand.
            let breathY = Int(((-1.0 + wave * 1.0) * amp * torsoWeight).rounded())
            let potionHandY = (xNorm > 0.68 && yNorm < 0.55) ? Int((wave * 1.4 * amp).rounded()) : 0
            return (0, breathY + potionHandY)

        case .kronos:
            // Solemn breathing + gentle tattered cloak hem sway.
            let breathY = Int(((-1.0 + wave * 1.0) * amp * torsoWeight).rounded())
            let hemWave = (yNorm > 0.55 && xNorm < 0.55)
                ? Int((sin(Double(frameIndex) * 1.05 + yNorm * 4.0) * 1.2 * amp).rounded())
                : 0
            return (hemWave, breathY)

        case .hermes:
            // Energetic running stride bounce + forward lean + wing flutter.
            let strideYValues: [Int] = isHover ? [0, -4, -5, -2] : [0, -2, -4, -3, -1, -2]
            let dy = strideYValues[frameIndex % strideYValues.count]
            let leanX = (yNorm < 0.58) ? Int((wave * 1.3 * amp).rounded()) : 0
            let wingFlap = (xNorm < 0.45 && yNorm < 0.40) ? Int((wave * 1.8 * amp).rounded()) : 0
            return (leanX, dy + wingFlap)
        }
    }

    private static func applyHighlight(
        pixel: RGBAPixel,
        god: MythGod,
        xNorm: Double,
        yNorm: Double,
        phase: Double,
        frameIndex: Int,
        isHover: Bool
    ) -> RGBAPixel {
        var out = pixel

        switch god {
        case .hercules:
            // Warm power shimmer on lion mane & raised club.
            if xNorm > 0.50 && yNorm < 0.35 && frameIndex % 3 == 1 {
                return boost(out, dr: 24, dg: 18, db: 6)
            }

        case .hades:
            // Crackling ice-blue glint on bident prongs.
            if xNorm < 0.28 && yNorm < 0.34 && out.r > 95 {
                let pulse = (frameIndex % 2 == 0) ? 34 : 10
                return boost(out, dr: pulse / 2, dg: pulse, db: pulse + 16)
            }

        case .hephaestus:
            // Bright amber forge glow on anvil top when hammer strikes.
            let isStrikeFrame = (isHover && frameIndex == 3) || (!isHover && frameIndex == 4)
            if isStrikeFrame && xNorm > 0.56 && yNorm > 0.44 && yNorm < 0.64 && out.r > 130 {
                return boost(out, dr: 42, dg: 28, db: 8)
            }

        case .athena:
            // Diagonal golden specular sweep across Medusa Aegis shield + spear tip twinkle.
            let diag = xNorm + yNorm * 0.7
            let sweepCenter = 0.85 + phase * 0.55
            if xNorm > 0.54 && yNorm > 0.32 && yNorm < 0.70 && abs(diag - sweepCenter) < 0.08 {
                return boost(out, dr: 36, dg: 30, db: 16)
            }
            if xNorm < 0.25 && yNorm < 0.24 && out.r > 120 && frameIndex % 2 == 1 {
                return boost(out, dr: 32, dg: 32, db: 36)
            }

        case .asclepius:
            // Luminous cyan/magenta pulse on the elixir bottle & serpent shimmer.
            if xNorm > 0.72 && yNorm > 0.26 && yNorm < 0.46 && (out.b > 120 || out.r > 150) {
                let pulse = (frameIndex % 2 == 0) ? 28 : 8
                return boost(out, dr: pulse, dg: pulse / 2, db: pulse + 14)
            }
            if xNorm < 0.35 && abs(yNorm - (0.18 + phase * 0.55)) < 0.07 && out.g > out.r {
                return boost(out, dr: 10, dg: 26, db: 16)
            }

        case .kronos:
            // Silver sheen traveling down the curved crescent scythe blade.
            if xNorm > 0.54 && yNorm > 0.14 && yNorm < 0.52 && out.b > 90 {
                if abs(xNorm - (0.55 + phase * 0.42)) < 0.08 {
                    return boost(out, dr: 34, dg: 34, db: 38)
                }
            }

        case .hermes:
            // Golden gleam on winged helm & caduceus.
            if (yNorm < 0.26 || xNorm < 0.35) && out.r > 140 && out.g > 110 && frameIndex % 2 == 1 {
                return boost(out, dr: 24, dg: 20, db: 10)
            }
        }

        if isHover {
            out = boost(out, dr: 8, dg: 8, db: 6)
        }
        return out
    }

    private static func boost(_ p: RGBAPixel, dr: Int, dg: Int, db: Int) -> RGBAPixel {
        let aScale = Double(p.a) / 255.0
        let maxC = Int((255.0 * aScale).rounded())
        return RGBAPixel(
            r: UInt8(min(maxC, Int(p.r) + dr)),
            g: UInt8(min(maxC, Int(p.g) + dg)),
            b: UInt8(min(maxC, Int(p.b) + db)),
            a: p.a
        )
    }
}
