<<<<<<< HEAD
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
    case rain
    case dusk
    case night

    var skyName: String {
        switch self {
        case .day: "RaceDay"
        case .rain: "RaceRain"
        case .dusk: "RaceDusk"
        case .night: "RaceNight"
        }
    }

    // The centre longitude of the bundled panoramas points along world -Z.
    var solarElevation: Float? {
        switch self {
        case .day: 47.87
        case .rain: nil
        case .dusk: 8.6
        case .night: nil
        }
    }

    var solarDirection: SIMD3<Float>? {
        guard let elevation = solarElevation else { return nil }
        let radians = elevation * .pi / 180
        return SIMD3(0, sin(radians), -cos(radians))
    }

    var fillIntensity: Float {
        switch self {
        case .day: 480
        case .rain: 520
        case .dusk: 420
        case .night: 760
        }
    }

    var rimIntensity: Float {
        switch self {
        case .day: 420
        case .rain: 340
        case .dusk: 380
        case .night: 820
        }
    }

    init(weather: String) {
        let lower = weather.lowercased()
        if lower.contains("night") {
            self = .night
        } else if lower.contains("rain") || lower.contains("wet") || lower.contains("storm") {
            self = .rain
        } else if lower.contains("twilight") || lower.contains("dusk") || lower.contains("sunset") {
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
    private static var missingResources: Set<String> = []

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
        doubleSided: Bool = false,
        normalTexture: TextureResource? = nil,
        roughnessTexture: TextureResource? = nil
    ) -> PhysicallyBasedMaterial {
        var mat = PhysicallyBasedMaterial()
        let sampler = repeatUV ? repeatSampler : clampSampler
        if let texture {
            let texParam = MaterialParameters.Texture(texture, sampler: sampler)
            mat.baseColor = .init(tint: color, texture: texParam)
        } else {
            mat.baseColor = .init(tint: color)
        }
        mat.roughness = .init(floatLiteral: roughness)
        if let roughnessTexture {
            mat.roughness = .init(texture: .init(roughnessTexture, sampler: sampler))
        }
        if let normalTexture {
            mat.normal = .init(texture: .init(normalTexture, sampler: sampler))
        }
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
        mat.roughness = .init(floatLiteral: 0.25)
        mat.clearcoat = .init(scale: 1.0)
        mat.clearcoatRoughness = .init(floatLiteral: 0.11)
        return mat
    }

    static func roadMaterial(
        tint: UIColor = UIColor(red: 0.76, green: 0.88, blue: 1, alpha: 1),
        wet: Bool = false
    ) -> PhysicallyBasedMaterial {
        if wet {
            var mat = pbr(
                color: UIColor(red: 0.42, green: 0.44, blue: 0.48, alpha: 1),
                texture: asphalt(),
                roughness: 0.16,
                metallic: 0.08,
                doubleSided: true,
                normalTexture: bundledTexture("AsphaltNormal", ext: "png", semantic: .normal)
            )
            mat.clearcoat = .init(floatLiteral: 0.85)
            mat.clearcoatRoughness = .init(floatLiteral: 0.10)
            return mat
        }
        return pbr(
            color: tint,
            texture: asphalt(),
            roughness: 0.86,
            doubleSided: true,
            normalTexture: bundledTexture("AsphaltNormal", ext: "png", semantic: .normal),
            roughnessTexture: bundledTexture("AsphaltRoughness", ext: "png", semantic: .scalar)
        )
    }

    static func contactShadow() -> TextureResource? {
        cached(key: "car_contact", size: CGSize(width: 128, height: 128), semantic: .scalar) { context, rect in
            context.setFillColor(UIColor.black.cgColor)
            context.fill(rect)
            let center = CGPoint(x: rect.midX, y: rect.midY)
            let stops = [UIColor(white: 0.63, alpha: 1).cgColor,
                         UIColor(white: 0.26, alpha: 1).cgColor,
                         UIColor.black.cgColor]
            guard let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: stops as CFArray, locations: [0, 0.55, 1]
            ) else { return }
            context.drawRadialGradient(
                gradient, startCenter: center, startRadius: 0, endCenter: center,
                endRadius: rect.width * 0.5, options: []
            )
        }
    }

    // One projected contact shadow with a broad penumbra and darker axle areas.
    // Keep the lamp halo mask separate so lighting glows are unaffected.
    static func vehicleShadow() -> TextureResource? {
        cached(key: "vehicle_contact", size: CGSize(width: 128, height: 128), semantic: .scalar) { context, rect in
            context.setFillColor(UIColor.black.cgColor)
            context.fill(rect)
            let colorSpace = CGColorSpaceCreateDeviceRGB()
            func radial(_ center: CGPoint, radius: CGFloat, stops: [CGFloat]) {
                let colors = stops.map { UIColor(white: 1, alpha: $0).cgColor }
                guard let gradient = CGGradient(
                    colorsSpace: colorSpace, colors: colors as CFArray, locations: [0, 0.42, 1]
                ) else { return }
                context.drawRadialGradient(gradient, startCenter: center, startRadius: 0,
                                           endCenter: center, endRadius: radius, options: [])
            }
            radial(CGPoint(x: 64, y: 64), radius: 63, stops: [0.55, 0.36, 0])
            for y in [CGFloat(23), 105] {
                for x in [CGFloat(19), 109] {
                    radial(CGPoint(x: x, y: y), radius: 17, stops: [0.53, 0.27, 0])
                }
            }
        }
    }

    static func solarHaloMaterial(style: RaceEnvironmentStyle) -> UnlitMaterial? {
        guard style.solarElevation != nil else { return nil }
        let mask = cached(key: "solar_glare", size: CGSize(width: 128, height: 128), semantic: .scalar) { ctx, rect in
            let colors = [CGFloat(0.48), 0.29, 0.09, 0.019, 0].map {
                UIColor(white: $0, alpha: 1).cgColor
            }
            guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                             colors: colors as CFArray,
                                             locations: [0, 0.16, 0.40, 0.68, 1]) else { return }
            ctx.setFillColor(UIColor.black.cgColor)
            ctx.fill(rect)
            let center = CGPoint(x: rect.midX, y: rect.midY)
            ctx.drawRadialGradient(gradient, startCenter: center, startRadius: 0,
                                   endCenter: center, endRadius: rect.width * 0.5, options: [])
        }
        guard let mask else { return nil }
        let tint = style == .dusk ? UIColor(red: 1, green: 0.76, blue: 0.48, alpha: 1)
                                  : UIColor(red: 1, green: 0.96, blue: 0.87, alpha: 0.66)
        var material = UnlitMaterial(color: tint)
        material.blending = .transparent(opacity: .init(texture: opacityMap(mask, repeatUV: false)))
        material.faceCulling = .none
        material.readsDepth = true
        material.writesDepth = false
        return material
    }

    static func racingRubber() -> TextureResource? {
        cached(key: "racing_rubber", size: CGSize(width: 128, height: 256), semantic: .scalar) { context, rect in
            context.setFillColor(UIColor.black.cgColor)
            context.fill(rect)
            var random = SeededGenerator(seed: 1287)
            for center in [rect.width * 0.23, rect.width * 0.77] {
                for _ in 0..<180 {
                    let x = center + CGFloat.random(in: -16...16, using: &random)
                    let y = CGFloat.random(in: 0..<rect.height, using: &random)
                    let width = CGFloat.random(in: 0.6...3.5, using: &random)
                    let length = CGFloat.random(in: 8...110, using: &random)
                    let fade = 1 - abs(x - center) / 16
                    context.setFillColor(UIColor(white: 1, alpha: fade * 0.11).cgColor)
                    let start = CGRect(x: x, y: y, width: width, height: length)
                    context.fill(start)
                    // Wrap strokes so longitudinal texture repeats do not introduce a seam.
                    context.fill(start.offsetBy(dx: 0, dy: -rect.height))
                }
            }
        }
    }

    static func fenceMask() -> TextureResource? {
        cached(key: "catch_fence", size: CGSize(width: 128, height: 128), semantic: .scalar) { context, rect in
            context.setFillColor(UIColor.black.cgColor)
            context.fill(rect)
            context.setStrokeColor(UIColor.white.cgColor)
            context.setLineWidth(1.5)
            for step in -8...8 {
                let x = CGFloat(step) * rect.width / 8
                context.move(to: CGPoint(x: x, y: 0))
                context.addLine(to: CGPoint(x: x + rect.width, y: rect.height))
                context.move(to: CGPoint(x: x + rect.width, y: 0))
                context.addLine(to: CGPoint(x: x, y: rect.height))
            }
            context.strokePath()
            context.setFillColor(UIColor.white.cgColor)
            context.fill(CGRect(x: 0, y: 0, width: 4, height: rect.height))
            context.fill(CGRect(x: 0, y: 1, width: rect.width, height: 3))
            context.fill(CGRect(x: 0, y: rect.height - 4, width: rect.width, height: 3))
        }
    }

    static func opacityMap(_ texture: TextureResource, repeatUV: Bool = true) -> MaterialParameters.Texture {
        .init(texture, sampler: repeatUV ? repeatSampler : clampSampler)
    }

    // MARK: - Procedural Textures

    static func asphalt() -> TextureResource? {
        if let authored = bundledTexture("AsphaltColor", ext: "jpg", semantic: .color) {
            return authored
        }
        return cached(key: "asphalt_v1", size: CGSize(width: 256, height: 256)) { ctx, rect in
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
        }
    }

    static func grass() -> TextureResource? {
        if let authored = bundledTexture("GrassColor", ext: "jpg", semantic: .color) {
            return authored
        }
        return cached(key: "grass_v1", size: CGSize(width: 256, height: 256)) { ctx, rect in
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

    // A 4K RGBA8 mip chain is ~43 MiB. Retain only the most recently requested
    // dome texture. The live material holds its previous photo during a switch.
    private static var photo: (style: RaceEnvironmentStyle, texture: TextureResource)?
    private static var requestedPhoto: RaceEnvironmentStyle?
    private static var pendingPhotos: [RaceEnvironmentStyle: Task<TextureResource?, Never>] = [:]

    static func prepareSky(_ style: RaceEnvironmentStyle) async {
        requestedPhoto = style
        if photo?.style == style { return }
        let name = style.skyName + "Sky"
        let job: Task<TextureResource?, Never>
        if let pending = pendingPhotos[style] {
            job = pending
        } else {
            job = Task { @MainActor in
                defer { pendingPhotos[style] = nil }
                guard let url = raceAssetURL(name, fileExtension: "jpg") else { return nil }
                return try? await TextureResource(
                    contentsOf: url, withName: name,
                    options: .init(semantic: .color, mipmapsMode: .allocateAndGenerateAll)
                )
            }
            pendingPhotos[style] = job
        }
        let texture = await job.value
        guard requestedPhoto == style else { return }
        if let texture { photo = (style, texture) }
        #if DEBUG
        print(texture == nil ? "TryOn: generated sky fallback for \(name)" : "TryOn: loaded \(name).jpg")
        #endif
    }

    // A shared soft opacity mask gives small lights a halo without a bloom pass.
    static func glow(color: UIColor, width: Float, height: Float) -> ModelEntity? {
        guard let mask = contactShadow() else { return nil }
        var material = UnlitMaterial(color: color)
        material.blending = .transparent(opacity: .init(texture: opacityMap(mask, repeatUV: false)))
        material.faceCulling = .none
        let plane = ModelEntity(mesh: .generatePlane(width: width, height: height), materials: [material])
        plane.components.set(DynamicLightShadowComponent(castsShadow: false))
        return plane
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
            case .rain:
                colors = [
                    UIColor(red: 0.28, green: 0.33, blue: 0.38, alpha: 1.0).cgColor,
                    UIColor(red: 0.41, green: 0.45, blue: 0.50, alpha: 1.0).cgColor,
                    UIColor(red: 0.54, green: 0.58, blue: 0.62, alpha: 1.0).cgColor,
                    UIColor(red: 0.15, green: 0.17, blue: 0.19, alpha: 1.0).cgColor,
                    UIColor(red: 0.08, green: 0.09, blue: 0.10, alpha: 1.0).cgColor
                ]
            case .dusk:
                colors = [
                    UIColor(red: 0.19, green: 0.25, blue: 0.37, alpha: 1.0).cgColor,
                    UIColor(red: 0.49, green: 0.46, blue: 0.43, alpha: 1.0).cgColor,
                    UIColor(red: 0.82, green: 0.70, blue: 0.54, alpha: 1.0).cgColor,
                    UIColor(red: 0.13, green: 0.11, blue: 0.09, alpha: 1.0).cgColor,
                    UIColor(red: 0.05, green: 0.055, blue: 0.065, alpha: 1.0).cgColor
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
                let sunCenter = CGPoint(x: size.width * 0.5, y: size.height * (1 - CGFloat(style.solarElevation ?? 47.87) / 90) * 0.5)
                let sunColors = [
                    UIColor(red: 1.0, green: 0.97, blue: 0.88, alpha: 0.95).cgColor,
                    UIColor(red: 1.0, green: 0.92, blue: 0.72, alpha: 0.35).cgColor,
                    UIColor(red: 1.0, green: 0.90, blue: 0.70, alpha: 0.0).cgColor
                ] as CFArray
                if let sunGrad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: sunColors, locations: [0.0, 0.25, 1.0]) {
                    ctx.drawRadialGradient(sunGrad, startCenter: sunCenter, startRadius: 4, endCenter: sunCenter, endRadius: 120, options: [])
                }
            } else if style == .dusk {
                let sunCenter = CGPoint(x: size.width * 0.5, y: size.height * 0.452)
                let glowColors = [
                    UIColor(red: 1.0, green: 0.65, blue: 0.28, alpha: 0.85).cgColor,
                    UIColor(red: 0.95, green: 0.35, blue: 0.20, alpha: 0.0).cgColor
                ] as CFArray
                if let glow = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: glowColors, locations: [0.0, 1.0]) {
                    ctx.drawRadialGradient(glow, startCenter: sunCenter, startRadius: 6, endCenter: sunCenter, endRadius: 150, options: [])
                }
            } else if style == .rain {
                var rng = SeededGenerator(seed: 707)
                for _ in 0..<24 {
                    let x = CGFloat.random(in: -80..<size.width, using: &rng)
                    let y = CGFloat.random(in: 0..<(size.height * 0.40), using: &rng)
                    let w = CGFloat.random(in: 140...320, using: &rng)
                    let h = CGFloat.random(in: 24...58, using: &rng)
                    let alpha = CGFloat.random(in: 0.08...0.18, using: &rng)
                    ctx.setFillColor(UIColor(red: 0.22, green: 0.26, blue: 0.31, alpha: alpha).cgColor)
                    ctx.fillEllipse(in: CGRect(x: x, y: y, width: w, height: h))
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

    // Measured from the HDR sun centroid after centering its longitude.

    static func sky(style: RaceEnvironmentStyle) -> TextureResource? {
        if let photo, photo.style == style { return photo.texture }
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

    // MARK: - Internal Caching

    private static func cached(
        key: String,
        size: CGSize,
        opaque: Bool = true,
        semantic: TextureResource.Semantic = .color,
        draw: (CGContext, CGRect) -> Void
    ) -> TextureResource? {
        if let existing = cache[key] {
            return existing
        }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = opaque
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        let img = renderer.image { rctx in
            draw(rctx.cgContext, CGRect(origin: .zero, size: size))
        }
        guard let cg = img.cgImage else { return nil }
        let tex = try? TextureResource.generate(
            from: cg,
            options: .init(semantic: semantic, mipmapsMode: .allocateAndGenerateAll)
        )
        if let tex {
            cache[key] = tex
        }
        return tex
    }

    private static func bundledTexture(
        _ name: String, ext: String, semantic: TextureResource.Semantic
    ) -> TextureResource? {
        if let existing = cache[name] { return existing }
        guard !missingResources.contains(name) else { return nil }
        let url = Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "TryOnRace")
            ?? Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "TryOnRace/Textures")
            ?? Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "Textures")
            ?? Bundle.main.url(forResource: name, withExtension: ext)
        guard let url, let image = UIImage(contentsOfFile: url.path)?.cgImage,
              let texture = try? TextureResource.generate(
                from: image, options: .init(semantic: semantic, mipmapsMode: .allocateAndGenerateAll)
              ) else {
            missingResources.insert(name)
            return nil
        }
        cache[name] = texture
        return texture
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
=======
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
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
