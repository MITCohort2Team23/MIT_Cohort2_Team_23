from pathlib import Path

root = Path(__file__).resolve().parent
app = root.parents[1] / "APEXGP"
tryon = app / "Features/TryOn"
sources = [
    tryon / "Views/Simulation/RaceMotion.swift",
    tryon / "Views/Simulation/RaceCameraOrbit.swift",
    app / "Shared/Utilities/MathHelpers.swift",
    app / "Features/Circuits/Models/Circuit.swift",
    *(tryon / "Models" / f"{name}.swift" for name in (
        "TryOnModels", "RaceIncidentModels", "GridRivalsModels", "RaceEngineerModels"
    )),
    *(tryon / "ViewModels" / f"{name}.swift" for name in (
        "TryOnRaceEngine", "GridRivalsEngine", "TryOnStore", "GridRivalsStore"
    )),
]
platform_stubs = r"""
import Foundation
import Observation

struct Color: Equatable {
    let hex: String
    init(hex: String) { self.hex = hex }
    static let white = Color(hex: "ffffff")
    func opacity(_ opacity: Double) -> Color { self }
}
struct UIColor: Equatable {
    let red: Double
    let green: Double
    let blue: Double
    let alpha: Double
}
enum F1 {
    static let red = Color(hex: "ff0000")
    static let racingRed = red
    static let green = Color(hex: "00ff00")
    static let yellow = Color(hex: "ffff00")
    static let purple = Color(hex: "880088")
    static let mclaren = Color(hex: "ff6600")
}
struct GPCircuit {
    let id: String
    let name: String
    let place: String
    let lengthM: Double
    let tint: Color
    let pts: Int
    static let all = [GPCircuit(id: "AUS", name: "Australia", place: "Melbourne",
                                lengthM: 5_278, tint: F1.red, pts: 25)]
}
struct TrackSpline {
    static func build(for circuit: CircuitData) -> Self { Self() }
    struct Sample { let speedFactor: Float }
    func sample(at s: Float) -> Sample { Sample(speedFactor: 1 - s * 0.55) }
    func visualArcProgress(fromLinearFraction x: Double) -> Float { Float(x) }
}
"""
appearance = (tryon / "Views/Simulation/RaceTextureLibrary.swift").read_text(encoding="utf-8")
style = appearance[appearance.index("enum RaceEnvironmentStyle:"):appearance.index("\n@MainActor")]
assert "enum RaceEnvironmentStyle:" in style
suite = (root / "audit.swift.txt").read_text(encoding="utf-8")
# Exercise the production sphere math and light selection without loading Apple GPU types.
track = (tryon / "Views/TryOn3DTrackBuilder.swift").read_text(encoding="utf-8")
geometry = track[track.index("        let columns =", track.index("func buildDomeMesh")):track.index('        var desc = MeshDescriptor(name: "TryOnSkyDome")')]
rig = track[track.index("    final class FloodlightRig"):track.index("    private static func addFloodlights")]
lighting = """
final class Entity { var isEnabled = true }
final class PointLight {
    var position = SIMD3<Float>.zero
    var isEnabled = true
}
func simd_distance_squared(_ a: SIMD3<Float>, _ b: SIMD3<Float>) -> Float {
    let d = a - b
    return (d * d).sum()
}
""" + rig + """
func checkDome() {
    let radius: Float = 600
""" + geometry + """
    precondition(indices.count == 6 * columns * (rows - 1))
    precondition(indices.allSatisfy { Int($0) < positions.count })
    for row in 0...rows {
        let i = row * (columns + 1)
        precondition(simd_distance_squared(positions[i], positions[i + columns]) < 0.001)
        precondition(uv[i].x == 0 && uv[i + columns].x == 1)
    }
    precondition(positions[positions.count / 2].z == -radius)
    precondition(positions.last!.y == radius)
}
"""
# Hold each fake decode open until the test releases it in the chosen order.
loader = appearance[appearance.index("    private static var photo:"):appearance.index("    // A shared soft opacity")]
photo_test = """
func raceAssetURL(_ name: String, fileExtension: String) -> URL? {
    URL(fileURLWithPath: name)
}
final class TextureResource {
    struct Options {
        enum Semantic { case color }
        enum Mips { case allocateAndGenerateAll }
        let semantic: Semantic
        let mipmapsMode: Mips
    }
    static var waiting: [String: CheckedContinuation<Void, Never>] = [:]
    static var loads = 0
    init(contentsOf: URL, withName: String, options: Options) async throws {
        Self.loads += 1
        await withCheckedContinuation { Self.waiting[withName] = $0 }
    }
}
@MainActor
enum PhotoCache {
""" + loader + """
    static func check() async {
        let slow = Task { await prepareSky(.night) }
        while TextureResource.waiting["RaceNightSky"] == nil { await Task.yield() }
        let fast = Task { await prepareSky(.dusk) }
        while TextureResource.waiting["RaceDuskSky"] == nil { await Task.yield() }
        TextureResource.waiting.removeValue(forKey: "RaceDuskSky")?.resume()
        await fast.value
        TextureResource.waiting.removeValue(forKey: "RaceNightSky")?.resume()
        await slow.value
        await prepareSky(.dusk)
        precondition(photo?.style == .dusk && pendingPhotos.isEmpty && TextureResource.loads == 2)
        print("PASS: delayed Night decode cannot overwrite Dusk, repeat Dusk uses cache")
    }
}
"""
trees = track[track.index("    private struct Grove"):track.index("        func install(on root: Entity, material: PhysicallyBasedMaterial)")] + "}\n"
# Compile the actual grid position resolver with the production state types.
car = (tryon / "Views/TryOn3DCarBuilder.swift").read_text(encoding="utf-8")
assert "chassisTiltNode.addChild(spinNode)" in car and "root.addChild(spinNode)" not in car
assert "chassisTiltNode.convert(position: RaceMotion.cockpit" in car
assert "cameraMode == .onboard || cameraMode == .chase" in car
resolver = car[car.index("    private var visualProgressByID:"):car.index("    private func applyMultiplayerFrame")]
resolver = "final class TestGrid {\n" + resolver.replace("private ", "") + "}\n"
chunks = [platform_stubs, style, lighting, photo_test, trees, resolver]
for source in sources:
    code = source.read_text(encoding="utf-8").replace("import SwiftUI", "")
    chunks.append(f'\n#sourceLocation(file: "{source.name}", line: 1)\n{code}\n#sourceLocation()')
chunks.append(suite)
import subprocess
import tempfile
with tempfile.TemporaryDirectory() as temporary:
    path = Path(temporary) / "TryOnLogicHarness.swift"
    path.write_text("\n".join(chunks), encoding="utf-8")
    binary = path.with_suffix("")
    subprocess.run(["swiftc", "-swift-version", "5", "-default-isolation", "MainActor",
                    "-parse-as-library", str(path), "-o", str(binary)], check=True)
    subprocess.run([str(binary)], check=True, timeout=90)

