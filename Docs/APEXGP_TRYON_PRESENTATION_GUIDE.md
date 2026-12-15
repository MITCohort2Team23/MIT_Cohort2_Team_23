# APEXGP — TRYON College Presentation & Viva Study Guide

**Project:** APEXGP (iOS Formula 1 Companion Application)  
**Module:** TryOn — 3D Formula 1 Pit-Wall Strategy & Race Simulation

---

## 1. 30-Second Elevator Pitch

> "In **APEXGP**, **TryOn** is an interactive 3D Formula 1 race strategy simulator built natively for iOS using **SwiftUI** and **RealityKit**. Instead of just watching stats, users pick any of 24 F1 circuits, design their own tyre and pit-stop strategy—Soft, Medium, or Hard—and race live in 3D against AI rivals. Behind the scenes, a deterministic racing math engine models tyre wear, thermal cliffs, fuel burn, and pit-lane time loss, driving 60fps 3D cars with rolling tyres, cornering front-wheel steering, 360° camera views, and dynamic weather including Sunny, Rain, Sunset, and Night."

---

## 2. 2-Minute Product & User Experience Explanation

1. **The Problem:** Most F1 companion apps are passive—they only show schedules, standings, or static lap charts. Fans rarely get to *feel* why a 1-stop Medium→Hard beats or loses to a 2-stop Soft→Medium→Hard strategy.
2. **The TryOn Solution:** TryOn puts the user on the pit wall across three modes:
   - **Strategy Lab (Solo):** Pick any of 24 circuits, choose 1 or 2 pit stops, select compounds for each stint, and battle **Apex Bot**.
   - **Grid Rivals:** A 2-car or 4-car race where your lights-out reaction time sets your starting grid position against AI rivals (`Maya`, `Leo`, `Nia`).
   - **Reaction Rush:** A pure five-red-lights launch reflex test with saved personal bests.
3. **Interactive Race Experience:** Once the five red lights go out, you can switch between **5 camera views** (`Chase`, `Far Chase`, `Onboard`, `Trackside`, `Top View`), orbit **360°** around your car (even tilting up to see the sky and clouds), adjust playback speed (`1× / 2× / 3×`), switch **weather live** (`Sunny`, `Rain` with wet reflective track & falling rain particles, `Sunset`, `Night` with floodlights), or open **Engineer View** to box early and adjust pace (`Conserve`, `Balanced`, `Push`).
4. **Post-Race Debrief:** At the checkered flag, TryOn compares your total time, stint breakdown, and pit calls head-to-head against the bot so you see *why* you won or lost.

---

## 3. 5-Minute Technical Explanation

1. **Architecture:** Unidirectional **SwiftUI + `@Observable` Store + Pure Simulation Engine + 60fps RealityKit Controller**.
   - `TryOnStore` and `GridRivalsStore` (`@Observable @MainActor`) own state and run a **20 Hz** (`50ms`) Swift Concurrency `Task` loop.
   - `TryOnRaceEngine` (caseless `enum`) is completely pure and deterministic—zero UI or 3D coupling.
   - `RaceSceneController` subscribes to RealityKit's `SceneEvents.Update` at **60fps**, smoothly interpolating 20 Hz engine positions via `RaceMotion`.
2. **Bot AI & Racing Math:**
   - Honest design: **Apex Bot** uses a deterministic, circuit-aware rule (`CircuitData.defaultBotStrategy`): 1-stop `M→H` on 5 low-wear/street tracks, 2-stop `S→M→H` on the other 19 tracks, with a `+0.12s/lap` pace offset and deterministic seed (`userSeed + 53`).
   - Every lap is calculated from `baseLapTime + compoundDelta - fuelGain + warmUp + linearDeg + nonlinearCliff + jitter + pitLoss`. Pushing Softs past 30% race distance triggers a steep `0.18 * excess^1.38 * tyreWearFactor` cliff.
3. **3D Graphics, Materials & Weather:**
   - **RealityKit** renders USDZ car bodies (`FormulaHero.usdz` LOD1 & `FormulaRace.usdz` LOD2 from *Tevy Open-Wheel Formula Car v1*, CC0) mounted onto our custom `CarRig` with 4 rolling wheels (metallic spokes + tread ribs) and Y-axis front-wheel corner steering.
   - **Built-in PBR (`PhysicallyBasedMaterial`) + Metal `MTLSamplerDescriptor`:** Dry asphalt uses Poly Haven CC0 diffuse, OpenGL normal, and roughness maps; Rain mode dynamically swaps to glossy clearcoat wet asphalt (`roughness: 0.16`, `clearcoat: 0.85`), camera-attached falling rain particles (`ParticleEmitterComponent`), and blinking rear rain lights.
   - **Sky & IBL:** Poly Haven CC0 4K sky panoramas paired with 1024×512 `.hdr` Image-Based Lighting (`ImageBasedLightComponent`).
4. **Offline-First Data Separation:** While APEXGP's **Telemetry** tab uses our Python FastAPI + FastF1/OpenF1 backend (`backend/main.py`), **TryOn runs 100% locally on-device** with zero network latency, persisting only the Reaction Rush best time in `UserDefaults`.

---

## 4. 10-Minute Detailed Walkthrough Structure

- **Minutes 0–1 (Intro & Context):** Show APEXGP's 4 tabs (`Home`, `Telemetry`, `TryOn`, `Standings`) and explain how TryOn complements Telemetry's real FastF1 data with interactive simulation.
- **Minutes 1–3 (Architecture & `@Observable`):** Walk through the 4-layer diagram (`SwiftUI Views` → `@Observable @MainActor Stores` → `TryOnRaceEngine` → `RaceSceneController`). Highlight why `@Observable` avoids 60fps SwiftUI redraw storms and why Camera/Speed controls use `.popover` instead of system `Menu`.
- **Minutes 3–5 (Bot Strategy & Lap-Time Math):** Show the exact `computeLapTimes` equation and the Australia 20-lap numerical comparison (Soft Lap 1 `79.45s` vs Lap 9 cliff `81.71s`). Explain `defaultBotStrategy` honestly as rule-based, not ML.
- **Minutes 5–7 (RealityKit, USDZ, Shaders & Weather):** Explain `CarRig` (USDZ body + `frontSteerNodes` + `wheelSpinNodes`), `TryOn3DTrackBuilder` (procedural spline ribbons + `addRepeatedMesh` draw-call batching), `PhysicallyBasedMaterial` (normal/roughness/clearcoat), Poly Haven `.hdr` IBL, and the camera-attached Rain `ParticleEmitterComponent`.
- **Minutes 7–9 (Live iPhone Demo):** Run the script below!
- **Minutes 9–10 (Limitations & Future Scope):** Honestly acknowledge current boundaries (rule-based bot, visual-only rain physics, local Grid Rivals AI, no audio yet) and outline concrete next steps (reactive pit AI, Wet/Inter compounds, `AVAudioEngine`, GameKit/WebSocket multiplayer).

---

## 5. Live iPhone Demonstration Script

| Step | What to Tap on iPhone | What to Say |
| :---: | :--- | :--- |
| **1** | Open **APEXGP** → tap **TRYON** tab | "Here is the TryOn hub with Strategy Lab, Grid Rivals, and Reaction Rush." |
| **2** | Tap **Strategy Lab** → pick **Bahrain** or **Australia** → set 2-stop `S → M → H` → tap **Start Race** | "Notice the tyre wear factor and pit loss are circuit-specific. As soon as we launch, `TryOnRaceEngine` computes deterministic timelines for both our car and Apex Bot." |
| **3** | Tap **START** → watch 5 red lights → rotate iPhone to **Landscape** | "The UI and RealityKit camera FOV adapt dynamically via `GeometryReader`. Look at the front tyres steering into corners and all 4 wheels rolling." |
| **4** | Drag screen **360°** & drag down to show sky/clouds; tap **Chase → Far Chase → Onboard → Top View** | "Our `RaceCameraOrbit` gives full 360° exploration around the car, and popover menus stay 100% responsive even at 60fps." |
| **5** | Tap **1× → 2×** speed, then **More → Lighting → Rain** | "Watch the track instantly turn into glossy wet clearcoat asphalt, rain particles fall around the camera, and rear F1 rain lights start blinking." |
| **6** | Tap **Engineer** toggle → tap **Box now** | "The same live 3D `RealityView` docks smoothly into the pit-wall monitor without reloading. Boxing live splices only our remaining laps." |
| **7** | Tap **More → Skip to results** (or finish lap) | "The debrief breaks down stint-by-stint pace and total time delta against Apex Bot." |

---

## 6. 20 Hardest Professor Questions & Crisp Answers

1. **Is your bot using real AI / Machine Learning?**  
   *Answer:* No. It is a deterministic, circuit-aware rule-based strategy (`CircuitData.defaultBotStrategy`) with deterministic lap-time simulation. We chose determinism so strategy comparisons are fair, reproducible, and testable.
2. **Why not run the simulation loop at 60 Hz instead of 20 Hz?**  
   *Answer:* Running SwiftUI `@Observable` updates at 60 Hz causes excessive view-tree diffing. 20 Hz (`50ms`) is more than fast enough for HUD telemetry while `RaceSceneController` interpolates 3D motion at 60fps via `RaceMotion`.
3. **Why did you switch `RaceCameraMenu` and `RaceSpeedMenu` from `Menu` to `.popover`?**  
   *Answer:* System `UIMenu` inside a fast-updating SwiftUI HUD gets interrupted during live telemetry ticks. `.popover` with `.presentationCompactAdaptation(.popover)` isolates the picker in its own presentation context.
4. **Did you write custom Metal shaders?**  
   *Answer:* No—we use RealityKit's built-in `PhysicallyBasedMaterial` (normal, roughness, metallic, clearcoat maps) and `UnlitMaterial`, plus Metal `MTLSamplerDescriptor` for hardware UV tiling and mipmaps.
5. **How does `@Observable` improve performance over `ObservableObject`?**  
   *Answer:* `ObservableObject` triggers `objectWillChange` for the entire object on any `@Published` change. `@Observable` tracks property-level reads in each view's `body`, refreshing only views that depend on the mutated property.
6. **Why does `TryOnStore` need `@MainActor` if it's already `@Observable`?**  
   *Answer:* `@Observable` provides change tracking, not thread safety. `@MainActor` guarantees all state mutations and RealityKit entity updates execute safely on the main thread.
7. **Does Rain mode change tyre grip in the lap-time math?**  
   *Answer:* Currently Rain mode is visual/environmental (overcast sky, wet clearcoat asphalt, falling rain particles, blinking rain lights). Adding Intermediate/Wet tyre physics is our top future enhancement.
8. **How do you prevent cars from clipping through each other in Grid Rivals?**  
   *Answer:* `resolveGridPositions` computes 2D lateral lane offsets and longitudinal spacing when cars are close, then smoothly interpolates `smoothMultiLanes` at 60fps.
9. **How do you avoid hundreds of draw calls for track barriers and grandstands?**  
   *Answer:* `TryOn3DTrackBuilder.addRepeatedMesh` batches identical static meshes sharing a material into a single combined `MeshResource` (`batchMesh`).
10. **How do you prevent a retain cycle in the 20 Hz simulation loop?**  
    *Answer:* By capturing `[weak self]` in `Task { @MainActor [weak self] in ... }` and cancelling `simTask` in `stopSimulationLoop()`.
11. **Why is `elapsed` clamped to `0.15s` in the simulation loop?**  
    *Answer:* If iOS backgrounds the app or stalls, clamping `elapsed` prevents huge time jumps or cars teleporting multiple laps forward.
12. **How are front wheels able to both steer AND roll simultaneously?**  
    *Answer:* Hierarchy separation in `CarRig`: `frontSteerNodes` rotate around the Y-axis for steering, and each child `wheelSpinNodes` rotates around its local X-axis for rolling.
13. **Why did moving `.hdr` files out of `.skybox` folders fix the Xcode build?**  
    *Answer:* `realitytool compile` (`CompileSkybox`) rejected `.hdr` inside `.skybox` folders. Moving them to `TryOnRace/` lets `TryOn3DCarBuilder.loadEnvironment` load them directly into `EnvironmentResource(equirectangular:)`.
14. **How does the `skyDome` stay realistic when orbiting 360°?**  
    *Answer:* Every frame we translate `skyDome.position = smoothCameraPos` without rotating it, keeping clouds and sun direction world-aligned at infinity.
15. **What happens if the user has no internet connection during the demo?**  
    *Answer:* TryOn works 100% offline—all 3D assets, textures, sky panoramas, and simulation math run locally on-device.
16. **How is the thermal tyre cliff modeled?**  
    *Answer:* Beyond `cliffThreshold = max(3.0, optimalStintFraction * totalLaps)`, a superlinear penalty `0.18 * pow(age - cliffThreshold, 1.38) * tyreWearFactor` rapidly slows worn tyres.
17. **How does `RaceSimulationView` switch to Engineer View without reloading the 3D scene?**  
    *Answer:* A single `RealityView` stays mounted; `RaceCameraSlotFrameKey` (`PreferenceKey`) measures the Engineer monitor slot and `RaceViewportDock` smoothly repositions the live viewport into it.
18. **Why is `CarRig` caching USDZ templates statically?**  
    *Answer:* Parsing USDZ from disk is expensive. Caching in `CarRig.templates` and calling `.clone(recursive: true)` lets 4-car Grid Rivals spawn almost instantly.
19. **Where do your 3D models and textures come from—are they properly licensed?**  
    *Answer:* Yes, documented in `LICENSES.md`: Car bodies are CC0 1.0 (*Tevy Open-Wheel Formula Car v1*), sky/asphalt/grass textures are CC0 (*Poly Haven*), and fonts are SIL OFL (*Google Fonts*).
20. **How would you add real online multiplayer to Grid Rivals?**  
    *Answer:* Sync locked strategies, reaction times, and live pit calls over GameKit or FastAPI WebSockets, then run the exact same deterministic `GridRivalsEngine` on every client.

---

## 7. Presentation Conclusion

> "TryOn demonstrates how modern Apple frameworks—**SwiftUI**, **`@Observable`**, **Swift Concurrency**, **RealityKit**, and **Metal samplers**—can be combined into a responsive, offline-capable 3D F1 strategy simulator. By decoupling pure deterministic racing math from 60fps 3D rendering, we achieved smooth performance, clear code maintainability, and a solid foundation for future wet-weather physics, audio synthesis, and real-time multiplayer."
