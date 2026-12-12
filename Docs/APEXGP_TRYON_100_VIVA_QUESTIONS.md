# APEXGP — TRYON 100 Technical Viva Questions & Answers

**Project:** APEXGP (iOS Formula 1 Companion Application)  
**Module:** TryOn — 3D F1 Strategy & Race Simulation  
**Coverage:** 105 Questions across 15 Technical Categories (Basic → Professor Level)

---

## Category 1: TryOn Overview (Q1–Q7)

**Q1. What is the TryOn feature in APEXGP?**  
TryOn is an interactive 3D Formula 1 pit-wall strategy simulator built with SwiftUI and RealityKit. Users pick any of 24 F1 circuits, configure tyre compounds (`Soft`, `Medium`, `Hard`) and pit-stop laps, and race against AI rivals in real-time 3D.

**Q2. What are the three modes inside TryOn?**  
(1) **Strategy Lab** (Solo race vs `Apex Bot`), (2) **Grid Rivals** (2-car or 4-car race with Reaction Rush grid qualification against `Maya`, `Leo`, `Nia`), and (3) **Reaction Rush** (five-red-lights launch reflex test).

**Q3. How does TryOn differ from APEXGP's Telemetry and Standings tabs?**  
Telemetry fetches real historical/live F1 lap telemetry from FastF1/OpenF1 (`backend/main.py`), and Standings displays championship tables and predictions. TryOn is a 100% local, interactive 3D strategy simulator where user decisions directly alter the simulated race outcome.

**Q4. Why is TryOn a strategy simulation rather than a pre-baked animation?**  
Car positions, overtakes, and gaps are computed by `TryOnRaceEngine.computeLapTimes(...)` from tyre compound deltas, linear wear, nonlinear thermal cliffs, fuel burn, and pit-lane time loss—not hardcoded animation paths.

**Q5. How does the user enter TryOn from the app?**  
`RootTabView` (`APEXGPApp.swift`) hosts a custom tab bar (`home`, `telemetry`, `tryon`, `standings`). Selecting `TRYON` renders `TryOnFlowView(store: tryOnStore)`, which starts at `TryOnStep.home` (`TryOnHomeView`).

**Q6. What is `SharedCircuitSelection`?**  
It is a shared `@Observable` object instantiated in `RootTabView.init()` and injected into both `TelemetryModel` and `TryOnStore` so selecting a circuit stays synchronized across tabs.

**Q7. What happens to the tab bar during a live 3D race?**  
`RootTabView.isImmersive` becomes `true` when `tab == .tryon && tryOnStore.isImmersive`, which hides the bottom tab bar, hides the status bar (`.statusBarHidden(true)`), and minimizes system overlays (`.persistentSystemOverlays(.hidden)`).

---

## Category 2: Software Architecture (Q8–Q14)

**Q8. What architectural pattern does TryOn use?**  
Unidirectional **MVVM / Observable Store + Pure Simulation Engine + Dedicated 60fps 3D Scene Controller**. Views dispatch intents to `@Observable` stores (`TryOnStore`, `GridRivalsStore`), pure engines (`TryOnRaceEngine`, `GridRivalsEngine`) compute deterministic timelines, and `RaceSceneController` handles 60fps RealityKit updates.

**Q9. Why is `TryOnRaceEngine` an `enum` with `static` functions instead of a `class`?**  
It holds no mutable instance state. Making it a caseless `enum` prevents accidental instantiation and guarantees pure, deterministic, easily testable functions.

**Q10. Why separate the 20 Hz simulation loop from the 60fps 3D render loop?**  
Updating SwiftUI `@Observable` HUD state at 60fps would waste CPU re-evaluating SwiftUI views. Running the simulation clock at 20 Hz (`50ms`) keeps HUD updates light while `RaceSceneController` interpolates 3D transforms smoothly at 60fps via `RaceMotion`.

**Q11. How does `TryOnFlowView` manage screen navigation?**  
It switches on `store.step` (`TryOnStep` enum: `.home`, `.circuitSelect`, `.strategySetup`, `.raceSimulation`, `.raceDebrief`, `.gridRivals`, `.reactionRush`), keeping navigation state centralized in `TryOnStore`.

**Q12. How do Race View and Engineer View share the same 3D viewport without reloading RealityKit?**  
`RaceSimulationView` keeps a single `RealityView` instance alive and uses `RaceViewportDock` + `RaceCameraSlotFrameKey` (`PreferenceKey`) to smoothly dock the live 3D surface into the Engineer view's monitor bezel (`LiveCameraMonitorBezel`) instead of destroying and rebuilding the 3D scene.

**Q13. Why is `RaceSceneController` a `final class` instead of a `struct`?**  
It manages mutable RealityKit entity references (`skyDome`, `carYou`, `carBot`, `asphaltEntity`, `rainEmitter`, `EventSubscription`) and is captured by 60fps update closures, requiring reference semantics.

**Q14. What is the role of `RaceMotion` (`RaceMotion.swift`)?**  
It bridges 20 Hz discrete `trackProgress` samples from `TryOnRaceEngine` into smooth 60fps normalized spline progress `[0, 1)`, handling lap wrap-around (`0.99 → 0.01`) without backward jumps.

---

## Category 3: Swift Fundamentals (Q15–Q22)

**Q15. When do you use `struct` vs `class` in TryOn?**  
Value types (`struct`) are used for immutable/equatable snapshots (`RaceState`, `RaceStrategy`, `SimulatedTimeline`, `RaceCameraOrbit`) and SwiftUI `View`s. Reference types (`final class`) are used for shared mutable stores (`TryOnStore`, `GridRivalsStore`) and 3D entity rigs (`CarRig`, `RaceSceneController`).

**Q16. Why do `RaceCameraMode`, `TyreCompound`, and `RaceEnvironmentStyle` conform to `CaseIterable` and `Identifiable`?**  
`CaseIterable` provides `.allCases` to iterate over every option in SwiftUI `ForEach` menus/pickers, and `Identifiable` (`var id: String { rawValue }`) gives SwiftUI stable diffing identity.

**Q17. What does `weak var asphaltEntity: ModelEntity?` prevent?**  
A strong reference cycle (retain cycle) between `RaceSceneController` and the RealityKit entity hierarchy, allowing entities to deallocate cleanly when `reset()` removes them from the scene.

**Q18. Why is `[weak self]` used inside `Task { @MainActor [weak self] in ... }`?**  
So the long-running simulation loop `Task` does not keep `TryOnStore` or `GridRivalsStore` alive in memory if the store is deallocated.

**Q19. What is a computed property? Give an example from TryOn.**  
A property that calculates its value dynamically without storing memory—e.g. `CircuitData.defaultBotStrategy` and `RaceCameraMode.isChaseStyle` (`self == .chase || self == .farChase`).

**Q20. How does `TryOnModels.swift` extend `CircuitData` without modifying the shared model file?**  
Using a Swift `extension CircuitData` with a `private struct TryOnProfile`, cleanly scoping TryOn-specific parameters (`totalLaps`, `baseLapTime`, `pitLossSeconds`, `tyreWearFactor`) to the TryOn module.

**Q21. Why did `any Material` cause a compiler ambiguity error, and how was it fixed?**  
Both `SwiftUI` and `RealityKit` define a `Material` type. In `TryOn3DTrackBuilder.swift`, qualifying it as `any RealityKit.Material` resolved the ambiguity.

**Q22. What does `truncatingRemainder(dividingBy: .pi * 2)` do in wheel spin and camera yaw?**  
It wraps floating-point angles cleanly within `(-2π, 2π)` so angles never grow unbounded over a 20-lap race and lose float precision.

---

## Category 4: SwiftUI (Q23–Q29)

**Q23. Why did SwiftUI's system `Menu` fail to register taps during live races in `RaceCameraMenu` and `RaceSpeedMenu`?**  
Because `hudOverlay` re-evaluates as live speed/lap telemetry updates, rebuilding the parent view tree and interrupting the active `UIMenu`. Replacing `Menu` with a `Button` + `.popover` (`.presentationCompactAdaptation(.popover)`) isolated the menu in its own presentation layer so taps always register cleanly.

**Q24. How does `GeometryReader` enable responsive portrait and landscape layouts in `RaceSimulationView`?**  
It reads `geo.size`, computes `isLandscape = geo.size.width > geo.size.height`, and adapts both SwiftUI HUD placement and RealityKit camera FOV/chase distance.

**Q25. What is `.contentShape(Rectangle())` used for in `RaceControlLabel` and `RaceCameraGestureSurface`?**  
SwiftUI ignores taps/drags on transparent (`Color.clear`) pixels by default. `.contentShape(Rectangle())` makes the entire bounding box tappable/draggable (with `minWidth: 44, minHeight: 44` for Apple HIG touch targets).

**Q26. How does `RaceCameraSlotFrameKey` (`PreferenceKey`) work?**  
The Engineer view measures its camera monitor placeholder frame and publishes it upward via `.preference(key: RaceCameraSlotFrameKey.self, value: ...)`. `RaceSimulationView` reads it in `.onPreferenceChange` to position the docked 3D `RealityView` directly over that slot.

**Q27. Why is `.allowsHitTesting(false)` applied to `fullScreenViewport`?**  
So touches pass cleanly through the display-only 3D view while `RaceCameraGestureSurface` (layered above it for Chase/Far Chase orbit) and HUD buttons handle all gestures without conflict.

**Q28. How does `DragGesture.simultaneously(with: MagnifyGesture)` work in `RaceCameraGestureSurface`?**  
It lets the user either 1-finger drag to orbit 360° around the car or 2-finger pinch to zoom in/out, tracking `pinched` state so releasing a pinch doesn't accidentally jerk the camera yaw.

**Q29. What is `.presentationCompactAdaptation(.popover)`?**  
On iPhone (compact horizontal size class), SwiftUI normally converts `.popover` into a full sheet. `.presentationCompactAdaptation(.popover)` forces it to stay a compact floating popover anchored to the Camera or Speed button.

---

## Category 5: @Observable & State Management (Q30–Q39)

**Q30. What is `@Observable` in Swift?**  
A Swift 5.9+ macro from the `Observation` framework that synthesizes fine-grained property-level access and mutation tracking on reference types (`class`).

**Q31. How does `@Observable` differ from legacy `ObservableObject` + `@Published`?**  
`ObservableObject` emits a single `objectWillChange` signal for *any* `@Published` change, forcing every observing view to re-evaluate `body`. `@Observable` tracks only the specific properties read during a view's `body` execution, avoiding unnecessary redraws.

**Q32. Why does `RootTabView` use `@State private var tryOnStore: TryOnStore` instead of `@StateObject`?**  
With the Observation framework (`@Observable`), `@State` handles reference-type lifecycle ownership directly—`@StateObject` is only for legacy `ObservableObject` types.

**Q33. When do you use `@Bindable` vs a plain `let` property for an `@Observable` object?**  
Use `@Bindable var store: TryOnStore` when the view needs two-way `$store.property` bindings (e.g., `Picker`, `Slider`, `Toggle`). If the view only reads properties and calls methods, a plain `let store` is sufficient and still automatically tracks changes.

**Q34. Does `@Observable` work on `struct`s?**  
No. `@Observable` only works on `class` (reference types). Value types (`struct`) already trigger SwiftUI updates via `@State` value mutation.

**Q35. How does SwiftUI know which views to refresh when `tryOnStore.raceState` changes?**  
During `body` evaluation, `ObservationRegistrar` records `access(keyPath: \.raceState)`. When `raceState` is mutated, `withMutation(keyPath: \.raceState)` notifies only views that actually read `raceState`.

**Q36. Why is `@MainActor` combined with `@Observable` on `TryOnStore`?**  
`@Observable` does not enforce thread safety by itself. `@MainActor` ensures all property mutations happen on the main thread, preventing SwiftUI UI-update crashes and data races.

**Q37. Why are `@State`, `@ObservedObject`, and `@Observable` not interchangeable?**  
`@State` owns local value state (or `@Observable` reference lifetime); `@ObservedObject` borrows a legacy `ObservableObject` without owning its lifetime; `@Observable` is a class macro replacing `ObservableObject` conformance.

**Q38. What happens if you store an `@Observable` object in a view without `@State`?**  
If the view's parent re-initializes the view struct, the `@Observable` instance would be recreated and lose all race progress. Keeping `@State private var tryOnStore` in `RootTabView` preserves it across tab switches.

**Q39. Why is `@GestureState` used for `tracking` in `RaceCameraGestureSurface`?**  
`@GestureState` automatically resets to `false` if a drag/pinch gesture is interrupted (e.g., incoming call or system swipe), letting `.onChange(of: tracking)` safely reset drag/zoom baselines.

---

## Category 6: Bot AI (Q40–Q46)

**Q40. Does TryOn use Machine Learning for its bot?**  
No. It uses a **deterministic rule-based / circuit-lookup** strategy (`CircuitData.defaultBotStrategy`) plus deterministic lap-time simulation. Stating this honestly is essential in a technical viva.

**Q41. How many bots participate in Solo vs Grid Rivals?**  
Solo (`Strategy Lab`) has **1 bot** (`Apex Bot`, `Driver.bot`). Grid Rivals has **1 bot** (2-car room: `Maya`) or **3 bots** (4-car room: `Maya`, `Leo`, `Nia`).

**Q42. How does `Apex Bot` choose its strategy?**  
In `TryOnModels.swift` (`defaultBotStrategy`), it checks `circuit.id`: on 5 low-wear/street circuits (`monaco`, `italy`, `saudi-arabia`, `las-vegas`, `azerbaijan`) it selects a 1-stop `Medium → Hard` (pitting at 45% distance); on the other 19 circuits it selects a 2-stop `Soft → Medium → Hard` (pitting at 30% and 65%).

**Q43. Why does the bot have `paceOffset: 0.12` in `TryOnRaceEngine.simulate`?**  
Giving the bot a `+0.12s/lap` base pace offset ensures that a well-chosen player tyre/pit strategy can genuinely beat the bot, making strategy—not raw RNG—the deciding factor.

**Q44. Why is `botSeed = userSeed + 53` used?**  
It feeds a deterministic hash (`flowRand(seed, lap)`) so YOU and BOT get distinct, reproducible micro-variance (`±0.16s/lap`) without identical lap-by-lap jitter.

**Q45. How do Grid Rivals bots differ from each other?**  
`Maya` runs a balanced 2-stop (`S→M→H`), `Leo` runs a conservative 1-stop (`M→H`), and `Nia` runs an aggressive 2-stop (`S→S→H`), with small slot-based pace offsets (`slotIndex * 0.05`).

**Q46. Does the bot react mid-race if the user pits early for an undercut?**  
No—currently the bot's timeline (`botCumulative`) is precomputed at race start and stays fixed while the user's remaining laps are spliced on live pit calls (`TryOnStore.swift:350-358`).

---

## Category 7: Strategy Selection (Q47–Q52)

**Q47. What strategy parameters can the user configure in `StrategySetupView`?**  
Number of pit stops (`1` or `2`), exact pit-stop lap numbers (`pitLaps`), and tyre compound (`Soft`, `Medium`, `Hard`) for each stint.

**Q48. Can the user change strategy mid-race?**  
Yes. Via **Box now** (in Race HUD or Engineer View) and **Pace mode** (`Conserve`, `Balanced`, `Push`), `TryOnStore` calls `TryOnRaceEngine.replannedLapTimes(...)`, preserving already-completed laps and recomputing only remaining laps.

**Q49. What is `TryOnRaceEngine.stopCredit` (`0.45s`)?**  
When the user acknowledges/executes a pit call cleanly, `SimulatedTimeline.adjustedTimes(rewardedStops:)` subtracts `0.45s` from that pit lap as a fast-pit-crew reward, indexed by stop number so completed laps never shift retroactively.

**Q50. When does a 1-stop strategy beat a 2-stop strategy in TryOn?**  
On low-wear circuits (`monaco` `tyreWearFactor: 0.78`, `italy` `0.86`, `las-vegas` `0.86`) where tyres avoid severe cliff penalties and saving an extra ~20–24s pit stop outweighs fresher rubber.

**Q51. When does a 2-stop strategy beat a 1-stop strategy?**  
On high-wear circuits (`bahrain` `1.22`, `qatar` `1.20`, `japan` `1.18`, `great-britain` `1.18`) where pushing a compound past its `optimalStintFraction` triggers the steep `0.18 * excess^1.38 * wearFactor` thermal cliff.

**Q52. Does TryOn enforce F1's real-world two-compound dry-race rule?**  
`StrategySetupView` defaults to multi-compound stints, and `defaultBotStrategy` always uses at least two distinct compounds (`M→H` or `S→M→H`).

---

## Category 8: F1 Tyre Simulation (Q53–Q58)

**Q53. What are the three tyre compounds implemented in `TyreCompound`?**  
`Soft` (`-0.95s` base, `0.22s/lap` deg, `0.30` cliff), `Medium` (`0.00s` base, `0.11s/lap` deg, `0.46` cliff), and `Hard` (`+0.65s` base, `0.05s/lap` deg, `0.72` cliff).

**Q54. How is tyre warm-up modeled?**  
On lap 1 of any stint (`age == 1`), `warmUpPenalty` is added: `0.00s` for Soft (instant grip), `+0.18s` for Medium, and `+0.45s` for Hard (takes longer to reach operating temperature).

**Q55. How is the tyre "cliff" modeled mathematically?**  
Once `age > max(3.0, optimalStintFraction * totalLaps)`, a nonlinear penalty `0.18 * pow(age - cliffThreshold, 1.38) * tyreWearFactor` kicks in, mirroring real Pirelli thermal degradation.

**Q56. Are Intermediate and Full Wet tyres implemented in the simulation math?**  
Not yet. `TyreCompound` currently models dry slicks (`Soft`, `Medium`, `Hard`). Rain mode currently renders realistic wet visuals (overcast sky, wet clearcoat asphalt, rain particles, blinking rain lights).

**Q57. How are tyre compounds shown visually on the 3D cars?**  
`CarRig.updateTyreCompound(_:)` updates the `UnlitMaterial` color on all 4 `sidewallRings` (Red for Soft, Yellow for Medium, White for Hard) whenever a car changes tyres in the pit box.

**Q58. How do tyre lockups work visually?**  
`RaceSceneController.updateLockup(...)` detects sharp deceleration into corners, slows one front wheel's spin (`grip = 0.14` for `0.18s`), and bursts a `ParticleEmitterComponent` tyre-smoke puff (`TyreSmoke.png`) at `frontTyreContact(for:)`.

---

## Category 9: Race Calculations (Q59–Q65)

**Q59. How does fuel burn affect lap times?**  
`let fuelGain = -0.04 * Double(lap - 1)` — each lap gets `0.04s` faster as fuel burns off (by lap 20, the car is `0.76s/lap` faster from lighter fuel load).

**Q60. How is a car's 3D track position (`lapFraction`) computed from `raceClockSeconds`?**  
`TryOnRaceEngine.progress(at:cumulative:...)` binary/linear searches `cumulative` to find the current lap, computes fractional progress within that lap, maps pit entry/box/exit phases (`pitBlend`), and samples `TrackSpline.sample(at:)` for corner-aware speed (`speedKmh`).

**Q61. How are live positions (`P1`/`P2` or `P1`–`P4`) calculated?**  
By comparing total race distance `Double(lap - 1) + lapFraction` (or finish clock once a car completes `totalLaps`).

**Q62. How is the live time gap between YOU and BOT calculated?**  
`abs(userRaceDistance - botRaceDistance) * circuit.baseLapTime` (in seconds) during the race, switching to exact `abs(userTotalTime - botTotalTime)` at the checkered flag.

**Q63. Why were Grid Rivals cars originally slow, and how was it fixed?**  
`GridRivalsStore` originally incremented `raceClockSeconds += elapsed * speedMultiplier` (1 real second = 1 race second, ~90s/lap). Scaling by `simRate = timeline.circuit.baseLapTime / 12.0` matched Solo TryOn's ~12s/lap pace while preserving 60fps interpolation smoothness.

**Q64. How does `GridRivalsEngine.rankStartingGrid` work?**  
Drivers are sorted by valid `reactionMs` ascending; jump starts (`didJumpStart == true`) are pushed to the back of the grid, with `slotIndex` breaking ties deterministically.

**Q65. How is multi-car clipping/overlap prevented in Grid Rivals?**  
`RaceSceneController.resolveGridPositions(_:trackLength:)` applies 2D lateral (lane offset) and longitudinal spacing when cars are close, then smoothly interpolates `smoothMultiLanes` at 60fps.

---

## Category 10: RealityKit & 3D Graphics (Q66–Q73)

**Q66. What is RealityKit and why was it chosen over SceneKit?**  
RealityKit is Apple's modern, Metal-backed, ECS-based 3D engine with native SwiftUI `RealityView`, PBR, IBL, shadows, and `ParticleEmitterComponent`. SceneKit is deprecated/legacy on modern iOS.

**Q67. Explain `Entity`, `ModelEntity`, and `Component` in TryOn.**  
`Entity` is a scene-graph transform node (e.g., `CarRig.root`, `frontSteerNodes`, `wheelSpinNodes`). `ModelEntity` is an `Entity` with a `ModelComponent` (mesh + materials, e.g., `skyDome`, `RacingAsphalt`). Components attach behavior (`ImageBasedLightComponent`, `ParticleEmitterComponent`, `DynamicLightShadowComponent`).

**Q68. How is the 3D track geometry generated?**  
`TryOn3DTrackBuilder.swift` samples a closed Catmull-Rom/cubic `TrackSpline` built from circuit waypoints and procedurally generates ribbon meshes (`generateRibbonMesh`) for runoff, asphalt, racing rubber, kerbs, barriers, and grandstands.

**Q69. Where do `FormulaHero.usdz` and `FormulaRace.usdz` come from?**  
Adapted from **Tevy Open-Wheel Formula Car v1** (CC0 1.0 Public Domain): LOD1 for Hero, LOD2 for Race, with source wheels removed for `CarRig` and `FrontWing` kept separate for damage animation.

**Q70. How do all 4 tyres visibly roll AND the front tyres steer into corners?**  
`CarRig` nests the front 2 `wheelSpinNodes` inside `frontSteerNodes` (which rotate around Y based on smoothed yaw rate, clamped to `±0.42 rad`), while all 4 `wheelSpinNodes` rotate around X proportionally to `speedKmh / (3.6 * wheelRadius)`. Metallic rim spokes and tread ribs make the spin clearly visible.

**Q71. How do the 5 camera modes work (`RaceCameraMode`)?**  
`Chase` and `Far Chase` follow behind the car with 360° `RaceCameraOrbit` + zoom; `Onboard` mounts on `rig.onboardView`; `Trackside` picks the nearest `spline.tracksideCameras` point; `Top View` frames the circuit overhead.

**Q72. How does the `skyDome` stay aligned while orbiting 360°?**  
Every frame, `skyDome?.position = smoothCameraPos` translates the dome with the camera without rotating it, so clouds and sun direction stay fixed in world space.

**Q73. How does `RaceCameraOrbit` let you look up at the sky and clouds?**  
Dragging vertically adjusts `lift` in `[-2.2, 8.0]` and lowers minimum track clearance to `0.65m` when dragging down, tilting the camera upward toward the sky dome.

---

## Category 11: Shaders & Materials (Q74–Q80)

**Q74. What is the difference between a shader and a material?**  
A **shader** is a GPU program (vertex + fragment stages) that transforms vertices and computes pixel colors. A **material** is a higher-level configuration of parameters (base color, roughness, metallic, normal map, clearcoat) fed into a shader.

**Q75. Does TryOn use custom `.metal` shaders?**  
No. TryOn uses RealityKit's built-in **PBR (`PhysicallyBasedMaterial`)** and **Unlit (`UnlitMaterial`)** shaders, paired with Metal `MTLSamplerDescriptor` for hardware texture sampling.

**Q76. What is Physically Based Rendering (PBR)?**  
A shading model based on energy conservation and microfacet physics, using `baseColor`, `metallic`, `roughness`, `normal`, and `clearcoat` maps so surfaces react realistically to directional lights and IBL.

**Q77. How does Rain mode make the track look wet?**  
`RaceTextureLibrary.roadMaterial(wet: true)` swaps the `RacingAsphalt` entity's material to darker wet asphalt with `roughness = 0.16`, `metallic = 0.08`, and `clearcoat = 0.85` (`clearcoatRoughness = 0.10`), producing glossy reflections.

**Q78. What is Image-Based Lighting (IBL) and why did negative `intensityExponent` make TryOn look dull?**  
IBL uses a 360° HDR panorama (`EnvironmentResource`) to provide realistic ambient diffuse and specular reflections. `intensityExponent = -0.25` dimmed reflections; raising it to `+0.45` (Sunny) / `+0.28` (Sunset) made car paint and kerbs vibrant.

**Q79. What is a Normal Map (`AsphaltNormal.png`)?**  
An RGB texture encoding per-pixel surface normal perturbations so flat track triangles reflect light with realistic micro-grain asphalt bumpiness without adding extra geometry.

**Q80. Why is `UnlitMaterial` used for the sky dome and tyre sidewall rings?**  
The sky panorama is already lit/tone-mapped and should not receive directional shadows, and sidewall compound rings need crisp, high-visibility color coding in every lighting condition (including Night).

---

## Category 12: Cloud & Networking (Q81–Q86)

**Q81. Does TryOn require an internet connection or cloud server?**  
No. TryOn runs **100% locally on-device** with zero network calls and works completely offline.

**Q82. What is `backend/main.py` used for then?**  
It is a Python FastAPI server wrapping **FastF1** and **OpenF1** (in-memory only, zero database) that serves real-world F1 telemetry to APEXGP's **Telemetry** tab—not TryOn.

**Q83. Is Grid Rivals real-time online multiplayer?**  
No. Currently Grid Rivals is a **local simulated multiplayer room** against 1 or 3 AI rivals (`Maya`, `Leo`, `Nia`). Real-time networking (GameKit / WebSockets) is planned future scope.

**Q84. What local storage does TryOn use?**  
`UserDefaults.standard` stores a single integer (`reactionBestKey`) for the player's fastest Reaction Rush launch time in milliseconds.

**Q85. Why wasn't SwiftData or Core Data used in TryOn?**  
TryOn's race timelines are lightweight and deterministic (recomputed in <1ms), and only one scalar value (`reactionBestKey`) needs persistence, so `UserDefaults` avoids unnecessary schema overhead.

**Q86. How would you scale Grid Rivals to real online multiplayer?**  
Add a lightweight WebSocket room server (or Apple GameKit `GKMatch`) that broadcasts each player's locked `RaceStrategy`, `reactionMs`, and live pit/pace intents, then run the deterministic `GridRivalsEngine` identically on every client.

---

## Category 13: APIs & Data Sources (Q87–Q92)

**Q87. Where do the sky panoramas and track textures originate?**  
All are **CC0 Public Domain** assets from **Poly Haven**: *Kloofendal 48d Partly Cloudy* (Day), *Industrial Sunset 02* (Sunset), *Rogland Clear Night* (Night), *Asphalt Floor*, and *Leafy Grass* (`APEXGP/Resources/TryOnRace/LICENSES.md`).

**Q88. Why did `.skybox` folders fail Xcode's `CompileSkybox` build phase, and how was it fixed?**  
Xcode's `realitytool compile` rejected `.hdr` files inside `*.skybox` folders with `Could not find skybox image asset file`. Moving `RaceDay.hdr`, `RaceDusk.hdr`, and `RaceNight.hdr` directly into `APEXGP/Resources/TryOnRace/` allowed `TryOn3DCarBuilder.loadEnvironment` to load them cleanly via `CGImageSource` → `EnvironmentResource(equirectangular:)`.

**Q89. Where do the 24 circuit profiles come from?**  
Curated local constants in `CircuitData.tryOnProfile` (`TryOnModels.swift`), approximating real F1 lap times, pit losses, track temperatures, and tyre wear characteristics.

**Q90. What is the difference between real F1 data in Telemetry and simulated data in TryOn?**  
Telemetry displays actual historical FIA/FastF1/OpenF1 session data via `backend/main.py`; TryOn generates synthetic lap times and 3D kinematics from mathematical models.

**Q91. What fonts are bundled in TryOn and under what license?**  
`DMSans-Regular.ttf`, `DMSans-Bold.ttf`, and `BarlowCondensed-Bold.ttf` from Google Fonts under the SIL Open Font License (`OFL`).

**Q92. How is the Rain sky generated without a bundled Rain `.hdr` file?**  
`RaceTextureLibrary.skyCGImage(style: .rain)` procedurally draws a slate overcast gradient with seeded soft cloud layers in CoreGraphics, which is converted into both the `skyDome` texture and an `EnvironmentResource` for IBL.

---

## Category 14: Concurrency (Q93–Q98)

**Q93. How does `TryOnStore.startSimulationLoop()` run without blocking the UI?**  
It launches an asynchronous `Task { @MainActor [weak self] in ... }` that suspends with `try? await Task.sleep(for: .milliseconds(50))`, yielding the main thread between 20 Hz ticks.

**Q94. How is task cancellation handled when exiting or restarting a race?**  
`stopSimulationLoop()` calls `simTask?.cancel()` and sets `simTask = nil`, and the loop checks `guard !Task.isCancelled` after every `await` so stale ticks can never mutate a new race.

**Q95. How are USDZ models and HDR environments loaded asynchronously?**  
`CarRig.preload(multiplayer:)` uses `try await Entity(contentsOf: url)` and `RaceSceneController.loadEnvironment(for:)` uses `try? await EnvironmentResource(equirectangular:...)`, deduplicating in-flight loads via `pendingEnvironments`.

**Q96. How does `applyLightingStyle` prevent race conditions when rapidly switching weather?**  
It cancels any previous `environmentTask`, stores `requestedStyle = style`, and checks `guard !Task.isCancelled, self.requestedStyle == style` before applying the loaded sky/IBL/asphalt.

**Q97. Why is `elapsed` clamped with `min(0.15, max(0, now - lastTick))`?**  
If the app is backgrounded or hits a system stall, clamping `elapsed` to `0.15s` prevents cars from teleporting multiple laps forward when resuming.

**Q98. What is the difference between `Task.sleep` and `Thread.sleep`?**  
`Thread.sleep` blocks the OS thread (freezing the entire UI if called on the main thread). `Task.sleep` suspends the Swift coroutine non-blockingly so UI events and 60fps rendering continue smoothly.

---

## Category 15: Performance & Testing (Q99–Q105)

**Q99. How does `TryOn3DTrackBuilder` reduce GPU draw calls?**  
`addRepeatedMesh` merges repeated static geometry (barriers, stands, roofs) sharing a material into a single combined `MeshResource` (`batchMesh`), cutting hundreds of draw calls down to a handful.

**Q100. How does `RaceSceneController` save battery/GPU when the race is paused?**  
`skipFrozenFrame(_ paused:)` skips redundant per-frame car/camera math once a paused frame has been rendered, resuming immediately if the user orbits the camera or changes lighting.

**Q101. How does the Rain `ParticleEmitterComponent` stay smooth at 60fps?**  
Instead of covering the entire 1 km circuit with millions of raindrops, a single compact `26×2×26m` box emitter (`birthRate: 550`) follows `smoothCameraPos + (0, 9.5, 0)` every frame.

**Q102. Why does `CarRig` cache USDZ templates in `static var templates`?**  
Loading USDZ from disk is expensive. Cloning a cached template (`template.clone(recursive: true)`) makes spawning 4 cars in Grid Rivals nearly instantaneous.

**Q103. How are CPU and GPU responsibilities split in TryOn?**  
**CPU:** 20 Hz `TryOnRaceEngine` math, 60fps spline/camera interpolation, SwiftUI layout. **GPU:** Vertex transforms, PBR/IBL shading, shadow maps, mipmapped texture sampling, and particle rendering via RealityKit/Metal.

**Q104. How can `TryOnRaceEngine` be unit-tested?**  
Because `computeLapTimes` and `simulate` are pure deterministic functions (`flowRand(seed, lap)`), XCTest can assert exact lap times, cliff onset laps, pit-loss deltas, and 1-stop vs 2-stop winners with zero UI or 3D dependencies.

**Q105. What are the biggest current limitations you would prioritize next?**  
(1) Dynamic opponent-reactive bot strategy, (2) Wet/Intermediate tyre physics tied to Rain weather, (3) `AVAudioEngine` speed-modulated F1 engine audio, and (4) Real networked multiplayer via GameKit/WebSockets for Grid Rivals.
