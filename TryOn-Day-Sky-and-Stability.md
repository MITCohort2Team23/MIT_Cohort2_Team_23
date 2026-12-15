# TryOn | Motion, controls and lighting handoff

12 December 2026 Â· Incremental notes for the included source package, based on a8465e0. Use these notes alongside the original Mac booklet. Use this checklist first for all three skies. Dusk is the closest to the warm reference. The previews show the actual upper hemispheres before RealityKit projects them.

## First run on Mac

Extract into a new directory to avoid an old standalone RaceDay.hdr or RaceDusk.hdr being copied into the build. From the folder containing f1_team23.xcodeproj run

```sh
bash Scripts/verify-tryon-mac.sh
python3 Scripts/tryon-logic/run.py
```

Use the Xcode version from the booklet with the iOS simulator platform installed. The first command builds the simulator app without signing and checks resources. It verifies the skybox source and lists possible compiled outputs for all three skies. Only runtime logs can confirm the compiled lighting resource loads. The second command needs Python 3 and Swift 6.2 or newer. Its eighteen test groups exercise production logic using simplified platform colors, a telemetry lookup stub and a synthetic spline. It needs no pip dependencies. Keep the computer awake during timing tests.

Open the shared f1 scheme, select a development team and a recent iPhone, then run Debug. Use Chase and check these combinations first. The three presets can also be selected manually.

| Circuit | Preset | First-load console messages after “TryOn: loaded” |
|---|---|---|
| Melbourne | Day | RaceDaySky.jpg and RaceDay.skybox |
| Abu Dhabi | Dusk | RaceDuskSky.jpg and RaceDusk.skybox |
| Bahrain | Night | RaceNightSky.jpg and RaceNight.skybox |

A matching .hdr message is acceptable if Xcode copied the raw input. A generated sky or procedural lighting message means the corresponding photograph did not load. Confirm the synchronized APEXGP folder belongs to f1. Each Race*.skybox folder should contain just its matching HDR. If Xcode omits it, check folder reference and target membership before adding duplicates. See [Apple’s environment resource guide](https://developer.apple.com/documentation/realitykit/environmentresource).

## Lighting polish and 60 FPS verification

Day and Dusk have a small solar halo aligned to the same world-space direction used by the directional shadow light. The Day photo is centred around 47.87° solar elevation and Dusk is centred around 8.6°. The HDR asset highlights matched those angles to within one degree in the offline check. The effect uses one cached 128 × 128 opacity mask on a depth-tested quad inside the sky dome, with depth writes disabled. It skips the quad when the sun is behind the view and Night does not create the quad. Opaque foreground geometry should obscure the glare. The effect adds no full-screen postprocessing pass.

The original Poly Haven roughness texture is regraded in place at the same resolution. The rougher areas stay matte and the smoother asphalt shows more grazing light. The existing paint clear coat has a slightly broader highlight. Each car reuses one contact-shadow plane with a wider soft shadow and darker axle areas. Original directional shadow distance, bias, light count and shadow passes are maintained.

Check Dusk in a low Chase view with the sun ahead, then orbit so a building, stand or fence crosses the sun. Check occlusion, soft falloff, alignment with the visible disc, and consistency as the camera pans. Check glassy-looking asphalt, dark halos on the sky, and shadows drawing over wheel textures as visual failures. Switch from Dusk to Night while paused and in the Engineer monitor. Verify that the halo is gone and the lamps still glow. In the worst-case Night race, tyre shadows still use the same draw budget as before.

Run the before/after Release comparison below on an iPhone. Also profile a sun-facing Dusk lap with four drivers and a near-side sun angle in the wider landscape view. Compare the GPU Frame Capture and Display track with a sun-behind-camera lap on the same device. Check that the sun-facing case adds one transparent draw at most attributable to the halo and that 60 Hz intervals stay within the 16.67 ms budget. This Windows pass validates light orientation, assets and simulation. It cannot confirm Xcode build behavior, depth composition or sustained frame pacing.

## Movable Chase camera

In Solo or Grid Rivals, select Chase. Drag across the race scene or the Engineer camera monitor to orbit or change elevation. Pinch in or out to zoom. Open the Camera menu and choose Reset Chase camera to return to the original framing. The custom angle survives switching between Race and Engineer and between camera presets during a race. A restart returns to the default. Onboard, Trackside and Top retain their preset viewpoints.

On an iPhone, test with the race running, paused and before lights-out. Trace a full circle, raise and lower the angle, and pinch through both distance limits. At each extreme, reverse finger direction and check that the camera responds immediately. Cancel a pinch by opening a system overlay, return and use a fresh drag. Test the HUD and monitor buttons around the gesture area, including Expand, Pause and Reset Chase camera. Change orientation during a gesture and verify the next drag starts smoothly. Check the side view around fences, grandstands and the Suzuka overpass. The orbit has height and distance limits. It does not raycast against scenery.

The portable suite verifies wraparound, input limits, clearance calculations and reset. It cannot run SwiftUI touch recognition or inspect the scene.

## RealityKit performance comparison

The current package retains the lighting presets, full-resolution skies, car models, shadow settings and smoke. It batches opaque geometry locally and avoids redundant scene writes. The Xcode project still targets iOS 18.2.

- Trackside batches group start tiles, garage shells, stand tiers and pillars, and opaque floodlight fixtures by material and local area. Opaque floodlights are split into 72-unit regions. If the native primitive exposes an unexpected layout, the track builder keeps individual entities. Transparent glows use independent entities so their ordering stays intact.
- Eight suspension arms become one static mesh per car. The four wheels retain independent animations. Shared wheel, rain-light, contact-shadow and smoke resources reduce repeated resource creation.
- Live telemetry and Engineer views read race state inside child views. The viewport layout and scene lifetime sit outside those reads. The frame callback reuses Solo track samples, avoids redundant camera, chassis, and shadow writes, and uses squared distances for the closest trackside camera.

### On an iPhone

1. Profile the prior build and this build in Release with the same iPhone, iOS version, Low Power Mode setting and thermal conditions. Use four-driver Grid Rivals on Bahrain at Night and Chase at 1× for 60 seconds from lights-out. Repeat on Suzuka in daylight, with a pass through Onboard, Top and Engineer. Capture the first view switch separately from steady racing. Repeat the Bahrain run after ten minutes of play to check for thermal regressions.
2. In Instruments, use Game Performance. Ask the Display track for presented frame times and missed display intervals. Compare median and 95th percentile intervals and count intervals above 33.3 ms. On a 60 Hz display the frame budget is 16.67 ms. On a faster display use actual presentation timestamps and look for irregular pacing. Measure the same race interval in both builds. [Apple Metal performance guide](https://developer.apple.com/documentation/xcode/analyzing-the-performance-of-your-metal-app)
3. Add the os_signpost instrument if the marker is missing. Filter for subsystem APEXGP and category TryOnRendering. “TryOn scene update” covers the CPU callback. Compare its 95th percentile duration separately from GPU work and displayed frame times.
4. Use Xcode GPU Frame Capture in a repeatable start-line view to compare submitted draws, shader work, and shadow passes. Check that the checkerboard, garages, stands and lamps match the baseline. Check camera switches, the Engineer dock, lighting changes while paused, and four independently rotating wheels. Inspect the smoke effect during braking.
5. Report model, OS, build identifiers, capture duration, frame intervals and thermal state with one before/after GPU capture. Apple explains the balance between fewer submissions and spatial culling. [RealityKit CPU guidance](https://developer.apple.com/documentation/realitykit/reducing-cpu-utilization-in-your-realitykit-app) · [RealityKit GPU guidance](https://developer.apple.com/documentation/realitykit/reducing-gpu-utilization-in-your-realitykit-app)

## First physical-device test after the 6.4-second recording

Run the two commands above on the new ZIP. Do not overlay the old project. In Xcode, confirm that Views/Simulation/RaceMotion.swift belongs to f1. Record a baseline and a new run on the same phone under similar thermal conditions. Disable screen recording during profiling.

1. Start a four-driver Grid Rivals race on Bahrain at Night. At 1×, compare 30 seconds on a stopwatch to the elapsed race clock. Expect about 30 race seconds, with small losses if a stall exceeds the 150 ms cap. Repeat for 2× and 4×. Fresh races and restarts should start at 1×. A 20-lap race at 90 seconds per lap now takes roughly 30 minutes before pit losses at 1×. Solo retains its shorter demo clock.
2. Watch the first ten seconds from Chase. The starting stagger should fade progressively. Compare two-driver and four-driver launches, then check nearby drivers through a passing move and pit entry. The separation solver is visual and does not calculate physical collisions or change results.
3. Recreate the clip on lap 4. Select Onboard, run alongside the teal car, brake and accelerate through a corner. The red rear wing should never enter the cockpit view. Swap to Chase, Trackside and Top to verify both cars have all four wheels. A sliver of the rival can legitimately enter the edge of the screen. Test slopes and bridges at Suzuka. Verify no floating tyres, ground clipping or car-body intersections during a pit stop.
4. Open More while racing. Verify that the clock pauses, the lighting selector works, and Done resumes the race. Open More when already paused. Closing it must leave the race paused. Check Map and standings, Engineer radio, pace, both confirmation dialogs, Cancel, swipe dismissal, rotation, backgrounding and return. Backgrounding should require explicit resume. The old clip shows a menu staying open and contains no visible tap markers, so tap failures need direct testing.
5. Check the road edges and car paint on the dark straight in Chase. Verify the stronger night lights do not wash out red or white bodywork. Check for treetop gaps, flicker, changes in shadows at transitions between towers and sudden changes in brightness.
6. Watch the Debug console for “TryOn” every five seconds during motion. It reports scene updates per second, updates over 33.5 ms and the worst interval. This is a CPU-side timing signal. For presented frames, profile Release on the phone in Instruments using Metal System Trace, Time Profiler and Allocations. Compare median and 95th percentile frame time, slow frames, memory after ten restarts and thermal state after a full race. Target 16.7 ms for 60 Hz. Compare Night with Day and four drivers with two. Report the actual results before claiming a frame-rate improvement.

### Code changes and regression checks

- GridRivalsStore.swift now advances by measured seconds times playback rate. Previously it multiplied that again by base lap time divided by 12. No race strategy or classification formula was changed.
- RaceMotion.swift interpolates 20 Hz race snapshots at render time. TryOn3DCarBuilder.swift uses the same interpolated vehicle pose for the wheels, chassis and cockpit. Chase keeps a fixed distance without artificial shake or speed-driven zoom. Grid lane decisions are cached between snapshots. Paused frames skip repeated rig updates. Debug timing is compiled out in Release.
- RaceHUDComponents.swift and RaceEngineerView.swift share a More sheet with explicit dismissal and pause handling. TryOn3DTrackBuilder.swift batches tree geometry by material and area and selects the three closest floodlights without sorting a full array. RaceTextureLibrary.swift and the scene controller increase night illumination.
- The portable suite exercises 36,004 generated frames at four display cadences, 6,000 synthetic grid corrections, real store timing at all playback speeds, grid positions across 24 circuits, generated tree indices, light selection and delayed sky loading. Source assertions guard wheel parenting and mounted-camera wiring. No Apple renderer is present in the portable tests. A successful mock preflight tests shell behavior only.
- Implementation references include [SuperTuxKart’s vehicle-relative camera](https://github.com/supertuxkart/stk-code/blob/master/src/graphics/camera/camera_normal.cpp), [simulation interpolation](https://gafferongames.com/post/fix_your_timestep/) and [Apple’s guidance on grouping meshes by material](https://developer.apple.com/documentation/arkit/adding-visual-effects-in-ar-quick-look-and-realitykit). No racing engine or external source code was imported.

### Dusk and Night implementation

- Dusk uses [Industrial Sunset 02 Pure Sky](https://polyhaven.com/a/industrial_sunset_02_puresky). The warm sun is centred and lifted to about 8.6° elevation so it clears more track scenery. Check long shadows under the rear wing. At some corners scenery should obscure the sun.
- Night uses [Rogland Clear Night](https://polyhaven.com/a/rogland_clear_night). Only the sky above the rocky terrain is used. The stars and Milky Way are photographic. A blue grade and horizon haze are baked into the image. Expect more sky during orbit than in low Chase.
- Both [CC0](https://polyhaven.com/license) sources use a matched 4K sRGB image and 1K HDR lighting map. Day assets are unchanged. No network dependency in the race renderer. A single dome follows camera translation without rotating. The photo cache keeps one full-size texture plus pending loads. The current material can still hold the outgoing texture during a change. Small lighting maps are cached separately by preset.
- TryOn3DTrackBuilder.FloodlightRig places towers with course and pit clearance checks. Up to three point lights move between the nearest fixed towers once the focused car moves 3 scene units. Short shadow lighting is directional. Local point lights have no individual shadow maps. Check light changes especially at hairpins and track crossings. If a pool jumps, inspect nearest-anchor transitions and attenuation radius before increasing the light count.
- A soft transparent mask adds glow to lamps and blinking rear lights. No screen-wide postprocessing or volumetric fog. Adjust style.fillIntensity and style.rimIntensity in RaceTextureLibrary.swift and configureSun in TryOn3DCarBuilder.swift if dark areas lose detail on the phone.
- The Linux checks run production dome math, preset mapping and nearest-light selection with stand-in entities. A controlled asynchronous test finishes Night after Dusk. These tests cannot validate Metal output. All three JPEGs were decoded and checked against the corresponding HDR maps. The 99th percentile left/right edge difference was 3, 2 and 5 channel levels out of 255 for Day, Dusk and Night respectively.

## Changes in this pass

| Finding | Implementation and files |
|---|---|
| Generated dome, rural-road reflections and fixed sun disagreed | Simulation/RaceTextureLibrary.swift caches a 4096 Ã— 2048 sRGB photo. TryOn3DTrackBuilder.swift assigns shared UVs and caches the last dome mesh. TryOn3DCarBuilder.swift loads the paired skybox, reuses the existing receivers, aims the shadow light at 47.87Â° elevation toward âˆ’Z and reduces Day fill/rim. The dome follows camera position only. Dusk and Night use the same loader with separate lighting settings. |
| Preset changes could restart work while a resource was loading | Shared texture and per-preset lighting tasks. A stale scene cannot apply a late result. Both race views await the selected photo and lighting behind the loader. |
| Race surface could compete for taps and repeated update paths did redundant work | RaceSimulationView.swift and GridRivals/GridRivalsRaceView.swift make the rendered surface display-only, keep monitor controls above it, guard stale loads and use one RealityView update path. Retry requests new geometry. |
| Reaction timers could outlast interruptions and landscape results could hide Launch | ReactionRushView.swift and GridRivals/GridRivalsReactionView.swift cancel interrupted sequences and protect reactions from invalid input. Grid results scroll and the reaction gesture stays separate from navigation. |
| Grid clock could start behind loading. Duplicate starts and backgrounding could interrupt countdown | GridRivalsStore.swift and TryOnStore.swift gate startup and cancel obsolete work. Pausing stops repeated ticking. Clock advancement uses monotonic elapsed time capped at 150 ms per update, so long stalls intentionally slow simulated time. |
| Repeated BOX credits could rewrite an earlier lap. Adjacent stops could jump at the lap boundary | TryOnRaceEngine.swift, TryOnStore.swift and RaceEngineerModels.swift track credits by stop and correct pit motion. A pace change that completes a paused race now reaches results. |

Swift files are under APEXGP/Features/TryOn in Views, ViewModels and Models. Art and attribution live under APEXGP/Resources/TryOnRace. Verification files include Scripts/verify-tryon-mac.sh and Scripts/tryon-logic/{run.py,audit.swift.txt}.

## Offline art checks

[Poly Haven Kloofendal 48d Partly Cloudy (Pure Sky)](https://polyhaven.com/a/kloofendal_48d_partly_cloudy_puresky) is [CC0](https://polyhaven.com/license). The original 4K HDR SHA-256 is 3061c00a16ecae748e84fd6c44c04804f539c118bb66325db858bad87b11bf88. Both exports shift the panorama 390 pixels left. The visible image uses linear 3.2x exposure, per-channel Reinhard compression and sRGB encoding. The linear 1024 Ã— 512 area average limits the brightest RGB channel to 96 by scaling all three channels together. This avoids feeding the full direct sun into the environment alongside the separate shadow light. No runtime downloads or new app libraries.

The decoded JPEG's first and last columns differed by at most 8 levels per channel, with 99% within 3 of 255. All three HDR files decoded as 1024 Ã— 512 Radiance images. The two USDZ packages, road and smoke textures, font glyphs and project/scheme references passed offline validation. Swift 6.2.4 parsed 79 app files. The Linux harness exercised 24 circuit definitions in both modes, lap ordering, plan drift, grid penalty, natural and interrupted finishes, countdown cancellation, scene readiness, pause/resume, second-stop credits and adjacent stops. The preflight mock accepted a complete fixture and rejected a missing car model.

## Device sign-off still required

1. Record a baseline and this build on the same iPhone, circuit, camera, speed and lap. Use Release for Instruments. Try airplane mode after installation. Test solo and Grid Rivals. Repeat on a street circuit and a long circuit.
2. Watch intro orbit, Chase, Onboard, Trackside, Top and Engineer. Check for a seam during a full turn, an inverted sky, a horizon that moves with the camera, or a dome clipping through scenery. If the sky is inverted on the target SDK, inspect the V coordinate in buildDomeMesh. Check the sun against the car highlight and the opposite direction of a fence-post shadow. If reflections disagree, check the compiled environment orientation before changing sun intensity.
3. Change Day â†’ Dusk â†’ Night â†’ Day ten times while switching monitor size. Watch for stale lighting, white flashes and hitches. Ensure the extra towers and rear glows disappear in Day and Dusk. Test missing JPEG and skybox separately in a disposable build. Each should keep the race usable.
4. Rotate both ways. Tap Back during reaction, jump start, then complete normally. Scroll to Launch, double-tap Start, background during countdown, resume, pause, change speed and cameras, expand Engineer, review and commit a plan, issue BOX twice and verify only one credit. Retry a slow load and exit during finish delay. Confirm one simulation and one results screen.
5. Run a full lap and a long session. Exit and re-enter ten times. Use Time Profiler, Metal System Trace, Allocations and Memory Graph. Compare frame time, peak memory, retained controllers and thermal state. A 60 FPS budget is 16.7 ms. A 4K RGBA8 texture with full mipmaps can occupy about 43 MiB before temporary decoding buffers. If memory or frame pacing regresses, retest with only the affected Race*Sky.jpg reduced to 2048 Ã— 1024. Keep the HDR unchanged.
6. Save Xcode version, device and OS, mode, circuit, lap, screenshot or recording, first compiler error or console fallback line, and measured baseline versus new frame times. Apple SDK compilation, touch behavior, sky alignment and frame rate remain unverified until this pass.
