# APEXGP — TRYON Complete Technical Report

**Project:** APEXGP (iOS Formula 1 Companion Application)  
**Module:** TryOn — 3D Formula 1 Pit-Wall Strategy & Race Simulation  
**Platform:** iOS 18.2+ (Swift 5, SwiftUI, RealityKit, Metal, simd)  

---

## Table of Contents

1. [Project Overview & TryOn Experience](#1-project-overview--tryon-experience)
2. [Complete Source-Code File Inventory](#2-complete-source-code-file-inventory)
3. [Software Architecture & Data Flow](#3-software-architecture--data-flow)
4. [Bot AI & Strategy Selection](#4-bot-ai--strategy-selection)
5. [Formula 1 Racing & Simulation Mathematics](#5-formula-1-racing--simulation-mathematics)
6. [RealityKit, 3D Graphics, Shaders & Performance](#6-realitykit-3d-graphics-shaders--performance)
7. [Swift, SwiftUI, @Observable & Concurrency Deep Dive](#7-swift-swiftui-observable--concurrency-deep-dive)
8. [Cloud, Backend, APIs & Formula 1 Data Sources](#8-cloud-backend-apis--formula-1-data-sources)
9. [Audio, Landscape Orientation & Interaction](#9-audio-landscape-orientation--interaction)
10. [Complete End-to-End Race Execution Flow](#10-complete-end-to-end-race-execution-flow)
11. [Technology Justification Matrix](#11-technology-justification-matrix)
12. [Honest Limitations & Future Scope](#12-honest-limitations--future-scope)

---

## 1. Project Overview & TryOn Experience

**TryOn** is the interactive 3D Formula 1 race strategy simulator inside **APEXGP**. Whereas **Telemetry** analyzes real-world historical/live FastF1 & OpenF1 telemetry data and **Standings** handles championship tables and race predictions, **TryOn** lets the user step into the pit-wall strategist seat and test tyre and pit-stop calls in a real-time 3D circuit simulation.

### Three Modes Inside TryOn
1. **Strategy Lab (Solo vs Apex Bot):** Select any of 24 F1 circuits, choose 1-stop or 2-stop pit windows and tyre compounds (`Soft`, `Medium`, `Hard`), watch the race play out in 3D, adjust pace (`Conserve`, `Balanced`, `Push`) or call live pit stops from the Race or Engineer view, and review the post-race debrief.
2. **Grid Rivals (2-Car or 4-Car Simulated Room):** Compete against 1 or 3 named AI rivals (`Maya`, `Leo`, `Nia`), qualify for grid order via a lights-out reaction test, and race with multi-car collision avoidance and strategy tracking.
3. **Reaction Rush:** Standalone F1 five-red-lights launch reflex test with personal-best persistence in `UserDefaults`.

### Why TryOn Is a Strategy Simulation (Not Just an Animation)
Every car's position along the 3D circuit spline is driven by a **deterministic lap-time and pit-stop mathematical model** (`TryOnRaceEngine`). Changing from a 1-stop `Medium → Hard` plan to an aggressive 2-stop `Soft → Medium → Soft` plan directly changes stint degradation, thermal cliff penalties, pit-lane time loss, lap-by-lap cumulative race clocks, overtakes, and the final classification.

---

## 2. Complete Source-Code File Inventory

All TryOn source files reside under `APEXGP/Features/TryOn/` and resources under `APEXGP/Resources/TryOnRace/`.

| File Path | Responsibility | Key Types / Functions |
| :--- | :--- | :--- |
| `APEXGP/App/APEXGPApp.swift` | App entry point & tab container | `F1CompanionApp`, `RootTabView`, owns `@State var tryOnStore` & `SharedCircuitSelection` |
| `APEXGP/Features/TryOn/Models/TryOnModels.swift` | Core domain models & 24 circuit profiles | `TryOnStep`, `TyreCompound`, `CircuitData.tryOnProfile`, `defaultBotStrategy`, `RaceStrategy`, `RaceCameraMode`, `RaceState` |
| `APEXGP/Features/TryOn/Models/GridRivalsModels.swift` | Multi-car rival roster & telemetry state | `GridRivalsStep`, `GridRivalDriver`, `defaultRoster(playerCount:circuit:)`, `GridRivalsRaceState` |
| `APEXGP/Features/TryOn/Models/RaceEngineerModels.swift` | Pit-wall engineer view state & radio | `SimulationViewMode`, `RaceEngineerAdapter`, stint & gap telemetry |
| `APEXGP/Features/TryOn/Models/RaceIncidentModels.swift` | Lighting/weather UI helpers & pace modes | `RaceEnvironmentStyle` (`Sunny`, `Rain`, `Sunset`, `Night`), `PaceMode` (`Conserve`, `Balanced`, `Push`) |
| `APEXGP/Features/TryOn/ViewModels/TryOnRaceEngine.swift` | Deterministic lap-time & race state engine | `SimulatedTimeline`, `TryOnRaceEngine.simulate`, `computeLapTimes`, `replannedLapTimes`, `state(at:...)` |
| `APEXGP/Features/TryOn/ViewModels/TryOnStore.swift` | Solo TryOn `@Observable` state & 20 Hz loop | `TryOnStore`, `startSimulationLoop()`, `applyStrategy()`, `boxNow()`, `UserDefaults` reaction best |
| `APEXGP/Features/TryOn/ViewModels/GridRivalsEngine.swift` | Multi-car grid ranking & timeline engine | `GridRivalsEngine.rankStartingGrid`, `simulate`, `state(at:...)` |
| `APEXGP/Features/TryOn/ViewModels/GridRivalsStore.swift` | Grid Rivals `@Observable` store & 20 Hz loop | `GridRivalsStore`, `startSimulationLoop()` (`simRate = baseLapTime / 12.0`) |
| `APEXGP/Features/TryOn/Views/TryOnFlowView.swift` | Step router for TryOn screens | Switches on `store.step` (`home`, `circuitSelect`, `strategySetup`, `raceSimulation`, `raceDebrief`, `gridRivals`, `reactionRush`) |
| `APEXGP/Features/TryOn/Views/TryOnHomeView.swift` | TryOn landing hub | Strategy Lab banner, Grid Rivals card, Reaction Rush card |
| `APEXGP/Features/TryOn/Views/StrategySetupView.swift` | Pit-stop & compound configurator | Configures `pitStopCount`, `pitLaps`, `stintCompounds` |
| `APEXGP/Features/TryOn/Views/RaceSimulationView.swift` | Solo 3D viewport + HUD + Engineer dock | Hosts `RealityView`, `RaceCameraGestureSurface`, `LiveCameraMonitorBezel`, `RaceEngineerView` |
| `APEXGP/Features/TryOn/Views/GridRivals/GridRivalsRaceView.swift` | Multiplayer 3D viewport + HUD | Hosts `RealityView` for 2 or 4 cars with `RaceSceneController` |
| `APEXGP/Features/TryOn/Views/TryOn3DCarBuilder.swift` | 3D car rig, scene controller, lighting, rain, camera | `CarRig` (USDZ + procedural wheels, spokes, front steering), `RaceSceneController` (60fps update, IBL, rain emitter, 5 cameras) |
| `APEXGP/Features/TryOn/Views/TryOn3DTrackBuilder.swift` | 3D circuit spline, asphalt, kerbs, sky dome, stands | `TrackSpline`, `TryOn3DTrackBuilder.buildCircuit`, `applySkyMaterial`, `FloodlightRig` |
| `APEXGP/Features/TryOn/Views/Simulation/RaceTextureLibrary.swift` | PBR & Unlit material factory + Metal samplers | `RaceEnvironmentStyle`, `MTLSamplerDescriptor`, `roadMaterial(wet:)`, `skyCGImage(style:)` |
| `APEXGP/Features/TryOn/Views/Simulation/RaceCameraOrbit.swift` | 360° Chase/Far Chase orbit math | `RaceCameraOrbit` (`yaw`, `lift`, `distanceScale`, `drag`, `zoom`, `placement`) |
| `APEXGP/Features/TryOn/Views/Simulation/RaceMotion.swift` | 60fps spline progress interpolator | Smooths 20 Hz engine updates into continuous 60fps car motion |
| `APEXGP/Features/TryOn/Views/Simulation/RaceHUDComponents.swift` | HUD controls & popovers | `RaceCameraMenu` (`.popover`), `RaceSpeedMenu` (`.popover`), `RaceMoreControls`, `RaceCameraGestureSurface` |
| `APEXGP/Features/TryOn/Views/Simulation/RaceEngineerView.swift` | Pit-wall Engineer dashboard | Live gap, tyre health, strategy comparison, docked camera slot |
| `APEXGP/Features/TryOn/Views/RaceDebriefView.swift` | Solo post-race summary & stint chart | Compares YOU vs BOT total time, lap deltas, strategy breakdown |

---

## 3. Software Architecture & Data Flow

TryOn follows a clean **Unidirectional State + Decoupled Engine + 60fps Scene Controller** architecture:

```mermaid
flowchart TD
    UI[SwiftUI Views: StrategySetupView / RaceSimulationView / RaceEngineerView]
    STORE[Observable Stores: TryOnStore / GridRivalsStore @MainActor]
    ENGINE[Pure Simulation Engines: TryOnRaceEngine / GridRivalsEngine]
    MODELS[Domain Models: CircuitData / RaceStrategy / RaceState]
    SCENE[3D Scene Controller: RaceSceneController @MainActor]
    RIG[CarRig & TrackSpline: RealityKit Entities + Metal Samplers]

    UI -->|User Actions: Start, Box, Camera, Speed, Weather| STORE
    STORE -->|Simulate / Replan| ENGINE
    ENGINE -->|Reads Profiles & Formulas| MODELS
    ENGINE -->|Returns SimulatedTimeline & RaceState @ 20Hz| STORE
    STORE -->|Observed State Updates| UI
    UI -->|update / updateMultiplayer| SCENE
    SCENE -->|60fps SceneEvents.Update| RIG
```

### Key Architectural Separation
- **20 Hz Simulation vs 60fps Rendering:** `TryOnStore` and `GridRivalsStore` run a lightweight `Task` loop every `50ms` (`20 Hz`) to evaluate `RaceState`. `RaceSceneController` subscribes to RealityKit's `SceneEvents.Update` (`60fps`) and interpolates each car's track spline progress (`RaceMotion`), yaw, lane offset, suspension pitch, wheel roll, and front-wheel steering smoothly without triggering 60fps SwiftUI view-tree rebuilds.
- **Popover Isolation for Controls:** `RaceCameraMenu` and `RaceSpeedMenu` use SwiftUI `.popover` with `.presentationCompactAdaptation(.popover)` so rapid HUD telemetry updates never dismiss or block user taps.

---

## 4. Bot AI & Strategy Selection

### Honest Classification
TryOn's bot AI is **deterministic, rule-based / preset-driven**—it does **not** use machine learning, neural networks, reinforcement learning, or dynamic mid-race opponent-reactive optimization.

### A. Solo Bot (`Apex Bot` — `TryOnModels.swift:179-189`)
- **Count:** 1 bot (`Driver.bot`, code `BOT`, teal livery).
- **Strategy Selection:** Deterministic lookup based on `CircuitData.id`:
  - **Low-wear / street circuits** (`monaco`, `italy`, `saudi-arabia`, `las-vegas`, `azerbaijan`): **1-stop** (`Medium → Hard`), pitting at `45%` of race distance.
  - **All other 19 circuits:** **2-stop** (`Soft → Medium → Hard`), pitting at `30%` and `65%` of race distance.

```swift
var defaultBotStrategy: RaceStrategy {
    switch id {
    case "monaco", "italy", "saudi-arabia", "las-vegas", "azerbaijan":
        let pit = max(2, min(totalLaps - 2, Int((Double(totalLaps) * 0.45).rounded())))
        return RaceStrategy(pitStopCount: 1, pitLaps: [pit], stintCompounds: [.medium, .hard])
    default:
        let p1 = max(2, Int((Double(totalLaps) * 0.30).rounded()))
        let p2 = max(p1 + 2, min(totalLaps - 2, Int((Double(totalLaps) * 0.65).rounded())))
        return RaceStrategy(pitStopCount: 2, pitLaps: [p1, p2], stintCompounds: [.soft, .medium, .hard])
    }
}
```

- **Pace & Variance (`TryOnRaceEngine.swift:44-49`):**
  - `userSeed = circuit.id.unicodeScalars.reduce(0) { $0 + Int($1.value) } + 17`
  - `botSeed = userSeed + 53`
  - `paceOffset = +0.12` seconds/lap (keeps the bot competitive so strategy calls decide the winner).

### B. Grid Rivals AI Roster (`GridRivalsModels.swift:36-110`)
- **Count:** 1 rival (2-car room) or 3 rivals (4-car room):
  - **Maya (`MAY`):** 2-stop `Soft → Medium → Hard` (pit at `30%`, `65%`).
  - **Leo (`LEO`):** 1-stop `Medium → Hard` (pit at `45%`).
  - **Nia (`NIA`):** 2-stop `Soft → Soft → Hard` (pit at `30%+1`, `65%`).
- **Grid Order:** Ranked by Reaction Rush launch times via `GridRivalsEngine.rankStartingGrid(drivers:)`; jump starts drop to the back.
- **Pace Spread:** `paceOffset = driver.isUser ? 0.0 : Double(driver.slotIndex) * 0.05`.

### Factors Actually Considered vs Not Implemented
- **Implemented:** Starting compound, compound base delta, linear tyre degradation, thermal cliff penalty, circuit `tyreWearFactor`, warm-up penalty on stint lap 1, linear fuel burn, pit-stop time loss (`pitLossSeconds`), deterministic micro-jitter, user `PaceMode` delta, and pit-call bonus credit (`0.45s`).
- **Not Implemented in Bot Logic:** Dynamic mid-race bot reaction to user undercuts, live weather grip penalties (Rain is visual/lighting/wet-asphalt), safety car deployments in the timeline, or ML optimization.

---

## 5. Formula 1 Racing & Simulation Mathematics

### Tyre Compound Parameters (`TryOnModels.swift:56-90`)
| Compound | Code | `baseDelta` (s) | `degRate` (s/lap) | `optimalStintFraction` | `warmUpPenalty` (s, lap 1) |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **Soft** | `S` | `-0.95` | `0.22` | `0.30` | `0.00` |
| **Medium** | `M` | `0.00` | `0.11` | `0.46` | `0.18` |
| **Hard** | `H` | `+0.65` | `0.05` | `0.72` | `0.45` |

### Exact Lap-Time Formula (`TryOnRaceEngine.swift:96-145`)
For each lap $l \in \{1, \dots, N\}$ with tyre age $a \ge 1$:

$$\text{LapTime}(l) = \max\Big(45.0,\; T_{\text{base}} + \Delta_{\text{pace}} + \Delta_{\text{compound}} - 0.04(l - 1) + W_{\text{warmUp}} + (a - 1)\cdot d_{\text{deg}} \cdot F_{\text{wear}} + P_{\text{cliff}} + J_{\text{jitter}} + L_{\text{pit}}\Big)$$

Where:
- **Fuel Gain:** $-0.04 \times (l - 1)$ seconds (car gets lighter each lap).
- **Warm-Up Penalty:** $W_{\text{warmUp}} = \text{compound.warmUpPenalty}$ if $a = 1$, else $0$.
- **Linear Degradation:** $(a - 1) \times d_{\text{deg}} \times F_{\text{wear}}$.
- **Thermal Cliff Penalty:** Let $\tau = \max(3.0,\; f_{\text{opt}} \times N)$ and $e = \max(0,\; a - \tau)$. If $e > 0$:
  $$P_{\text{cliff}} = 0.18 \times e^{1.38} \times F_{\text{wear}}$$
- **Deterministic Jitter:** $J_{\text{jitter}} = (\text{flowRand}(\text{seed}, l) - 0.5) \times 0.32 \in [-0.16, +0.16]\text{ s}$.
- **Pit-Lane Loss:** $L_{\text{pit}} = \text{circuit.pitLossSeconds}$ if $l \in \text{pitLaps}$, else $0$.

### Numerical Example (Australia: $N=20$, $T_{\text{base}}=80.4\text{ s}$, $F_{\text{wear}}=1.00$, $L_{\text{pit}}=21.5\text{ s}$)
- **Soft on Lap 1 ($a=1$):** $80.4 + 0 - 0.95 - 0 + 0 + 0 + 0 = 79.45\text{ s}$ (before $\pm 0.16\text{ s}$ jitter).
- **Soft pushed to Lap 9 ($a=9$, cliff threshold $\tau = 0.30 \times 20 = 6.0$, excess $e = 3.0$):**
  - Linear deg: $8 \times 0.22 \times 1.0 = +1.76\text{ s}$
  - Cliff penalty: $0.18 \times 3^{1.38} \times 1.0 \approx +0.82\text{ s}$
  - Fuel gain: $-0.32\text{ s}$
  - Lap 9 time $\approx 80.4 - 0.95 - 0.32 + 1.76 + 0.82 = 81.71\text{ s}$ — demonstrating why pitting before the Soft cliff beats over-extending.
- **1-Stop vs 2-Stop Trade-off:** A 2-stop pays an extra `21.5s` pit loss, so it only beats a 1-stop on high-wear circuits (`bahrain` $F_{\text{wear}}=1.22$, `qatar` $1.20$) where avoiding the nonlinear $e^{1.38}$ cliff recovers more than `21.5s`.

---

## 6. RealityKit, 3D Graphics, Shaders & Performance

### RealityKit Architecture (`TryOn3DCarBuilder.swift`, `TryOn3DTrackBuilder.swift`)
- **Hosting:** SwiftUI `RealityView` with `content.camera = .virtual` and a dedicated `PerspectiveCamera` entity.
- **Scene Graph:**
  - `env.root`: Holds `skyDome`, ground plane, runoff ribbon, `RacingAsphalt` ribbon, kerbs, walls, grandstands, floodlights, start lights, pit crew, and `rainEmitter`.
  - `CarRig.root`: Holds `contactShadow` + `chassisTiltNode` (pitch/roll suspension) → imported USDZ body + `frontWingNode` (damage tilt) + `frontSteerNodes` (Y-axis corner steering) → `wheelSpinNodes` (X-axis rolling wheels with metallic spokes and tread ribs).
- **3D Car Models (`LICENSES.md`):**
  - `FormulaHero.usdz` (LOD1) and `FormulaRace.usdz` (LOD2), adapted from **Tevy Open-Wheel Formula Car v1 (CC0 1.0)** with source wheels removed for the custom animated `CarRig`.

### Shaders & Materials (`RaceTextureLibrary.swift`)
TryOn uses RealityKit's built-in **Physically Based Rendering (PBR)** and **Unlit** shaders (no custom `.metal` fragment shaders):
- **`PhysicallyBasedMaterial`:**
  - Car paint with metallic/clearcoat response.
  - Dry asphalt: `AsphaltColor.jpg` + `AsphaltNormal.png` (OpenGL normal map) + `AsphaltRoughness.png` (`0.74–0.91`).
  - Wet asphalt (Rain mode): `roughness = 0.16`, `metallic = 0.08`, `clearcoat = 0.85`, `clearcoatRoughness = 0.10`.
- **`UnlitMaterial`:** Sky dome, tyre sidewall compound rings, nose numbers, rear rain lights, and contact shadows.
- **Metal Samplers:** `MTLSamplerDescriptor` sets `.repeat` / `.clampToEdge` UV addressing and linear mipmap filtering.

### Sky, Clouds, Lighting & Weather
- **3-Point + IBL Lighting:** Directional `Sun` (shadows up to `90m`), `Fill`, `Rim`, plus `ImageBasedLightComponent` driven by 1024×512 linear `.hdr` panoramas (`RaceDay.hdr`, `RaceDusk.hdr`, `RaceNight.hdr`).
- **4 Weather/Lighting Presets (`RaceEnvironmentStyle`):** `Sunny`, `Rain`, `Sunset`, `Night`.
- **Rain Mode:** Procedural overcast storm sky, wet reflective clearcoat asphalt, blinking rear rain lights, and a camera-attached `ParticleEmitterComponent` (`birthRate: 550`, `stretchFactor: 9.0`, `acceleration: (0, -28, 0)`).

### Performance Optimizations
- Repeated track props (barriers, stands, roofs) are **mesh-batched** (`addRepeatedMesh` / `batchMesh` in `TryOn3DTrackBuilder.swift`) to minimize GPU draw calls.
- Textures and `EnvironmentResource` IBLs are cached in static dictionaries (`RaceTextureLibrary.cache`).
- Frozen frames when paused skip redundant transforms (`skipFrozenFrame`).

---

## 7. Swift, SwiftUI, @Observable & Concurrency Deep Dive

### Why `@Observable` (Observation Framework) Is Used
`TryOnStore` and `GridRivalsStore` are marked `@Observable @MainActor final class`.
- **Property-Level Tracking:** Unlike legacy `ObservableObject` + `@Published` (which fires `objectWillChange` for the *entire* object and invalidates every observing view), `@Observable` tracks only the exact stored properties read inside a view's `body`.
- **Ownership & Binding:**
  - `RootTabView` owns `@State private var tryOnStore: TryOnStore` so state survives tab switches.
  - Child views receive `@Bindable var store: TryOnStore` when they need `$store.property` two-way bindings, or plain `let store: TryOnStore` for read-only observation.
- **Concurrency & Thread Safety:**
  - `@MainActor` guarantees all UI state mutations and RealityKit entity updates run on the main thread, preventing data races.
  - The 20 Hz simulation loop uses `Task { @MainActor [weak self] in ... }` with `try? await Task.sleep(for: .milliseconds(50))`, checking `!Task.isCancelled` and cancelling cleanly in `stopSimulationLoop()`.

---

## 8. Cloud, Backend, APIs & Formula 1 Data Sources

### Honest Architecture Distinction
- **APEXGP Backend (`backend/main.py`):** A Python **FastAPI** server using **FastF1** and **OpenF1** (strictly in-memory, zero database). It powers the **Telemetry** feature (`FastF1Service.swift`, `OpenF1Service.swift`).
- **TryOn Runs 100% Locally Offline:** TryOn makes **zero** REST, WebSocket, Firebase, CloudKit, or Supabase calls. Even **Grid Rivals** is a local simulated room against AI rivals (`Maya`, `Leo`, `Nia`).
- **Local Persistence:** `UserDefaults.standard` stores only `reactionBestKey` (best Reaction Rush time in ms).

### Asset & Data Attribution (`APEXGP/Resources/TryOnRace/LICENSES.md`)
- **3D Cars:** Tevy Open-Wheel Formula Car v1 (CC0 1.0).
- **Sky Panoramas & HDR IBLs:** Poly Haven *Kloofendal 48d Partly Cloudy*, *Industrial Sunset 02*, *Rogland Clear Night* (CC0).
- **Track & Ground Textures:** Poly Haven *Asphalt Floor* & *Leafy Grass* (CC0).
- **Fonts:** Google Fonts `DM Sans` and `Barlow Condensed` (SIL Open Font License).
- **Circuit Profiles:** Locally hardcoded realistic approximations of 24 F1 Grand Prix circuits in `TryOnModels.swift`.

---

## 9. Audio, Landscape Orientation & Interaction

- **Audio:** Not currently implemented (`AVFoundation` / `AVAudioEngine` is not imported in TryOn).
- **Landscape Orientation:** Adapts dynamically via `GeometryReader` (`isLandscape = geo.size.width > geo.size.height`), adjusting Chase camera FOV (`35°` landscape vs `59°` portrait), chase distance, and Engineer split-pane vs docked camera monitor layout.
- **Interaction & Haptics:** 360° drag orbit + pinch-to-zoom via `RaceCameraGestureSurface`, `.popover` menus for Camera and Speed, and tactile feedback via `HButton` and `.sensoryFeedback`.

---

## 10. Complete End-to-End Race Execution Flow

```mermaid
sequenceDiagram
    participant U as User
    participant V as SwiftUI Views
    participant S as TryOnStore (@MainActor)
    participant E as TryOnRaceEngine
    participant R as RaceSceneController (60fps)

    U->>V: Open TryOn → Select Circuit → Set Strategy
    V->>S: launchSimulation()
    S->>E: simulate(circuit, userStrategy, defaultBotStrategy)
    E-->>S: SimulatedTimeline (lap times & cumulative clocks)
    U->>V: Tap START
    S->>S: 5-Red-Lights Countdown → startSimulationLoop (20Hz)
    loop Every 50ms (20Hz)
        S->>E: state(at: raceClockSeconds, ...)
        E-->>S: RaceState (laps, speeds, pitBlend, gaps)
        S->>V: @Observable updates HUD
        V->>R: update(state, cameraMode, lightingStyle)
    end
    loop Every Frame (60fps)
        R->>R: Interpolate RaceMotion, steer front wheels, spin 4 tyres, update camera & rain
    end
    S->>V: raceState.isFinished → RaceDebriefView
```

---

## 11. Technology Justification Matrix

| Technology | Definition | Why We Used It | Where Implemented | Alternative |
| :--- | :--- | :--- | :--- | :--- |
| **SwiftUI** | Apple's declarative UI framework | Fast reactive HUD, native dark theme, seamless `RealityView` integration | All `Views/` files | UIKit |
| **@Observable** | Swift 5.9+ macro-based observation | Granular property tracking avoids 60fps HUD over-invalidation | `TryOnStore`, `GridRivalsStore` | `ObservableObject` + `@Published` |
| **RealityKit** | Apple's modern PBR 3D & AR engine | Built-in PBR, IBL, shadows, `ParticleEmitterComponent`, USDZ loading | `TryOn3DCarBuilder`, `TryOn3DTrackBuilder` | SceneKit (deprecated), raw Metal |
| **Metal Samplers** | `MTLSamplerDescriptor` GPU sampling | Crisp repeating asphalt/grass UVs with hardware mipmaps | `RaceTextureLibrary.swift` | Default non-repeating UV clamp |
| **simd** | Hardware-accelerated vector/quaternion math | Fast 60fps spline sampling, slerp/lerp, camera smoothing | `CarRig`, `RaceSceneController`, `TrackSpline` | CoreGraphics / manual math |
| **Swift Concurrency** | `async`/`await`, `Task`, `@MainActor` | Clean 20 Hz loop, async USDZ/HDR loading, main-thread safety | `TryOnStore`, `RaceSceneController` | `Timer`, GCD (`DispatchQueue`) |
| **UserDefaults** | Lightweight key-value local storage | Persists Reaction Rush personal best with zero setup | `TryOnStore.swift` | SwiftData / Core Data |

---

## 12. Honest Limitations & Future Scope

1. **Bot Intelligence:** Currently uses deterministic circuit presets (`defaultBotStrategy`) without dynamic mid-race reactions to user undercuts. *Future:* Reactive pit-wall AI that evaluates live gap & tyre cliff to respond to user stops.
2. **Wet-Weather Physics:** Rain mode currently changes visuals (overcast sky, wet reflective asphalt, rain particles, rain lights) while lap-time formulas still use dry `Soft`/`Medium`/`Hard` compounds. *Future:* Add `Intermediate` and `Wet` compounds with rain-dependent grip multipliers.
3. **Multiplayer Networking:** Grid Rivals runs locally against AI rivals (`Maya`, `Leo`, `Nia`). *Future:* Real-time peer-to-peer or WebSocket rooms via GameKit or FastAPI WebSockets.
4. **Audio:** No engine rev, tyre screech, or pit-radio audio yet. *Future:* Pitch-modulated `AVAudioEngine` sound synthesis tied to `speedKmh`.
5. **Safety Car & Incidents:** `RaceIncidentModels.swift` defines pace modes and lighting helpers, but random safety cars/crashes are not yet injected into `TryOnRaceEngine`.
