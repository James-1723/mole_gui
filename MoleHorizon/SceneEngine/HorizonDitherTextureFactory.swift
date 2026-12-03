import CoreGraphics
import Foundation
import SpriteKit

/// Generates the 180-degree vertical smooth Horizon atmospheric backdrop (`#0A0D14` -> `#0C3A78` -> `#2F8FD8` -> `#EFC794`).
public enum HorizonDitherTextureFactory {
    public struct RGBAPixel: Equatable, Sendable {
        public let r: UInt8
        public let g: UInt8
        public let b: UInt8
        public let a: UInt8

        public init(r: UInt8, g: UInt8, b: UInt8, a: UInt8 = 255) {
            self.r = r
            self.g = g
            self.b = b
            self.a = a
        }
    }

    public static let deepNight = RGBAPixel(r: 0x0A, g: 0x0D, b: 0x14)
    public static let midnightBlue = RGBAPixel(r: 0x0C, g: 0x3A, b: 0x78)
    public static let skyBlue = RGBAPixel(r: 0x2F, g: 0x8F, b: 0xD8)
    public static let sandHorizon = RGBAPixel(r: 0xEF, g: 0xC7, b: 0x94)
    public static let sandShadow = RGBAPixel(r: 0xD9, g: 0xAB, b: 0x76)

    public static let paletteColors: [RGBAPixel] = [
        deepNight,
        midnightBlue,
        skyBlue,
        sandHorizon,
        sandShadow,
    ]

    /// Generates a smooth continuous RGBA `CGImage` (`row 0` = deep night sky, `row height-1` = warm sand ground).
    public static func makeCGImage(
        pixelWidth: Int = 1120,
        pixelHeight: Int = 2000,
        ditherCellSize: Int = 2
    ) -> CGImage? {
        _ = ditherCellSize
        let width = max(16, pixelWidth)
        let height = max(32, pixelHeight)

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }

        // CoreGraphics uses bottom-left origin: draw bottom=sand (#EFC794) up to top=night (#0A0D14).
        // CGGradient locations must be in ascending order.
        let cgColors: [CGColor] = [
            cgColor(sandHorizon),
            cgColor(skyBlue),
            cgColor(midnightBlue),
            cgColor(deepNight),
        ]
        let locations: [CGFloat] = [0.11, 0.33, 0.67, 1.0]
        if let gradient = CGGradient(
            colorsSpace: colorSpace,
            colors: cgColors as CFArray,
            locations: locations
        ) {
            ctx.drawLinearGradient(
                gradient,
                start: CGPoint(x: 0, y: 0),
                end: CGPoint(x: 0, y: CGFloat(height)),
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
        }

        // Smooth layered desert horizon dunes at the bottom ~11.5% of the world.
        drawSmoothDuneLayer(
            in: ctx,
            width: CGFloat(width),
            height: CGFloat(height),
            baseYFraction: 0.112,
            amplitude: CGFloat(height) * 0.008,
            phase: 0.4,
            frequency: 2.3,
            topColor: cgColor(sandHorizon),
            bottomColor: cgColor(RGBAPixel(r: 0xE6, g: 0xBA, b: 0x84))
        )

        drawSmoothDuneLayer(
            in: ctx,
            width: CGFloat(width),
            height: CGFloat(height),
            baseYFraction: 0.072,
            amplitude: CGFloat(height) * 0.006,
            phase: 2.1,
            frequency: 3.1,
            topColor: cgColor(RGBAPixel(r: 0xE4, g: 0xB8, b: 0x82)),
            bottomColor: cgColor(sandShadow)
        )

        return ctx.makeImage()
    }

    @MainActor
    public static func makeSKTexture(pixelWidth: Int = 1120, pixelHeight: Int = 2000) -> SKTexture? {
        guard let cgImage = makeCGImage(pixelWidth: pixelWidth, pixelHeight: pixelHeight) else {
            return nil
        }
        let texture = SKTexture(cgImage: cgImage)
        texture.filteringMode = .linear
        return texture
    }

    private static func cgColor(_ p: RGBAPixel) -> CGColor {
        CGColor(
            red: CGFloat(p.r) / 255.0,
            green: CGFloat(p.g) / 255.0,
            blue: CGFloat(p.b) / 255.0,
            alpha: CGFloat(p.a) / 255.0
        )
    }

    private static func drawSmoothDuneLayer(
        in ctx: CGContext,
        width: CGFloat,
        height: CGFloat,
        baseYFraction: CGFloat,
        amplitude: CGFloat,
        phase: CGFloat,
        frequency: CGFloat,
        topColor: CGColor,
        bottomColor: CGColor
    ) {
        let baseY = height * baseYFraction
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: 0))
        path.addLine(to: CGPoint(x: 0, y: baseY))

        let steps = 64
        for step in 0...steps {
            let t = CGFloat(step) / CGFloat(steps)
            let x = t * width
            let y = baseY + sin(t * .pi * frequency + phase) * amplitude
                + cos(t * .pi * (frequency * 0.65) - phase * 0.5) * (amplitude * 0.45)
            path.addLine(to: CGPoint(x: x, y: y))
        }
        path.addLine(to: CGPoint(x: width, y: 0))
        path.closeSubpath()

        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()
        if let duneGrad = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: [bottomColor, topColor] as CFArray,
            locations: [0.0, 1.0]
        ) {
            ctx.drawLinearGradient(
                duneGrad,
                start: CGPoint(x: 0, y: 0),
                end: CGPoint(x: 0, y: baseY + amplitude * 1.5),
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
        }
        ctx.restoreGState()
    }
}
