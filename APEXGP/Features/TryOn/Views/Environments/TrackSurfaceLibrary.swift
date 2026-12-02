//
//  TrackSurfaceLibrary.swift
//  f1
//
//  Procedural textures, cached materials and a merged-mesh accumulator used by
//  the upgraded circuit environment. Everything is generated once per surface
//  type and then shared, keeping draw calls and memory low.
//

import Foundation
import Metal
import RealityKit
import UIKit
import simd

// MARK: - Deterministic Noise

private struct SurfaceRandom {
    private var state: UInt64
    init(seed: UInt64) { state = seed == 0 ? 0x9E3779B97F4A7C15 : seed }
    mutating func unit() -> CGFloat {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat((state >> 33) & 0xFFFF) / 65535.0
    }
}

// MARK: - Surface Kinds

enum ProceduralSurface: String {
    case asphalt
    case kerb
    case gravel
    case grass
    case sand
    case concrete
    case carbon
    case crowd
    case windows
    case chequer
    case tyre
    case water
}

// MARK: - Texture / Material Library

@MainActor
enum TrackSurfaceLibrary {

    private static var textureCache: [String: TextureResource] = [:]
    private static var materialCache: [String: PhysicallyBasedMaterial] = [:]

    // MARK: Public materials

    static func asphalt() -> PhysicallyBasedMaterial {
        material(key: "asphalt", texture: .asphalt,
                 tint: UIColor(red: 0.20, green: 0.21, blue: 0.24, alpha: 1),
                 roughness: 0.78, metallic: 0.02, doubleSided: true)
    }

    static func racingLine() -> PhysicallyBasedMaterial {
        material(key: "racingLine", texture: .asphalt,
                 tint: UIColor(red: 0.115, green: 0.12, blue: 0.14, alpha: 1),
                 roughness: 0.62, metallic: 0.02, doubleSided: true)
    }

    static func brakingMark() -> PhysicallyBasedMaterial {
        material(key: "brakingMark", texture: .asphalt,
                 tint: UIColor(red: 0.075, green: 0.077, blue: 0.085, alpha: 1),
                 roughness: 0.58, metallic: 0.02, doubleSided: true)
    }

    static func paintedLine() -> PhysicallyBasedMaterial {
        material(key: "paintedLine", tint: UIColor(white: 0.93, alpha: 1),
                 roughness: 0.48, metallic: 0.0, doubleSided: true)
    }

    static func kerb() -> PhysicallyBasedMaterial {
        material(key: "kerb", texture: .kerb, tint: .white, roughness: 0.55, metallic: 0.0,
                 doubleSided: true)
    }

    static func ground(for profile: CircuitEnvironmentProfile) -> PhysicallyBasedMaterial {
        let texture: ProceduralSurface
        switch profile.scenery {
        case .desert:   texture = .sand
        case .coastal:  texture = .sand
        case .street, .urban: texture = .grass
        default:        texture = .grass
        }
        return material(key: "ground-\(profile.id)", texture: texture,
                        tint: profile.groundColor, roughness: 0.96, metallic: 0.0,
                        uvScale: 1.0, doubleSided: true)
    }

    static func runoff(for kind: RunoffKind, tint: UIColor) -> PhysicallyBasedMaterial {
        let texture: ProceduralSurface
        switch kind {
        case .gravel:   texture = .gravel
        case .grass:    texture = .grass
        case .sand:     texture = .sand
        case .concrete: texture = .concrete
        case .asphalt:  texture = .asphalt
        }
        return material(key: "runoff-\(kind)-\(tint.hexKey)", texture: texture,
                        tint: tint, roughness: 0.94, metallic: 0.0, doubleSided: true)
    }

    static func gravel(tint: UIColor) -> PhysicallyBasedMaterial {
        material(key: "gravel-\(tint.hexKey)", texture: .gravel, tint: tint,
                 roughness: 0.95, metallic: 0.0, doubleSided: true)
    }

    static func concrete(tint: UIColor) -> PhysicallyBasedMaterial {
        material(key: "concrete-\(tint.hexKey)", texture: .concrete, tint: tint,
                 roughness: 0.86, metallic: 0.0)
    }

    static func carbon() -> PhysicallyBasedMaterial {
        material(key: "carbon", texture: .carbon,
                 tint: UIColor(red: 0.16, green: 0.16, blue: 0.18, alpha: 1),
                 roughness: 0.46, metallic: 0.22)
    }

    static func crowd() -> PhysicallyBasedMaterial {
        material(key: "crowd", texture: .crowd, tint: .white, roughness: 0.9, metallic: 0.0)
    }

    static func building(emissive: Bool) -> PhysicallyBasedMaterial {
        material(key: "building-\(emissive)", texture: .windows,
                 tint: emissive ? UIColor(red: 0.34, green: 0.35, blue: 0.40, alpha: 1)
                                : UIColor(red: 0.52, green: 0.53, blue: 0.56, alpha: 1),
                 roughness: 0.68, metallic: 0.05,
                 emissiveTexture: emissive ? .windows : nil,
                 emissiveTint: emissive ? UIColor(red: 1.0, green: 0.72, blue: 0.40, alpha: 1) : nil)
    }

    static func treeCanopy(tint: UIColor) -> PhysicallyBasedMaterial {
        material(key: "canopy-\(tint.hexKey)", texture: .grass, tint: tint,
                 roughness: 0.92, metallic: 0.0)
    }

    static func treeTrunk(tint: UIColor) -> PhysicallyBasedMaterial {
        material(key: "trunk-\(tint.hexKey)", texture: .concrete, tint: tint,
                 roughness: 0.95, metallic: 0.0)
    }

    static func barrier(_ style: BarrierStyle, accent: UIColor) -> PhysicallyBasedMaterial {
        switch style {
        case .armco:
            return material(key: "barrier-metal", texture: .concrete,
                            tint: UIColor(red: 0.55, green: 0.57, blue: 0.62, alpha: 1),
                            roughness: 0.34, metallic: 0.78)
        case .tecpro:
            return material(key: "barrier-tecpro-\(accent.hexKey)", texture: .concrete,
                            tint: accent, roughness: 0.66, metallic: 0.05)
        case .concrete:
            return concrete(tint: UIColor(red: 0.62, green: 0.62, blue: 0.64, alpha: 1))
        }
    }

    static func accent(tint: UIColor) -> PhysicallyBasedMaterial {
        material(key: "accent-\(tint.hexKey)", tint: tint,
                 roughness: 0.42, metallic: 0.18)
    }

    static func lampEmissive(tint: UIColor = UIColor(red: 1.0, green: 0.95, blue: 0.82, alpha: 1)) -> PhysicallyBasedMaterial {
        var mat = PhysicallyBasedMaterial()
        mat.baseColor = .init(tint: tint)
        mat.emissiveColor = .init(color: tint)
        mat.emissiveIntensity = 3.2
        mat.roughness = 0.3
        return mat
    }

    static func startLight() -> PhysicallyBasedMaterial {
        var mat = PhysicallyBasedMaterial()
        mat.baseColor = .init(tint: UIColor(red: 0.42, green: 0.02, blue: 0.03, alpha: 1))
        mat.emissiveColor = .init(color: UIColor(red: 1.0, green: 0.05, blue: 0.07, alpha: 1))
        mat.emissiveIntensity = 4.0
        mat.roughness = 0.35
        return mat
    }

    static func pitCrewSuit(tint: UIColor) -> PhysicallyBasedMaterial {
        material(key: "crew-\(tint.hexKey)", texture: .carbon, tint: tint,
                 roughness: 0.7, metallic: 0.05)
    }

    static func water(tint: UIColor, isNight: Bool = false) -> PhysicallyBasedMaterial {
        let key = "water-\(tint.hexKey)-\(isNight)"
        if let cached = materialCache[key] { return cached }
        var mat = material(
            key: key,
            texture: .water,
            tint: tint,
            roughness: isNight ? 0.16 : 0.12,
            metallic: 0.18,
            uvScale: 1.0,
            doubleSided: false
        )
        mat.clearcoat = .init(floatLiteral: 0.85)
        mat.clearcoatRoughness = .init(floatLiteral: 0.08)
        materialCache[key] = mat
        return mat
    }

    static func yachtHull() -> PhysicallyBasedMaterial {
        var mat = material(key: "yachtHull", tint: UIColor(white: 0.96, alpha: 1),
                           roughness: 0.22, metallic: 0.08)
        mat.clearcoat = .init(floatLiteral: 0.85)
        mat.clearcoatRoughness = .init(floatLiteral: 0.10)
        return mat
    }

    static func yachtDeck() -> PhysicallyBasedMaterial {
        material(key: "yachtDeck", texture: .sand,
                 tint: UIColor(red: 0.68, green: 0.50, blue: 0.32, alpha: 1),
                 roughness: 0.76, metallic: 0.0)
    }

    static func tintedGlass(emissive: Bool = false, tint: UIColor = UIColor(red: 0.14, green: 0.22, blue: 0.30, alpha: 1)) -> PhysicallyBasedMaterial {
        material(key: "glass-\(tint.hexKey)-\(emissive)",
                 tint: tint,
                 roughness: 0.10,
                 metallic: 0.65,
                 emissiveTexture: emissive ? .windows : nil,
                 emissiveTint: emissive ? UIColor(red: 1.0, green: 0.82, blue: 0.52, alpha: 1) : nil,
                 emissiveIntensity: emissive ? 0.9 : 0)
    }

    static func facade(tint: UIColor, emissive: Bool = false) -> PhysicallyBasedMaterial {
        material(key: "facade-\(tint.hexKey)-\(emissive)",
                 texture: .windows,
                 tint: tint,
                 roughness: 0.72,
                 metallic: 0.04,
                 emissiveTexture: emissive ? .windows : nil,
                 emissiveTint: emissive ? UIColor(red: 1.0, green: 0.76, blue: 0.44, alpha: 1) : nil,
                 emissiveIntensity: emissive ? 0.75 : 0)
    }

    static func tyreTread() -> PhysicallyBasedMaterial {
        material(key: "tyreTread", texture: .tyre,
                 tint: UIColor(red: 0.20, green: 0.20, blue: 0.21, alpha: 1),
                 roughness: 0.9, metallic: 0.0)
    }

    static func rim() -> PhysicallyBasedMaterial {
        material(key: "rim", tint: UIColor(white: 0.66, alpha: 1),
                 roughness: 0.24, metallic: 0.9)
    }

    static func contactShadow() -> UnlitMaterial {
        let key = "contactShadowTex"
        let tex: TextureResource?
        if let cached = textureCache[key] {
            tex = cached
        } else {
            let size = CGSize(width: 128, height: 128)
            let img = UIGraphicsImageRenderer(size: size).image { ctx in
                let cg = ctx.cgContext
                cg.clear(CGRect(origin: .zero, size: size))
                let colors = [
                    UIColor.black.withAlphaComponent(0.55).cgColor,
                    UIColor.black.withAlphaComponent(0.28).cgColor,
                    UIColor.black.withAlphaComponent(0.0).cgColor
                ] as CFArray
                if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.55, 1.0]) {
                    let center = CGPoint(x: 64, y: 64)
                    cg.drawRadialGradient(grad, startCenter: center, startRadius: 8, endCenter: center, endRadius: 62, options: [])
                }
            }
            if let cgImg = img.cgImage,
               let generated = try? TextureResource(image: cgImg, withName: key, options: .init(semantic: .color)) {
                textureCache[key] = generated
                tex = generated
            } else {
                tex = nil
            }
        }
        var mat = UnlitMaterial()
        if let tex {
            mat.color = .init(tint: .white, texture: .init(tex))
        } else {
            mat.color = .init(tint: UIColor.black.withAlphaComponent(0.35))
        }
        mat.blending = .transparent(opacity: .init(floatLiteral: 1.0))
        return mat
    }

    // MARK: Generic builder

    static func material(
        key: String,
        texture: ProceduralSurface? = nil,
        tint: UIColor,
        roughness: Float,
        metallic: Float,
        emissiveTexture: ProceduralSurface? = nil,
        emissiveTint: UIColor? = nil,
        emissiveIntensity: Float = 1.6,
        uvScale: Float = 1.0,
        doubleSided: Bool = false
    ) -> PhysicallyBasedMaterial {
        let cacheKey = "\(key)-\(texture?.rawValue ?? "flat")-\(roughness)-\(metallic)-\(uvScale)-\(doubleSided)"
        if let cached = materialCache[cacheKey] { return cached }

        var mat = PhysicallyBasedMaterial()
        mat.faceCulling = doubleSided ? .none : .back
        if let texture, let resource = textureResource(texture) {
            var base = PhysicallyBasedMaterial.Texture(resource)
            applyRepeatSampler(&base, scale: uvScale)
            mat.baseColor = .init(tint: tint, texture: base)
        } else {
            mat.baseColor = .init(tint: tint)
        }
        mat.roughness = .init(floatLiteral: roughness)
        mat.metallic = .init(floatLiteral: metallic)

        if let emissiveTexture, let resource = textureResource(emissiveTexture) {
            var emissive = PhysicallyBasedMaterial.Texture(resource)
            applyRepeatSampler(&emissive, scale: 1.0)
            mat.emissiveColor = .init(color: emissiveTint ?? .white, texture: emissive)
            mat.emissiveIntensity = emissiveIntensity
        }

        materialCache[cacheKey] = mat
        return mat
    }

    private static func applyRepeatSampler(_ texture: inout PhysicallyBasedMaterial.Texture, scale: Float) {
        _ = scale
        texture.sampler.modify { descriptor in
            descriptor.sAddressMode = .repeat
            descriptor.tAddressMode = .repeat
            descriptor.magFilter = .linear
            descriptor.minFilter = .linear
            descriptor.mipFilter = .linear
        }
    }

    // MARK: Procedural textures

    private static func textureResource(_ surface: ProceduralSurface) -> TextureResource? {
        if let cached = textureCache[surface.rawValue] { return cached }

        let image: UIImage
        switch surface {
        case .asphalt:  image = makeNoiseTexture(size: 256, base: 0.86, grain: 0.20, streak: true, seed: 0xA5)
        case .kerb:     image = makeKerbTexture()
        case .gravel:   image = makeNoiseTexture(size: 224, base: 0.88, grain: 0.26, streak: false, seed: 0x51)
        case .grass:    image = makeNoiseTexture(size: 224, base: 0.86, grain: 0.30, streak: true, seed: 0xB2)
        case .sand:     image = makeNoiseTexture(size: 224, base: 0.91, grain: 0.16, streak: true, seed: 0xD3)
        case .concrete: image = makeNoiseTexture(size: 256, base: 0.88, grain: 0.13, streak: false, seed: 0x77)
        case .carbon:   image = makeWeaveTexture()
        case .crowd:    image = makeCrowdTexture()
        case .windows:  image = makeWindowsTexture()
        case .chequer:  image = makeChequerTexture()
        case .tyre:     image = makeTyreTexture()
        case .water:    image = makeWaterTexture()
        }

        guard let cgImage = image.cgImage else { return nil }
        guard let resource = try? TextureResource(
            image: cgImage,
            withName: "apex-surface-\(surface.rawValue)",
            options: .init(semantic: .color, mipmapsMode: .allocateAndGenerateAll)
        ) else { return nil }
        textureCache[surface.rawValue] = resource
        return resource
    }

    private static func makeWaterTexture() -> UIImage {
        let size = 256
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size))
        return renderer.image { context in
            let cg = context.cgContext
            cg.setFillColor(UIColor(white: 0.86, alpha: 1).cgColor)
            cg.fill(CGRect(x: 0, y: 0, width: size, height: size))

            var rng = SurfaceRandom(seed: 0x7A21)
            for _ in 0..<240 {
                let x = rng.unit() * CGFloat(size)
                let y = rng.unit() * CGFloat(size)
                let w = 14 + rng.unit() * 44
                let h = 2 + rng.unit() * 4
                let bright = 0.72 + rng.unit() * 0.26
                cg.setFillColor(UIColor(white: bright, alpha: 0.22).cgColor)
                cg.fillEllipse(in: CGRect(x: x, y: y, width: w, height: h))
            }
            for _ in 0..<45 {
                let x = rng.unit() * CGFloat(size)
                let y = rng.unit() * CGFloat(size)
                let r = 18 + rng.unit() * 46
                let shade = 0.76 + rng.unit() * 0.18
                cg.setFillColor(UIColor(white: shade, alpha: 0.12).cgColor)
                cg.fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 1.1))
            }
        }
    }

    private static func makeNoiseTexture(size: Int, base: CGFloat, grain: CGFloat, streak: Bool, seed: UInt64) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size))
        return renderer.image { context in
            let cg = context.cgContext
            let s = CGFloat(size)
            cg.setFillColor(UIColor(white: base, alpha: 1).cgColor)
            cg.fill(CGRect(x: 0, y: 0, width: s, height: s))

            var rng = SurfaceRandom(seed: seed)
            // Aggregate / organic grain.
            let marks = size * 16
            for _ in 0..<marks {
                let x = rng.unit() * s
                let y = rng.unit() * s
                let radius = max(0.4, rng.unit() * 1.9)
                let bright = base + (rng.unit() - 0.5) * grain
                cg.setFillColor(UIColor(white: bright, alpha: 0.34).cgColor)
                cg.fillEllipse(in: CGRect(x: x, y: y, width: radius, height: radius))
            }
            // Directional wear streaks.
            if streak {
                for _ in 0..<size / 2 {
                    let x = rng.unit() * s
                    let y = rng.unit() * s
                    let len = 10 + rng.unit() * 46
                    cg.setStrokeColor(UIColor(white: base + (rng.unit() - 0.5) * grain, alpha: 0.10).cgColor)
                    cg.setLineWidth(max(0.5, rng.unit() * 1.6))
                    cg.move(to: CGPoint(x: x, y: y))
                    cg.addLine(to: CGPoint(x: x + len, y: y + (rng.unit() - 0.5) * 2))
                    cg.strokePath()
                }
            }
            // Broad tonal patches keep tiling from looking uniform.
            for _ in 0..<8 {
                let x = rng.unit() * s
                let y = rng.unit() * s
                let r = 24 + rng.unit() * 70
                cg.setFillColor(UIColor(white: base + (rng.unit() - 0.5) * grain * 0.55, alpha: 0.10).cgColor)
                cg.fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
            }
        }
    }

    private static func makeKerbTexture() -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 128, height: 256))
        return renderer.image { context in
            let cg = context.cgContext
            var rng = SurfaceRandom(seed: 0x2C)
            // Eight alternating bands along the driving direction.
            let bands = 8
            let h = 256 / CGFloat(bands)
            for i in 0..<bands {
                let red = i % 2 == 0
                cg.setFillColor((red
                    ? UIColor(red: 0.86, green: 0.07, blue: 0.10, alpha: 1)
                    : UIColor(red: 0.94, green: 0.94, blue: 0.92, alpha: 1)).cgColor)
                cg.fill(CGRect(x: 0, y: CGFloat(i) * h, width: 128, height: h))
                cg.setFillColor(UIColor(white: 0, alpha: 0.10).cgColor)
                cg.fill(CGRect(x: 0, y: CGFloat(i) * h, width: 128, height: 2))
            }
            // Scuffs and rubber pickup.
            for _ in 0..<260 {
                let x = rng.unit() * 128
                let y = rng.unit() * 256
                cg.setFillColor(UIColor(white: 0.1, alpha: 0.05 + rng.unit() * 0.12).cgColor)
                cg.fillEllipse(in: CGRect(x: x, y: y, width: 1 + rng.unit() * 5, height: 1 + rng.unit() * 3))
            }
        }
    }

    private static func makeWeaveTexture() -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 128, height: 128))
        return renderer.image { context in
            let cg = context.cgContext
            cg.setFillColor(UIColor(white: 0.16, alpha: 1).cgColor)
            cg.fill(CGRect(x: 0, y: 0, width: 128, height: 128))
            for y in stride(from: 0, to: 128, by: 8) {
                for x in stride(from: 0, to: 128, by: 8) {
                    let light = ((x / 8) + (y / 8)) % 2 == 0
                    cg.setFillColor(UIColor(white: light ? 0.28 : 0.11, alpha: 1).cgColor)
                    cg.fill(CGRect(x: CGFloat(x), y: CGFloat(y), width: 8, height: 8))
                    cg.setFillColor(UIColor(white: light ? 0.36 : 0.16, alpha: 1).cgColor)
                    cg.fill(CGRect(x: CGFloat(x) + 1, y: CGFloat(y) + 1, width: 6, height: 2))
                }
            }
        }
    }

    private static func makeCrowdTexture() -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 256, height: 128))
        return renderer.image { context in
            let cg = context.cgContext
            cg.setFillColor(UIColor(red: 0.10, green: 0.10, blue: 0.12, alpha: 1).cgColor)
            cg.fill(CGRect(x: 0, y: 0, width: 256, height: 128))
            let palette: [UIColor] = [
                .white, UIColor(red: 0.92, green: 0.16, blue: 0.18, alpha: 1),
                UIColor(red: 1.0, green: 0.76, blue: 0.16, alpha: 1),
                UIColor(red: 0.16, green: 0.42, blue: 0.86, alpha: 1),
                UIColor(red: 0.20, green: 0.68, blue: 0.54, alpha: 1),
                UIColor(red: 0.92, green: 0.48, blue: 0.18, alpha: 1)
            ]
            var rng = SurfaceRandom(seed: 0xCC)
            for _ in 0..<1_500 {
                let x = rng.unit() * 256
                let y = rng.unit() * 128
                cg.setFillColor(palette[Int(rng.unit() * CGFloat(palette.count)) % palette.count].withAlphaComponent(0.68).cgColor)
                cg.fillEllipse(in: CGRect(x: x, y: y, width: 2.2, height: 2.8))
            }
        }
    }

    private static func makeWindowsTexture() -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 128, height: 256))
        return renderer.image { context in
            let cg = context.cgContext
            cg.setFillColor(UIColor(white: 0.64, alpha: 1).cgColor)
            cg.fill(CGRect(x: 0, y: 0, width: 128, height: 256))
            var rng = SurfaceRandom(seed: 0xE1)
            let cellW: CGFloat = 8
            let cellH: CGFloat = 10
            for y in stride(from: 0, to: 256, by: Int(cellH)) {
                for x in stride(from: 0, to: 128, by: Int(cellW)) {
                    let lit = rng.unit() > 0.38
                    let shade = lit ? 0.82 + rng.unit() * 0.18 : 0.22 + rng.unit() * 0.18
                    let warm = rng.unit() > 0.35
                    let color = warm
                        ? UIColor(red: shade, green: shade * 0.86, blue: shade * 0.58, alpha: 1)
                        : UIColor(red: shade * 0.72, green: shade * 0.84, blue: shade, alpha: 1)
                    cg.setFillColor(color.cgColor)
                    cg.fill(CGRect(x: CGFloat(x) + 1.5, y: CGFloat(y) + 2, width: cellW - 3, height: cellH - 4))
                }
            }
        }
    }

    private static func makeChequerTexture() -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 512, height: 128))
        return renderer.image { context in
            let cg = context.cgContext
            let cols = 8
            let rows = 2
            let w = 512 / CGFloat(cols)
            let h = 128 / CGFloat(rows)
            for row in 0..<rows {
                for col in 0..<cols {
                    let white = (row + col) % 2 == 0
                    cg.setFillColor((white ? UIColor.white : UIColor(white: 0.05, alpha: 1)).cgColor)
                    cg.fill(CGRect(x: CGFloat(col) * w, y: CGFloat(row) * h, width: w, height: h))
                }
            }
        }
    }

    private static func makeTyreTexture() -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 256, height: 64))
        return renderer.image { context in
            let cg = context.cgContext
            cg.setFillColor(UIColor(white: 0.78, alpha: 1).cgColor)
            cg.fill(CGRect(x: 0, y: 0, width: 256, height: 64))
            for x in stride(from: 0, to: 256, by: 16) {
                cg.setFillColor(UIColor(white: 0.16, alpha: 1).cgColor)
                cg.fill(CGRect(x: CGFloat(x), y: 0, width: 4, height: 64))
            }
            for y in stride(from: 8, to: 64, by: 22) {
                cg.setFillColor(UIColor(white: 0.20, alpha: 0.75).cgColor)
                cg.fill(CGRect(x: 0, y: CGFloat(y), width: 256, height: 2))
            }
        }
    }
}

// MARK: - UIColor cache key

extension UIColor {
    var hexKey: String {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard getRed(&r, green: &g, blue: &b, alpha: &a) else { return "color" }
        return String(format: "%02X%02X%02X", Int(r * 255), Int(g * 255), Int(b * 255))
    }
}

// MARK: - Merged Mesh Accumulator

/// Collects simple procedural primitives in world space so a whole scenery
/// category (all trees, all barriers, all grandstand steps, ...) becomes one
/// mesh and one draw call.
struct MeshAccumulator {
    private(set) var positions: [SIMD3<Float>] = []
    private(set) var normals: [SIMD3<Float>] = []
    private(set) var uvs: [SIMD2<Float>] = []
    private(set) var triangles: [UInt32] = []

    var isEmpty: Bool { positions.isEmpty }

    mutating func addQuad(
        _ a: SIMD3<Float>, _ b: SIMD3<Float>, _ c: SIMD3<Float>, _ d: SIMD3<Float>,
        normal: SIMD3<Float>,
        uvA: SIMD2<Float> = .zero, uvB: SIMD2<Float> = .init(1, 0),
        uvC: SIMD2<Float> = .init(1, 1), uvD: SIMD2<Float> = .init(0, 1)
    ) {
        let base = UInt32(positions.count)
        positions.append(contentsOf: [a, b, c, d])
        normals.append(contentsOf: [normal, normal, normal, normal])
        uvs.append(contentsOf: [uvA, uvB, uvC, uvD])
        triangles.append(contentsOf: [base, base + 1, base + 2, base, base + 2, base + 3])
    }

    mutating func addBox(center: SIMD3<Float>, size: SIMD3<Float>, yaw: Float = 0) {
        let orientation = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))
        addBox(center: center, size: size, orientation: orientation)
    }

    mutating func addBox(center: SIMD3<Float>, size: SIMD3<Float>, orientation: simd_quatf) {
        let hx = size.x * 0.5, hy = size.y * 0.5, hz = size.z * 0.5
        func p(_ x: Float, _ y: Float, _ z: Float) -> SIMD3<Float> {
            center + orientation.act(SIMD3<Float>(x, y, z))
        }
        let p000 = p(-hx, -hy, -hz)
        let p100 = p( hx, -hy, -hz)
        let p110 = p( hx,  hy, -hz)
        let p010 = p(-hx,  hy, -hz)
        let p001 = p(-hx, -hy,  hz)
        let p101 = p( hx, -hy,  hz)
        let p111 = p( hx,  hy,  hz)
        let p011 = p(-hx,  hy,  hz)

        func n(_ v: SIMD3<Float>) -> SIMD3<Float> { orientation.act(v) }
        addQuad(p001, p101, p111, p011, normal: n(SIMD3<Float>(0, 0, 1)))
        addQuad(p100, p000, p010, p110, normal: n(SIMD3<Float>(0, 0, -1)))
        addQuad(p101, p100, p110, p111, normal: n(SIMD3<Float>(1, 0, 0)))
        addQuad(p000, p001, p011, p010, normal: n(SIMD3<Float>(-1, 0, 0)))
        addQuad(p011, p111, p110, p010, normal: n(SIMD3<Float>(0, 1, 0)))
        addQuad(p000, p100, p101, p001, normal: n(SIMD3<Float>(0, -1, 0)))
    }

    /// Cylinder whose axis is world Y (poles, trunks, pillars).
    mutating func addCylinderY(center: SIMD3<Float>, radius: Float, height: Float, sides: Int = 8) {
        let n = max(3, sides)
        let half = height * 0.5
        let base = UInt32(positions.count)
        for i in 0..<n {
            let a = Float(i) / Float(n) * .pi * 2
            let x = cos(a) * radius
            let z = sin(a) * radius
            positions.append(center + SIMD3<Float>(x, -half, z))
            positions.append(center + SIMD3<Float>(x,  half, z))
            let normal = SIMD3<Float>(cos(a), 0, sin(a))
            normals.append(normal)
            normals.append(normal)
            let u = Float(i) / Float(n)
            uvs.append(SIMD2<Float>(u, 0))
            uvs.append(SIMD2<Float>(u, 1))
        }
        for i in 0..<n {
            let i0 = UInt32(i * 2)
            let i1 = UInt32(i * 2 + 1)
            let j0 = UInt32(((i + 1) % n) * 2)
            let j1 = UInt32(((i + 1) % n) * 2 + 1)
            triangles.append(contentsOf: [i0, i1, j0, i1, j1, j0])
        }
        // Caps.
        for cap in 0..<2 {
            let y = cap == 0 ? -half : half
            let normal = SIMD3<Float>(0, cap == 0 ? -1 : 1, 0)
            let capBase = UInt32(positions.count)
            positions.append(center + SIMD3<Float>(0, y, 0))
            normals.append(normal)
            uvs.append(SIMD2<Float>(0.5, 0.5))
            for i in 0..<n {
                let a = Float(i) / Float(n) * .pi * 2
                positions.append(center + SIMD3<Float>(cos(a) * radius, y, sin(a) * radius))
                normals.append(normal)
                uvs.append(SIMD2<Float>(0.5 + cos(a) * 0.5, 0.5 + sin(a) * 0.5))
            }
            for i in 0..<n {
                let a = capBase + 1 + UInt32(i)
                let b = capBase + 1 + UInt32((i + 1) % n)
                if cap == 0 {
                    triangles.append(contentsOf: [capBase, a, b])
                } else {
                    triangles.append(contentsOf: [capBase, b, a])
                }
            }
        }
        _ = base
    }

    /// Cylinder whose axis is world X (wheels, brake discs, axles).
    mutating func addCylinderX(center: SIMD3<Float>, radius: Float, length: Float, sides: Int = 18) {
        let n = max(3, sides)
        let half = length * 0.5
        for i in 0..<n {
            let a = Float(i) / Float(n) * .pi * 2
            let y = cos(a) * radius
            let z = sin(a) * radius
            positions.append(center + SIMD3<Float>(-half, y, z))
            positions.append(center + SIMD3<Float>( half, y, z))
            let normal = SIMD3<Float>(0, cos(a), sin(a))
            normals.append(normal)
            normals.append(normal)
            let u = Float(i) / Float(n)
            uvs.append(SIMD2<Float>(0, u))
            uvs.append(SIMD2<Float>(1, u))
        }
        for i in 0..<n {
            let i0 = UInt32(i * 2)
            let i1 = UInt32(i * 2 + 1)
            let j0 = UInt32(((i + 1) % n) * 2)
            let j1 = UInt32(((i + 1) % n) * 2 + 1)
            triangles.append(contentsOf: [i0, j0, i1, i1, j0, j1])
        }
        // Side caps.
        for cap in 0..<2 {
            let x = cap == 0 ? -half : half
            let normal = SIMD3<Float>(cap == 0 ? -1 : 1, 0, 0)
            let capBase = UInt32(positions.count)
            positions.append(center + SIMD3<Float>(x, 0, 0))
            normals.append(normal)
            uvs.append(SIMD2<Float>(0.5, 0.5))
            for i in 0..<n {
                let a = Float(i) / Float(n) * .pi * 2
                positions.append(center + SIMD3<Float>(x, cos(a) * radius, sin(a) * radius))
                normals.append(normal)
                uvs.append(SIMD2<Float>(0.5 + cos(a) * 0.5, 0.5 + sin(a) * 0.5))
            }
            for i in 0..<n {
                let a = capBase + 1 + UInt32(i)
                let b = capBase + 1 + UInt32((i + 1) % n)
                if cap == 0 {
                    triangles.append(contentsOf: [capBase, b, a])
                } else {
                    triangles.append(contentsOf: [capBase, a, b])
                }
            }
        }
    }

    /// Open tube whose axis is world X (no caps), for shoulder stripes.
    mutating func addTubeX(center: SIMD3<Float>, radius: Float, length: Float, sides: Int = 18) {
        let n = max(3, sides)
        let half = length * 0.5
        for i in 0..<n {
            let a = Float(i) / Float(n) * .pi * 2
            let y = cos(a) * radius
            let z = sin(a) * radius
            positions.append(center + SIMD3<Float>(-half, y, z))
            positions.append(center + SIMD3<Float>( half, y, z))
            let normal = SIMD3<Float>(0, cos(a), sin(a))
            normals.append(normal)
            normals.append(normal)
            let u = Float(i) / Float(n)
            uvs.append(SIMD2<Float>(0, u))
            uvs.append(SIMD2<Float>(1, u))
        }
        for i in 0..<n {
            let i0 = UInt32(i * 2)
            let i1 = UInt32(i * 2 + 1)
            let j0 = UInt32(((i + 1) % n) * 2)
            let j1 = UInt32(((i + 1) % n) * 2 + 1)
            triangles.append(contentsOf: [i0, j0, i1, i1, j0, j1])
        }
    }

    /// Flat annulus facing ±X, used for tyre sidewall compound bands.
    mutating func addRingX(
        center: SIMD3<Float>,
        innerRadius: Float,
        outerRadius: Float,
        sides: Int = 22,
        facing: Float = 1
    ) {
        let n = max(3, sides)
        let normal = SIMD3<Float>(facing >= 0 ? 1 : -1, 0, 0)
        let inner = max(0, min(innerRadius, outerRadius))
        let outer = max(inner, outerRadius)
        for i in 0..<n {
            let a0 = Float(i) / Float(n) * .pi * 2
            let a1 = Float(i + 1) / Float(n) * .pi * 2
            let c0 = SIMD3<Float>(0, cos(a0), sin(a0))
            let c1 = SIMD3<Float>(0, cos(a1), sin(a1))
            let p0i = center + c0 * inner
            let p0o = center + c0 * outer
            let p1i = center + c1 * inner
            let p1o = center + c1 * outer
            addQuad(p0i, p0o, p1o, p1i, normal: normal,
                    uvA: SIMD2<Float>(0, 0), uvB: SIMD2<Float>(1, 0),
                    uvC: SIMD2<Float>(1, 1), uvD: SIMD2<Float>(0, 1))
        }
    }

    /// Cone with its axis along Y, apex at +Y.
    mutating func addCone(center: SIMD3<Float>, radius: Float, height: Float, sides: Int = 8, yaw: Float = 0) {
        let n = max(3, sides)
        let half = height * 0.5
        let orientation = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))
        let apex = center + SIMD3<Float>(0, half, 0)
        for i in 0..<n {
            let a0 = Float(i) / Float(n) * .pi * 2
            let a1 = Float(i + 1) / Float(n) * .pi * 2
            let p0 = center + orientation.act(SIMD3<Float>(cos(a0) * radius, -half, sin(a0) * radius))
            let p1 = center + orientation.act(SIMD3<Float>(cos(a1) * radius, -half, sin(a1) * radius))
            let mid = (a0 + a1) * 0.5
            let normal = simd_normalize(orientation.act(SIMD3<Float>(cos(mid), 0.4, sin(mid))))
            let base = UInt32(positions.count)
            positions.append(contentsOf: [p0, p1, apex])
            normals.append(contentsOf: [normal, normal, normal])
            uvs.append(contentsOf: [SIMD2<Float>(0, 0), SIMD2<Float>(1, 0), SIMD2<Float>(0.5, 1)])
            triangles.append(contentsOf: [base, base + 2, base + 1])
        }
        // Base disc.
        let baseIndex = UInt32(positions.count)
        positions.append(center)
        normals.append(SIMD3<Float>(0, -1, 0))
        uvs.append(SIMD2<Float>(0.5, 0.5))
        for i in 0..<n {
            let a = Float(i) / Float(n) * .pi * 2
            positions.append(center + orientation.act(SIMD3<Float>(cos(a) * radius, -half, sin(a) * radius)))
            normals.append(SIMD3<Float>(0, -1, 0))
            uvs.append(SIMD2<Float>(0.5 + cos(a) * 0.5, 0.5 + sin(a) * 0.5))
        }
        for i in 0..<n {
            let a = baseIndex + 1 + UInt32(i)
            let b = baseIndex + 1 + UInt32((i + 1) % n)
            triangles.append(contentsOf: [baseIndex, a, b])
        }
    }

    /// Lofted/tapered rectangular stations along Z, producing smooth curved bodywork (nose cones, sidepods, engine covers).
    mutating func addLoftedStations(_ stations: [(center: SIMD3<Float>, width: Float, height: Float)]) {
        guard stations.count >= 2 else { return }
        func ring(_ st: (center: SIMD3<Float>, width: Float, height: Float)) -> [SIMD3<Float>] {
            let hx = st.width * 0.5
            let hy = st.height * 0.5
            return [
                st.center + SIMD3<Float>(-hx, -hy, 0),
                st.center + SIMD3<Float>( hx, -hy, 0),
                st.center + SIMD3<Float>( hx,  hy, 0),
                st.center + SIMD3<Float>(-hx,  hy, 0)
            ]
        }

        // Front & back end caps
        let first = ring(stations[0])
        addQuad(first[0], first[1], first[2], first[3], normal: SIMD3<Float>(0, 0, -1))
        let last = ring(stations[stations.count - 1])
        addQuad(last[1], last[0], last[3], last[2], normal: SIMD3<Float>(0, 0, 1))

        for i in 0..<(stations.count - 1) {
            let r0 = ring(stations[i])
            let r1 = ring(stations[i + 1])
            // Bottom
            addQuad(r0[0], r1[0], r1[1], r0[1], normal: simd_normalize(simd_cross(r1[0] - r0[0], r0[1] - r0[0])))
            // Right
            addQuad(r0[1], r1[1], r1[2], r0[2], normal: simd_normalize(simd_cross(r1[1] - r0[1], r0[2] - r0[1])))
            // Top
            addQuad(r0[2], r1[2], r1[3], r0[3], normal: simd_normalize(simd_cross(r1[2] - r0[2], r0[3] - r0[2])))
            // Left
            addQuad(r0[3], r1[3], r1[0], r0[0], normal: simd_normalize(simd_cross(r1[3] - r0[3], r0[0] - r0[3])))
        }
    }

    /// Ground quad with tiling UVs.
    mutating func addGround(center: SIMD3<Float>, size: Float, uvRepeat: Float) {
        let h = size * 0.5
        addQuad(
            center + SIMD3<Float>(-h, 0, -h),
            center + SIMD3<Float>(-h, 0,  h),
            center + SIMD3<Float>( h, 0,  h),
            center + SIMD3<Float>( h, 0, -h),
            normal: SIMD3<Float>(0, 1, 0),
            uvA: SIMD2<Float>(0, 0), uvB: SIMD2<Float>(0, uvRepeat),
            uvC: SIMD2<Float>(uvRepeat, uvRepeat), uvD: SIMD2<Float>(uvRepeat, 0)
        )
    }

    func mesh(named name: String) -> MeshResource? {
        guard !positions.isEmpty else { return nil }
        var descriptor = MeshDescriptor(name: name)
        descriptor.positions = MeshBuffer(positions)
        descriptor.normals = MeshBuffer(normals)
        descriptor.textureCoordinates = MeshBuffer(uvs)
        descriptor.primitives = .triangles(triangles)
        return try? MeshResource.generate(from: [descriptor])
    }

    func makeEntity(named name: String, material: PhysicallyBasedMaterial) -> ModelEntity? {
        guard let mesh = mesh(named: name) else { return nil }
        return ModelEntity(mesh: mesh, materials: [material])
    }
}
