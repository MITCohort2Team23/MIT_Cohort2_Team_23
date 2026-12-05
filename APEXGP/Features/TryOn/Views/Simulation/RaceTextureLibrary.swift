//
//  RaceTextureLibrary.swift
//  f1
//
//  Procedural CGImage-backed RealityKit textures and PBR material helpers for TryOn 3D circuits & cars.
//

import CoreGraphics
import Metal
import RealityKit
import UIKit

enum RaceEnvironmentStyle: String, Equatable {
    case day
    case dusk
    case night

    init(weather: String) {
        let lower = weather.lowercased()
        if lower.contains("night") {
            self = .night
        } else if lower.contains("twilight") {
            self = .dusk
        } else {
            self = .day
        }
    }
}

@MainActor
enum RaceTextureLibrary {
    private static var cache: [String: TextureResource] = [:]
    private static var skyImageCache: [RaceEnvironmentStyle: CGImage] = [:]

    private static let repeatSampler: MaterialParameters.Texture.Sampler = {
        let desc = MTLSamplerDescriptor()
        desc.sAddressMode = .repeat
        desc.tAddressMode = .repeat
        desc.minFilter = .linear
        desc.magFilter = .linear
        desc.mipFilter = .linear
        return MaterialParameters.Texture.Sampler(desc)
    }()

    private static let clampSampler: MaterialParameters.Texture.Sampler = {
        let desc = MTLSamplerDescriptor()
        desc.sAddressMode = .clampToEdge
        desc.tAddressMode = .clampToEdge
        desc.minFilter = .linear
        desc.magFilter = .linear
        desc.mipFilter = .linear
        return MaterialParameters.Texture.Sampler(desc)
    }()

    // MARK: - Material Helpers

    static func pbr(
        color: UIColor = .white,
        texture: TextureResource? = nil,
        repeatUV: Bool = true,
        roughness: Float = 0.7,
        metallic: Float = 0.0,
        doubleSided: Bool = false
    ) -> PhysicallyBasedMaterial {
        var mat = PhysicallyBasedMaterial()
        if let texture {
            let texParam = MaterialParameters.Texture(texture, sampler: repeatUV ? repeatSampler : clampSampler)
            mat.baseColor = .init(tint: color, texture: texParam)
        } else {
            mat.baseColor = .init(tint: color)
        }
        mat.roughness = .init(floatLiteral: roughness)
        mat.metallic = .init(floatLiteral: metallic)
        if doubleSided {
            mat.faceCulling = .none
        }
        return mat
    }

    static func paint(color: UIColor) -> PhysicallyBasedMaterial {
        var mat = PhysicallyBasedMaterial()
        mat.baseColor = .init(tint: color)
        mat.metallic = .init(floatLiteral: 0.35)
        mat.roughness = .init(floatLiteral: 0.22)
        mat.clearcoat = .init(scale: 1.0)
        mat.clearcoatRoughness = .init(floatLiteral: 0.05)
        return mat
    }

    // MARK: - Procedural Textures

    static func asphalt() -> TextureResource? {
        cached(key: "asphalt_v1", size: CGSize(width: 256, height: 256)) { ctx, rect in
            ctx.setFillColor(UIColor(red: 0.145, green: 0.150, blue: 0.175, alpha: 1.0).cgColor)
            ctx.fill(rect)

            var rng = SeededGenerator(seed: 101)
            // Aggregate speckles
            for _ in 0..<2400 {
                let x = CGFloat.random(in: 0..<rect.width, using: &rng)
                let y = CGFloat.random(in: 0..<rect.height, using: &rng)
                let sz = CGFloat.random(in: 1.0...2.4, using: &rng)
                let lum = CGFloat.random(in: 0.09...0.24, using: &rng)
                ctx.setFillColor(UIColor(white: lum, alpha: 0.65).cgColor)
                ctx.fill(CGRect(x: x, y: y, width: sz, height: sz))
            }
            // Subtle darker rubber streaks along V
            for _ in 0..<18 {
                let x = CGFloat.random(in: 18..<(rect.width - 18), using: &rng)
                let w = CGFloat.random(in: 6...16, using: &rng)
                ctx.setFillColor(UIColor(red: 0.06, green: 0.065, blue: 0.08, alpha: 0.28).cgColor)
                ctx.fill(CGRect(x: x, y: 0, width: w, height: rect.height))
            }
        }
    }

    static func grass() -> TextureResource? {
        cached(key: "grass_v1", size: CGSize(width: 256, height: 256)) { ctx, rect in
            let stripeW: CGFloat = 32
            for i in 0..<8 {
                let isLight = i % 2 == 0
                let c = isLight
                    ? UIColor(red: 0.075, green: 0.215, blue: 0.095, alpha: 1.0)
                    : UIColor(red: 0.055, green: 0.175, blue: 0.075, alpha: 1.0)
                ctx.setFillColor(c.cgColor)
                ctx.fill(CGRect(x: CGFloat(i) * stripeW, y: 0, width: stripeW, height: rect.height))
            }

            var rng = SeededGenerator(seed: 202)
            for _ in 0..<2000 {
                let x = CGFloat.random(in: 0..<rect.width, using: &rng)
                let y = CGFloat.random(in: 0..<rect.height, using: &rng)
                let sz = CGFloat.random(in: 1.0...2.6, using: &rng)
                let g = CGFloat.random(in: 0.14...0.30, using: &rng)
                ctx.setFillColor(UIColor(red: g * 0.38, green: g, blue: g * 0.44, alpha: 0.45).cgColor)
                ctx.fill(CGRect(x: x, y: y, width: sz, height: sz))
            }
        }
    }

    static func gravel() -> TextureResource? {
        cached(key: "gravel_v1", size: CGSize(width: 256, height: 256)) { ctx, rect in
            ctx.setFillColor(UIColor(red: 0.44, green: 0.39, blue: 0.32, alpha: 1.0).cgColor)
            ctx.fill(rect)

            var rng = SeededGenerator(seed: 303)
            for _ in 0..<2800 {
                let x = CGFloat.random(in: 0..<rect.width, using: &rng)
                let y = CGFloat.random(in: 0..<rect.height, using: &rng)
                let sz = CGFloat.random(in: 1.5...3.4, using: &rng)
                let tone = CGFloat.random(in: 0.28...0.62, using: &rng)
                ctx.setFillColor(UIColor(red: tone * 1.05, green: tone * 0.94, blue: tone * 0.78, alpha: 0.72).cgColor)
                ctx.fillEllipse(in: CGRect(x: x, y: y, width: sz, height: sz))
            }
        }
    }

    static func tyreWall() -> TextureResource? {
        cached(key: "tyrewall_v1", size: CGSize(width: 256, height: 128)) { ctx, rect in
            let cols = 4
            let colW = rect.width / CGFloat(cols)
            for i in 0..<cols {
                let isRed = i % 2 == 0
                let base = isRed
                    ? UIColor(red: 0.88, green: 0.04, blue: 0.04, alpha: 1.0)
                    : UIColor(red: 0.93, green: 0.94, blue: 0.96, alpha: 1.0)
                ctx.setFillColor(base.cgColor)
                ctx.fill(CGRect(x: CGFloat(i) * colW, y: 0, width: colW, height: rect.height))

                // Subtle horizontal tyre stack seams
                ctx.setFillColor(UIColor.black.withAlphaComponent(0.24).cgColor)
                for row in 1..<4 {
                    let y = CGFloat(row) * (rect.height / 4.0)
                    ctx.fill(CGRect(x: CGFloat(i) * colW, y: y - 1.5, width: colW, height: 3))
                }
            }
        }
    }

    static func crowd() -> TextureResource? {
        cached(key: "crowd_v1", size: CGSize(width: 512, height: 256)) { ctx, rect in
            ctx.setFillColor(UIColor(red: 0.11, green: 0.11, blue: 0.15, alpha: 1.0).cgColor)
            ctx.fill(rect)

            // Grandstand concrete step rows
            let rows = 8
            let rowH = rect.height / CGFloat(rows)
            for r in 0..<rows {
                ctx.setFillColor(UIColor(white: 0.18, alpha: 1.0).cgColor)
                ctx.fill(CGRect(x: 0, y: CGFloat(r) * rowH, width: rect.width, height: 3))
            }

            let palette: [UIColor] = [
                UIColor(red: 0.88, green: 0.06, blue: 0.05, alpha: 1.0),
                .white,
                UIColor(red: 1.0, green: 0.50, blue: 0.05, alpha: 1.0),
                UIColor(red: 0.15, green: 0.82, blue: 0.78, alpha: 1.0),
                UIColor(red: 0.96, green: 0.80, blue: 0.16, alpha: 1.0),
                UIColor(red: 0.25, green: 0.45, blue: 0.88, alpha: 1.0),
                UIColor(white: 0.65, alpha: 1.0)
            ]

            var rng = SeededGenerator(seed: 404)
            for r in 0..<rows {
                let yBase = CGFloat(r) * rowH + rowH * 0.48
                var x: CGFloat = 8
                while x < rect.width - 6 {
                    let color = palette[Int.random(in: 0..<palette.count, using: &rng)]
                    ctx.setFillColor(color.cgColor)
                    let torsoW = CGFloat.random(in: 6...9, using: &rng)
                    let yOff = CGFloat.random(in: -3...3, using: &rng)
                    ctx.fillEllipse(in: CGRect(x: x, y: yBase + yOff, width: torsoW, height: 10))
                    ctx.setFillColor(UIColor(red: 0.88, green: 0.75, blue: 0.65, alpha: 1.0).cgColor)
                    ctx.fillEllipse(in: CGRect(x: x + 1.5, y: yBase + yOff - 5, width: 4.5, height: 4.5))
                    x += CGFloat.random(in: 9...14, using: &rng)
                }
            }
        }
    }

    static func sponsor(text: String, bg: UIColor, fg: UIColor) -> TextureResource? {
        let key = "sponsor_\(text)_\(bg.description)_\(fg.description)"
        return cached(key: key, size: CGSize(width: 512, height: 128)) { ctx, rect in
            ctx.setFillColor(bg.cgColor)
            ctx.fill(rect)

            // Crisp motorsport top/bottom trim
            ctx.setFillColor(fg.withAlphaComponent(0.9).cgColor)
            ctx.fill(CGRect(x: 0, y: 0, width: rect.width, height: 6))
            ctx.fill(CGRect(x: 0, y: rect.height - 6, width: rect.width, height: 6))

            UIGraphicsPushContext(ctx)
            let paragraph = NSMutableParagraphStyle()
            paragraph.alignment = .center
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 54, weight: .black),
                .foregroundColor: fg,
                .paragraphStyle: paragraph,
                .kern: 4.0
            ]
            let attrStr = NSAttributedString(string: text, attributes: attrs)
            let textSize = attrStr.size()
            let drawRect = CGRect(
                x: 16,
                y: (rect.height - textSize.height) * 0.5,
                width: rect.width - 32,
                height: textSize.height
            )
            attrStr.draw(in: drawRect)
            UIGraphicsPopContext()
        }
    }

    static func garageDoor(color: UIColor) -> TextureResource? {
        let key = "garage_\(color.description)"
        return cached(key: key, size: CGSize(width: 256, height: 256)) { ctx, rect in
            ctx.setFillColor(UIColor(red: 0.10, green: 0.11, blue: 0.14, alpha: 1.0).cgColor)
            ctx.fill(rect)

            // Horizontal shutter slats
            for row in 0..<12 {
                let y = CGFloat(row) * (rect.height / 12.0)
                ctx.setFillColor(UIColor(white: row % 2 == 0 ? 0.14 : 0.11, alpha: 1.0).cgColor)
                ctx.fill(CGRect(x: 8, y: y + 2, width: rect.width - 16, height: rect.height / 12.0 - 4))
            }

            // Team colour header bar
            ctx.setFillColor(color.cgColor)
            ctx.fill(CGRect(x: 0, y: 0, width: rect.width, height: 34))

            // Side frame pillars
            ctx.setFillColor(UIColor(red: 0.22, green: 0.23, blue: 0.27, alpha: 1.0).cgColor)
            ctx.fill(CGRect(x: 0, y: 0, width: 10, height: rect.height))
            ctx.fill(CGRect(x: rect.width - 10, y: 0, width: 10, height: rect.height))
        }
    }

    static func skyCGImage(style: RaceEnvironmentStyle) -> CGImage? {
        if let existing = skyImageCache[style] {
            return existing
        }
        let size = CGSize(width: 1024, height: 512)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        let image = renderer.image { rendererCtx in
            let ctx = rendererCtx.cgContext
            let colors: [CGColor]
            let locations: [CGFloat] = [0.0, 0.42, 0.50, 0.56, 1.0]

            switch style {
            case .day:
                colors = [
                    UIColor(red: 0.14, green: 0.34, blue: 0.62, alpha: 1.0).cgColor,
                    UIColor(red: 0.44, green: 0.64, blue: 0.84, alpha: 1.0).cgColor,
                    UIColor(red: 0.74, green: 0.82, blue: 0.90, alpha: 1.0).cgColor,
                    UIColor(red: 0.08, green: 0.14, blue: 0.09, alpha: 1.0).cgColor,
                    UIColor(red: 0.05, green: 0.08, blue: 0.06, alpha: 1.0).cgColor
                ]
            case .dusk:
                colors = [
                    UIColor(red: 0.09, green: 0.10, blue: 0.24, alpha: 1.0).cgColor,
                    UIColor(red: 0.38, green: 0.20, blue: 0.34, alpha: 1.0).cgColor,
                    UIColor(red: 0.86, green: 0.44, blue: 0.24, alpha: 1.0).cgColor,
                    UIColor(red: 0.08, green: 0.07, blue: 0.10, alpha: 1.0).cgColor,
                    UIColor(red: 0.04, green: 0.04, blue: 0.06, alpha: 1.0).cgColor
                ]
            case .night:
                colors = [
                    UIColor(red: 0.02, green: 0.025, blue: 0.06, alpha: 1.0).cgColor,
                    UIColor(red: 0.05, green: 0.065, blue: 0.14, alpha: 1.0).cgColor,
                    UIColor(red: 0.10, green: 0.11, blue: 0.20, alpha: 1.0).cgColor,
                    UIColor(red: 0.03, green: 0.035, blue: 0.05, alpha: 1.0).cgColor,
                    UIColor(red: 0.02, green: 0.02, blue: 0.03, alpha: 1.0).cgColor
                ]
            }

            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: locations) {
                ctx.drawLinearGradient(
                    gradient,
                    start: CGPoint(x: 0, y: 0),
                    end: CGPoint(x: 0, y: size.height),
                    options: []
                )
            }

            if style == .day {
                let sunCenter = CGPoint(x: size.width * 0.72, y: size.height * 0.26)
                let sunColors = [
                    UIColor(red: 1.0, green: 0.97, blue: 0.88, alpha: 0.95).cgColor,
                    UIColor(red: 1.0, green: 0.92, blue: 0.72, alpha: 0.35).cgColor,
                    UIColor(red: 1.0, green: 0.90, blue: 0.70, alpha: 0.0).cgColor
                ] as CFArray
                if let sunGrad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: sunColors, locations: [0.0, 0.25, 1.0]) {
                    ctx.drawRadialGradient(sunGrad, startCenter: sunCenter, startRadius: 4, endCenter: sunCenter, endRadius: 120, options: [])
                }
            } else if style == .dusk {
                let sunCenter = CGPoint(x: size.width * 0.68, y: size.height * 0.45)
                let glowColors = [
                    UIColor(red: 1.0, green: 0.65, blue: 0.28, alpha: 0.85).cgColor,
                    UIColor(red: 0.95, green: 0.35, blue: 0.20, alpha: 0.0).cgColor
                ] as CFArray
                if let glow = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: glowColors, locations: [0.0, 1.0]) {
                    ctx.drawRadialGradient(glow, startCenter: sunCenter, startRadius: 6, endCenter: sunCenter, endRadius: 150, options: [])
                }
            } else {
                var rng = SeededGenerator(seed: 505)
                for _ in 0..<180 {
                    let x = CGFloat.random(in: 0..<size.width, using: &rng)
                    let y = CGFloat.random(in: 0..<(size.height * 0.42), using: &rng)
                    let r = CGFloat.random(in: 0.8...1.9, using: &rng)
                    ctx.setFillColor(UIColor.white.withAlphaComponent(CGFloat.random(in: 0.25...0.75, using: &rng)).cgColor)
                    ctx.fillEllipse(in: CGRect(x: x, y: y, width: r, height: r))
                }
            }
        }
        guard let cg = image.cgImage else { return nil }
        skyImageCache[style] = cg
        return cg
    }

    static func sky(style: RaceEnvironmentStyle) -> TextureResource? {
        let key = "sky_\(style.rawValue)"
        if let existing = cache[key] { return existing }
        guard let cg = skyCGImage(style: style) else { return nil }
        let tex = try? TextureResource.generate(
            from: cg,
            options: .init(semantic: .color, mipmapsMode: .allocateAndGenerateAll)
        )
        if let tex { cache[key] = tex }
        return tex
    }

    // MARK: - Monaco Procedural Textures

    static func monacoWater(isNight: Bool) -> TextureResource? {
        cached(key: isNight ? "monaco_water_night" : "monaco_water_day", size: CGSize(width: 512, height: 512)) { ctx, rect in
            let base = isNight
                ? UIColor(red: 0.03, green: 0.08, blue: 0.16, alpha: 1.0)
                : UIColor(red: 0.04, green: 0.28, blue: 0.44, alpha: 1.0)
            ctx.setFillColor(base.cgColor)
            ctx.fill(rect)

            var rng = SeededGenerator(seed: isNight ? 901 : 902)
            for _ in 0..<420 {
                let x = CGFloat.random(in: 0..<rect.width, using: &rng)
                let y = CGFloat.random(in: 0..<rect.height, using: &rng)
                let w = CGFloat.random(in: 14...58, using: &rng)
                let h = CGFloat.random(in: 2...5, using: &rng)
                let alpha = CGFloat.random(in: 0.05...0.16, using: &rng)
                let waveColor = isNight
                    ? UIColor(red: 0.18, green: 0.34, blue: 0.54, alpha: alpha)
                    : UIColor(red: 0.22, green: 0.62, blue: 0.78, alpha: alpha)
                ctx.setFillColor(waveColor.cgColor)
                ctx.fill(CGRect(x: x, y: y, width: w, height: h))
            }
        }
    }

    static func quaysideStone() -> TextureResource? {
        cached(key: "monaco_quayside_stone", size: CGSize(width: 256, height: 256)) { ctx, rect in
            ctx.setFillColor(UIColor(red: 0.76, green: 0.73, blue: 0.67, alpha: 1.0).cgColor)
            ctx.fill(rect)
            ctx.setStrokeColor(UIColor(red: 0.62, green: 0.59, blue: 0.54, alpha: 0.45).cgColor)
            ctx.setLineWidth(1.5)
            let step: CGFloat = 32
            for y in stride(from: CGFloat(0), through: rect.height, by: step) {
                ctx.move(to: CGPoint(x: 0, y: y))
                ctx.addLine(to: CGPoint(x: rect.width, y: y))
                let offset: CGFloat = (Int(y / step) % 2 == 0) ? 0 : step * 0.5
                for x in stride(from: offset, through: rect.width, by: step) {
                    ctx.move(to: CGPoint(x: x, y: y))
                    ctx.addLine(to: CGPoint(x: x, y: y + step))
                }
            }
            ctx.strokePath()
        }
    }

    static func monacoFacade(variant: Int, isNight: Bool) -> TextureResource? {
        let v = abs(variant) % 4
        return cached(key: "monaco_facade_\(v)_\(isNight ? "n" : "d")", size: CGSize(width: 256, height: 256)) { ctx, rect in
            let palettes: [UIColor] = [
                UIColor(red: 0.92, green: 0.85, blue: 0.72, alpha: 1.0), // Warm limestone
                UIColor(red: 0.88, green: 0.73, blue: 0.58, alpha: 1.0), // Monaco ochre
                UIColor(red: 0.85, green: 0.63, blue: 0.54, alpha: 1.0), // Terracotta
                UIColor(red: 0.88, green: 0.89, blue: 0.90, alpha: 1.0)  // Modern Riviera cream-grey
            ]
            ctx.setFillColor(palettes[v].cgColor)
            ctx.fill(rect)

            // Horizontal cornice bands
            ctx.setFillColor(UIColor(white: 0.96, alpha: 0.45).cgColor)
            for row in 0..<4 {
                let y = CGFloat(row) * 64
                ctx.fill(CGRect(x: 0, y: y, width: rect.width, height: 5))
            }

            // Windows & shutters
            var rng = SeededGenerator(seed: UInt64(1200 + v * 37 + (isNight ? 99 : 0)))
            let cols = 4
            let rows = 4
            let cellW = rect.width / CGFloat(cols)
            let cellH = rect.height / CGFloat(rows)
            for r in 0..<rows {
                for c in 0..<cols {
                    let wx = CGFloat(c) * cellW + 16
                    let wy = CGFloat(r) * cellH + 14
                    let ww: CGFloat = cellW - 32
                    let wh: CGFloat = cellH - 26

                    // Shutters on Belle Epoque variants
                    if v < 3 {
                        ctx.setFillColor(UIColor(red: 0.24, green: 0.36, blue: 0.32, alpha: 0.85).cgColor)
                        ctx.fill(CGRect(x: wx - 6, y: wy, width: 5, height: wh))
                        ctx.fill(CGRect(x: wx + ww + 1, y: wy, width: 5, height: wh))
                    }

                    let lit = isNight && Int.random(in: 0..<10, using: &rng) < 6
                    let glassColor = lit
                        ? UIColor(red: 1.0, green: 0.86, blue: 0.56, alpha: 1.0)
                        : UIColor(red: 0.14, green: 0.20, blue: 0.28, alpha: 1.0)
                    ctx.setFillColor(glassColor.cgColor)
                    ctx.fill(CGRect(x: wx, y: wy, width: ww, height: wh))

                    // Balcony railing bar
                    ctx.setFillColor(UIColor(red: 0.18, green: 0.19, blue: 0.22, alpha: 0.9).cgColor)
                    ctx.fill(CGRect(x: wx - 4, y: wy + wh - 6, width: ww + 8, height: 4))
                }
            }
        }
    }

    // MARK: - Internal Caching

    private static func cached(
        key: String,
        size: CGSize,
        draw: (CGContext, CGRect) -> Void
    ) -> TextureResource? {
        if let existing = cache[key] {
            return existing
        }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        let img = renderer.image { rctx in
            draw(rctx.cgContext, CGRect(origin: .zero, size: size))
        }
        guard let cg = img.cgImage else { return nil }
        let tex = try? TextureResource.generate(
            from: cg,
            options: .init(semantic: .color, mipmapsMode: .allocateAndGenerateAll)
        )
        if let tex {
            cache[key] = tex
        }
        return tex
    }
}

struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        self.state = seed == 0 ? 0xCAFEBABE : seed
    }

    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state
    }
}
