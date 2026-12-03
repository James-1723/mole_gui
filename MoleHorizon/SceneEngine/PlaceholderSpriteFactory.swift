import AppKit
import CoreGraphics
import Foundation
import SpriteKit

/// Animation states supported by each mythological character sprite.
public enum GodSpriteAnimationKind: String, CaseIterable, Sendable {
    case idle
    case hover
    case jump
    case celebrate
}

/// Collection of nearest-neighbor pixel frames per animation state for one god.
public struct GodSpriteAnimationFrames: Sendable {
    public let idle: [CGImage]
    public let hover: [CGImage]
    public let jump: [CGImage]
    public let celebrate: [CGImage]

    public func frames(for kind: GodSpriteAnimationKind) -> [CGImage] {
        switch kind {
        case .idle: return idle
        case .hover: return hover
        case .jump: return jump
        case .celebrate: return celebrate
        }
    }
}

/// Procedurally crafts 48x48 pixel-art mythological sprites with crisp 1px dark outlines.
/// Palette is constrained to Horizon colors plus warm skin, bronze, gold, and specular highlights.
public enum PlaceholderSpriteFactory {
    public static let spriteSize = 48

    private struct RGBA: Equatable {
        let r: UInt8
        let g: UInt8
        let b: UInt8
        let a: UInt8

        static let clear = RGBA(r: 0, g: 0, b: 0, a: 0)
        static let outline = RGBA(r: 0x0A, g: 0x0D, b: 0x14, a: 255)      // #0A0D14
        static let deepBlue = RGBA(r: 0x0C, g: 0x3A, b: 0x78, a: 255)     // #0C3A78
        static let skyBlue = RGBA(r: 0x2F, g: 0x8F, b: 0xD8, a: 255)      // #2F8FD8
        static let skinLight = RGBA(r: 0xEF, g: 0xC7, b: 0x94, a: 255)    // #EFC794
        static let skinShadow = RGBA(r: 0xD2, g: 0x9B, b: 0x67, a: 255)   // Warm bronze
        static let woodLeather = RGBA(r: 0x9D, g: 0x68, b: 0x40, a: 255)  // Leather / wood
        static let gold = RGBA(r: 0xF5, g: 0xC9, b: 0x7B, a: 255)         // Gold armor / props
        static let specular = RGBA(r: 0xFF, g: 0xF6, b: 0xE5, a: 255)     // Warm white glint
    }

    private struct PixelBuffer48 {
        private var pixels: [RGBA] = Array(repeating: .clear, count: 48 * 48)

        func get(_ x: Int, _ y: Int) -> RGBA {
            guard x >= 0, x < 48, y >= 0, y < 48 else { return .clear }
            return pixels[y * 48 + x]
        }

        mutating func set(_ x: Int, _ y: Int, _ color: RGBA) {
            guard x >= 0, x < 48, y >= 0, y < 48 else { return }
            pixels[y * 48 + x] = color
        }

        mutating func fillRect(x: Int, y: Int, width: Int, height: Int, color: RGBA) {
            guard width > 0, height > 0 else { return }
            for py in y..<(y + height) {
                for px in x..<(x + width) {
                    set(px, py, color)
                }
            }
        }

        mutating func drawLine(x0: Int, y0: Int, x1: Int, y1: Int, color: RGBA) {
            let dx = abs(x1 - x0)
            let dy = -abs(y1 - y0)
            let sx = x0 < x1 ? 1 : -1
            let sy = y0 < y1 ? 1 : -1
            var err = dx + dy
            var x = x0
            var y = y0

            while true {
                set(x, y, color)
                if x == x1 && y == y1 { break }
                let e2 = 2 * err
                if e2 >= dy {
                    err += dy
                    x += sx
                }
                if e2 <= dx {
                    err += dx
                    y += sy
                }
            }
        }

        /// Adds a crisp 1px `#0A0D14` outline around all opaque pixels.
        mutating func applyOutline() {
            let snapshot = pixels
            let offsets = [(-1, 0), (1, 0), (0, -1), (0, 1)]
            for y in 0..<48 {
                for x in 0..<48 {
                    guard snapshot[y * 48 + x] == .clear else { continue }
                    for (ox, oy) in offsets {
                        let nx = x + ox
                        let ny = y + oy
                        if nx >= 0, nx < 48, ny >= 0, ny < 48, snapshot[ny * 48 + nx].a > 0 {
                            pixels[y * 48 + x] = .outline
                            break
                        }
                    }
                }
            }
        }

        func makeCGImage() -> CGImage? {
            var bytes = [UInt8](repeating: 0, count: 48 * 48 * 4)
            for i in 0..<pixels.count {
                let p = pixels[i]
                let o = i * 4
                bytes[o] = p.r
                bytes[o + 1] = p.g
                bytes[o + 2] = p.b
                bytes[o + 3] = p.a
            }
            let data = Data(bytes)
            guard let provider = CGDataProvider(data: data as CFData) else { return nil }
            return CGImage(
                width: 48,
                height: 48,
                bitsPerComponent: 8,
                bitsPerPixel: 32,
                bytesPerRow: 48 * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                provider: provider,
                decode: nil,
                shouldInterpolate: false,
                intent: .defaultIntent
            )
        }
    }

    public static func makeAnimationFrames(for god: MythGod) -> GodSpriteAnimationFrames {
        let idle = (0..<6).compactMap { drawFrame(god: god, kind: .idle, frame: $0) }
        let hover = (0..<4).compactMap { drawFrame(god: god, kind: .hover, frame: $0) }
        let jump = (0..<4).compactMap { drawFrame(god: god, kind: .jump, frame: $0) }
        let celebrate = (0..<6).compactMap { drawFrame(god: god, kind: .celebrate, frame: $0) }
        return GodSpriteAnimationFrames(idle: idle, hover: hover, jump: jump, celebrate: celebrate)
    }

    @MainActor
    public static func loadBundledSpriteTexture(for god: MythGod) -> SKTexture? {
        let assetName = "god_\(god.rawValue)"
        guard let nsImage = NSImage(named: assetName),
              let cgImage = nsImage.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return nil
        }
        let tex = SKTexture(cgImage: cgImage)
        tex.filteringMode = .nearest
        return tex
    }

    @MainActor
    public static func makeSKTextures(for god: MythGod) -> [GodSpriteAnimationKind: [SKTexture]] {
        let frames = makeAnimationFrames(for: god)
        var result: [GodSpriteAnimationKind: [SKTexture]] = [:]
        for kind in GodSpriteAnimationKind.allCases {
            result[kind] = frames.frames(for: kind).map { cgImage in
                let tex = SKTexture(cgImage: cgImage)
                tex.filteringMode = .nearest
                return tex
            }
        }
        return result
    }

    private static func drawFrame(god: MythGod, kind: GodSpriteAnimationKind, frame: Int) -> CGImage? {
        var canvas = PixelBuffer48()

        let bobY: Int
        switch kind {
        case .idle:
            bobY = (frame == 2 || frame == 3) ? -1 : 0
        case .hover:
            bobY = (frame == 1 || frame == 2) ? -2 : -1
        case .jump:
            bobY = [2, -2, -5, -4][frame % 4]
        case .celebrate:
            bobY = (frame % 2 == 1) ? -3 : 0
        }

        let capeWave: Int
        switch kind {
        case .idle: capeWave = [0, 1, 2, 2, 1, 0][frame % 6]
        case .hover: capeWave = [1, 2, 1, 2][frame % 4]
        case .jump: capeWave = 2
        case .celebrate: capeWave = (frame % 2 == 0) ? 1 : 2
        }

        let isBlinking = (kind == .idle && frame == 4)
        let sparkleOn = (kind == .hover && frame % 2 == 1)
            || (kind == .celebrate && frame % 2 == 1)
            || (kind == .idle && frame == 3)

        drawCharacterBody(
            canvas: &canvas,
            god: god,
            bobY: bobY,
            capeWave: capeWave,
            raisedArms: kind == .jump || kind == .celebrate,
            isBlinking: isBlinking
        )
        drawCharacterAttireAndProps(
            canvas: &canvas,
            god: god,
            bobY: bobY,
            capeWave: capeWave,
            sparkleOn: sparkleOn,
            isBlinking: isBlinking,
            kind: kind
        )

        // Apply crisp 1px dark silhouette outline before adding isolated floating sparkles.
        canvas.applyOutline()

        if kind == .celebrate {
            drawCelebrationSparkles(canvas: &canvas, frame: frame)
        }

        return canvas.makeCGImage()
    }

    private static func drawCharacterBody(
        canvas: inout PixelBuffer48,
        god: MythGod,
        bobY: Int,
        capeWave: Int,
        raisedArms: Bool,
        isBlinking: Bool
    ) {
        let robePrimary: RGBA = (god == .hades || god == .kronos) ? .deepBlue : .skyBlue
        let robeShadow: RGBA = (god == .hades || god == .kronos) ? .outline : .deepBlue
        let robeTrim: RGBA = (god == .athena || god == .asclepius || god == .hermes) ? .gold : .skinLight

        // Flowing cloak behind torso
        let cloakOffset = capeWave
        canvas.fillRect(x: 15 - cloakOffset, y: 21 + bobY, width: 17 + cloakOffset, height: 15, color: robeShadow)
        canvas.fillRect(x: 13 - cloakOffset, y: 25 + bobY, width: 3, height: 12, color: robeShadow)
        if cloakOffset > 0 {
            canvas.fillRect(x: 12 - cloakOffset, y: 31 + bobY, width: 2, height: 6, color: robePrimary)
        }

        // Legs & sandals
        let isLongRobe = (god == .hades || god == .asclepius || god == .kronos || god == .athena)
        if isLongRobe {
            canvas.fillRect(x: 17, y: 31 + bobY, width: 14, height: 10, color: robePrimary)
            canvas.fillRect(x: 17, y: 39 + bobY, width: 14, height: 2, color: robeTrim)
            // Feet
            canvas.fillRect(x: 18, y: 41 + bobY, width: 4, height: 3, color: .woodLeather)
            canvas.fillRect(x: 26, y: 41 + bobY, width: 4, height: 3, color: .woodLeather)
        } else {
            canvas.fillRect(x: 18, y: 33 + bobY, width: 4, height: 8, color: .skinShadow)
            canvas.fillRect(x: 26, y: 33 + bobY, width: 4, height: 8, color: .skinShadow)
            canvas.fillRect(x: 17, y: 40 + bobY, width: 5, height: 4, color: .woodLeather)
            canvas.fillRect(x: 26, y: 40 + bobY, width: 5, height: 4, color: .woodLeather)
            canvas.fillRect(x: 17, y: 43 + bobY, width: 5, height: 1, color: .gold)
            canvas.fillRect(x: 26, y: 43 + bobY, width: 5, height: 1, color: .gold)
        }

        // Tunic / torso
        canvas.fillRect(x: 17, y: 21 + bobY, width: 14, height: 12, color: robePrimary)
        canvas.fillRect(x: 27, y: 21 + bobY, width: 4, height: 12, color: robeShadow)
        canvas.fillRect(x: 17, y: 29 + bobY, width: 14, height: 2, color: robeTrim) // Belt
        canvas.fillRect(x: 22, y: 29 + bobY, width: 3, height: 2, color: .gold)     // Clasp

        // Muscular / draped arms
        if raisedArms {
            canvas.fillRect(x: 13, y: 18 + bobY, width: 4, height: 5, color: .skinLight)
            canvas.fillRect(x: 31, y: 18 + bobY, width: 4, height: 5, color: .skinLight)
        } else {
            canvas.fillRect(x: 14, y: 22 + bobY, width: 3, height: 8, color: .skinLight)
            canvas.fillRect(x: 14, y: 28 + bobY, width: 3, height: 2, color: .skinShadow)
            canvas.fillRect(x: 31, y: 22 + bobY, width: 3, height: 8, color: .skinLight)
            canvas.fillRect(x: 31, y: 28 + bobY, width: 3, height: 2, color: .skinShadow)
        }

        // Head & facial expression
        canvas.fillRect(x: 18, y: 11 + bobY, width: 12, height: 10, color: .skinLight)
        canvas.fillRect(x: 18, y: 19 + bobY, width: 12, height: 2, color: .skinShadow)
        canvas.fillRect(x: 28, y: 12 + bobY, width: 2, height: 8, color: .skinShadow)

        if isBlinking {
            canvas.fillRect(x: 20, y: 16 + bobY, width: 2, height: 1, color: .outline)
            canvas.fillRect(x: 26, y: 16 + bobY, width: 2, height: 1, color: .outline)
        } else {
            canvas.fillRect(x: 20, y: 15 + bobY, width: 2, height: 2, color: .outline)
            canvas.fillRect(x: 26, y: 15 + bobY, width: 2, height: 2, color: .outline)
        }
    }

    private static func drawCharacterAttireAndProps(
        canvas: inout PixelBuffer48,
        god: MythGod,
        bobY: Int,
        capeWave: Int,
        sparkleOn: Bool,
        isBlinking: Bool,
        kind: GodSpriteAnimationKind
    ) {
        switch god {
        case .hercules:
            // Nemean lion pelt hood + ears + mane + chest paws + studded wooden club
            canvas.fillRect(x: 16, y: 7 + bobY, width: 16, height: 5, color: .gold)
            canvas.fillRect(x: 16, y: 6 + bobY, width: 3, height: 2, color: .woodLeather)
            canvas.fillRect(x: 29, y: 6 + bobY, width: 3, height: 2, color: .woodLeather)
            canvas.fillRect(x: 15, y: 11 + bobY, width: 3, height: 8, color: .woodLeather)
            canvas.fillRect(x: 30, y: 11 + bobY, width: 3, height: 8, color: .woodLeather)
            // Crossed lion pelt sash on chest
            canvas.drawLine(x0: 17, y0: 21 + bobY, x1: 29, y1: 28 + bobY, color: .gold)
            canvas.drawLine(x0: 29, y0: 21 + bobY, x1: 17, y1: 28 + bobY, color: .woodLeather)
            // Heavy club angled over right shoulder
            canvas.drawLine(x0: 32, y0: 28 + bobY, x1: 39, y1: 13 + bobY, color: .woodLeather)
            canvas.drawLine(x0: 33, y0: 28 + bobY, x1: 40, y1: 13 + bobY, color: .woodLeather)
            canvas.fillRect(x: 36, y: 9 + bobY, width: 5, height: 7, color: .woodLeather)
            canvas.fillRect(x: 37, y: 10 + bobY, width: 3, height: 4, color: .gold)
            if sparkleOn { canvas.set(40, 8 + bobY, .specular) }

        case .hades:
            // Spiked dark crown with cerulean crystal + tall underworld bident
            canvas.fillRect(x: 17, y: 8 + bobY, width: 14, height: 3, color: .deepBlue)
            canvas.fillRect(x: 18, y: 6 + bobY, width: 2, height: 3, color: .gold)
            canvas.fillRect(x: 23, y: 5 + bobY, width: 2, height: 4, color: .skyBlue)
            canvas.fillRect(x: 28, y: 6 + bobY, width: 2, height: 3, color: .gold)
            // Subtle pale beard
            canvas.fillRect(x: 20, y: 19 + bobY, width: 8, height: 3, color: .deepBlue)
            // Tall two-pronged bident
            canvas.fillRect(x: 36, y: 13 + bobY, width: 2, height: 30, color: .deepBlue)
            canvas.fillRect(x: 33, y: 12 + bobY, width: 8, height: 2, color: .gold)
            canvas.fillRect(x: 33, y: 6 + bobY, width: 2, height: 7, color: .skyBlue)
            canvas.fillRect(x: 39, y: 6 + bobY, width: 2, height: 7, color: .skyBlue)
            if sparkleOn {
                canvas.set(34, 5 + bobY, .specular)
                canvas.set(40, 5 + bobY, .specular)
            }

        case .hephaestus:
            // Blacksmith headband + beard + leather forge apron + heavy iron hammer with embers
            canvas.fillRect(x: 18, y: 10 + bobY, width: 12, height: 2, color: .woodLeather)
            canvas.fillRect(x: 19, y: 18 + bobY, width: 10, height: 3, color: .woodLeather) // Beard
            canvas.fillRect(x: 19, y: 22 + bobY, width: 10, height: 12, color: .woodLeather) // Apron
            canvas.fillRect(x: 21, y: 24 + bobY, width: 6, height: 3, color: .gold)
            // Forge hammer
            canvas.drawLine(x0: 32, y0: 29 + bobY, x1: 37, y1: 16 + bobY, color: .woodLeather)
            canvas.drawLine(x0: 33, y0: 29 + bobY, x1: 38, y1: 16 + bobY, color: .woodLeather)
            canvas.fillRect(x: 33, y: 11 + bobY, width: 10, height: 6, color: .deepBlue)
            canvas.fillRect(x: 35, y: 12 + bobY, width: 6, height: 3, color: .gold)
            if sparkleOn {
                canvas.set(42, 10 + bobY, .specular)
                canvas.set(43, 15 + bobY, .gold)
            }

        case .athena:
            // Golden Corinthian crested helm + aegis chest plate + spear + perched pixel owl
            canvas.fillRect(x: 21, y: 4 + bobY, width: 6, height: 3, color: .gold)
            canvas.fillRect(x: 22, y: 3 + bobY, width: 4, height: 2, color: .specular)
            canvas.fillRect(x: 17, y: 7 + bobY, width: 14, height: 5, color: .gold)
            canvas.fillRect(x: 22, y: 23 + bobY, width: 4, height: 4, color: .gold) // Aegis medallion
            // Spear on right
            canvas.fillRect(x: 36, y: 10 + bobY, width: 2, height: 33, color: .woodLeather)
            canvas.fillRect(x: 35, y: 6 + bobY, width: 4, height: 4, color: .gold)
            canvas.fillRect(x: 36, y: 4 + bobY, width: 2, height: 3, color: .specular)
            // Perched Owl on left arm/perch
            let owlY = 17 + bobY + (capeWave % 2 == 1 ? -1 : 0)
            canvas.fillRect(x: 6, y: owlY, width: 7, height: 8, color: .skinLight)
            canvas.fillRect(x: 7, y: owlY + 3, width: 5, height: 4, color: .specular)
            canvas.set(6, owlY - 1, .gold) // Ear tufts
            canvas.set(12, owlY - 1, .gold)
            if isBlinking {
                canvas.set(8, owlY + 1, .outline)
                canvas.set(10, owlY + 1, .outline)
            } else {
                canvas.set(8, owlY + 1, .gold)
                canvas.set(10, owlY + 1, .gold)
            }
            canvas.set(9, owlY + 2, .woodLeather) // Beak

        case .asclepius:
            // Laurel wreath + healer beard + tall golden Rod of Asclepius with coiled serpent
            canvas.fillRect(x: 17, y: 9 + bobY, width: 14, height: 3, color: .skyBlue)
            canvas.fillRect(x: 22, y: 8 + bobY, width: 4, height: 2, color: .gold)
            canvas.fillRect(x: 20, y: 18 + bobY, width: 8, height: 3, color: .specular) // Sage beard
            // Tall golden staff
            canvas.fillRect(x: 36, y: 9 + bobY, width: 2, height: 34, color: .gold)
            canvas.fillRect(x: 35, y: 7 + bobY, width: 4, height: 3, color: .specular)
            // Coiled serpent wrapping around staff
            canvas.fillRect(x: 34, y: 12 + bobY, width: 2, height: 2, color: .skyBlue)
            canvas.fillRect(x: 37, y: 15 + bobY, width: 3, height: 2, color: .skyBlue)
            canvas.fillRect(x: 34, y: 18 + bobY, width: 3, height: 2, color: .skyBlue)
            canvas.fillRect(x: 37, y: 21 + bobY, width: 3, height: 2, color: .skyBlue)
            canvas.fillRect(x: 34, y: 24 + bobY, width: 2, height: 2, color: .skyBlue)
            if sparkleOn { canvas.set(37, 6 + bobY, .specular) }

        case .kronos:
            // Deep Titan hood + hourglass medallion + curved golden crescent sickle
            canvas.fillRect(x: 16, y: 7 + bobY, width: 16, height: 6, color: .deepBlue)
            canvas.fillRect(x: 16, y: 11 + bobY, width: 2, height: 10, color: .deepBlue)
            canvas.fillRect(x: 30, y: 11 + bobY, width: 2, height: 10, color: .deepBlue)
            canvas.fillRect(x: 22, y: 23 + bobY, width: 4, height: 5, color: .gold) // Hourglass clasp
            // Sickle shaft + curved blade
            canvas.fillRect(x: 36, y: 13 + bobY, width: 2, height: 30, color: .woodLeather)
            canvas.fillRect(x: 35, y: 9 + bobY, width: 7, height: 3, color: .gold)
            canvas.fillRect(x: 40, y: 11 + bobY, width: 3, height: 5, color: .gold)
            canvas.fillRect(x: 39, y: 15 + bobY, width: 2, height: 3, color: .specular)
            if sparkleOn { canvas.set(42, 9 + bobY, .specular) }

        case .hermes:
            // Winged petasos helmet + fluttering wings + winged sandals + caduceus
            canvas.fillRect(x: 16, y: 8 + bobY, width: 16, height: 3, color: .gold)
            let wingOffset = (kind == .idle && capeWave > 0) || kind == .hover ? -1 : 0
            canvas.fillRect(x: 11, y: 6 + bobY + wingOffset, width: 5, height: 3, color: .specular)
            canvas.fillRect(x: 32, y: 6 + bobY + wingOffset, width: 5, height: 3, color: .specular)
            // Winged sandal flashes
            canvas.fillRect(x: 14, y: 40 + bobY, width: 3, height: 2, color: .specular)
            canvas.fillRect(x: 31, y: 40 + bobY, width: 3, height: 2, color: .specular)
            // Caduceus wand
            canvas.fillRect(x: 37, y: 14 + bobY, width: 2, height: 23, color: .gold)
            canvas.fillRect(x: 34, y: 14 + bobY, width: 8, height: 2, color: .specular)
            canvas.set(36, 17 + bobY, .skyBlue)
            canvas.set(39, 19 + bobY, .skyBlue)
            if sparkleOn { canvas.set(38, 12 + bobY, .specular) }
        }
    }

    private static func drawCelebrationSparkles(canvas: inout PixelBuffer48, frame: Int) {
        let positions: [(Int, Int)] = frame % 2 == 0
            ? [(8, 8), (40, 7), (7, 28), (42, 26)]
            : [(11, 5), (37, 9), (9, 21), (41, 33)]
        for (px, py) in positions {
            canvas.fillRect(x: px, y: py, width: 2, height: 2, color: .gold)
            canvas.set(px, py - 1, .specular)
        }
    }
}
