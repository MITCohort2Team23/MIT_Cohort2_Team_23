# TryOn race art

- **FormulaHero.usdz / FormulaRace.usdz.** Adapted from [Tevy Open-Wheel Formula Car v1](https://tevy.dev/models/formula-car), [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). Hero uses source LOD1 and Race uses source LOD2. The conversions omit source wheels and textured material maps, consolidate materials into USD Preview Surface groups, and fit the body to the app's animated rig. The separately named front wing is retained.
- **AsphaltColor.jpg / AsphaltNormal.png / AsphaltRoughness.png.** [Poly Haven Asphalt Floor](https://polyhaven.com/a/asphalt_floor) diffuse, OpenGL normal, and roughness maps at 1K. The roughness map was remapped to a 0.74â€“0.91 range for a controlled dry-road sheen under low sun.
- **GrassColor.jpg.** [Poly Haven Leafy Grass](https://polyhaven.com/a/leafy_grass) 1K color map.
- **RaceDaySky.jpg and RaceDay.skybox/RaceDay.hdr.** [Poly Haven Kloofendal 48d Partly Cloudy (Pure Sky)](https://polyhaven.com/a/kloofendal_48d_partly_cloudy_puresky), CC0. Both use the same 4096 × 2048 Radiance panorama shifted 390 pixels left to centre the sun. The sRGB JPEG is tone-mapped. The 1024 × 512 linear HDR uses area averaging and limits peak radiance to 96 to reduce double lighting from the directional sun.
- **RaceDuskSky.jpg and RaceDusk.skybox/RaceDusk.hdr.** [Poly Haven Industrial Sunset 02 (Pure Sky)](https://polyhaven.com/a/industrial_sunset_02_puresky), CC0. The 4K source was centred on the sun, warmed and remapped to lift the disc above scenery. The horizon blends into a muted ground colour.
- **RaceNightSky.jpg and RaceNight.skybox/RaceNight.hdr.** [Poly Haven Rogland Clear Night](https://polyhaven.com/a/rogland_clear_night), CC0. The sky above the terrain was remapped to a full hemisphere, filtered, graded navy and blended into horizon haze. Both presets use 4096 × 2048 sRGB JPEGs and matched 1024 × 512 linear Radiance environments.
- **TyreSmoke.png.** Procedural soft smoke sprite created for this app.
- **DMSans-Regular.ttf / DMSans-Bold.ttf.** Unmodified static faces from [Google Fonts DM Sans](https://github.com/googlefonts/dm-fonts/tree/main/Sans/fonts/ttf), distributed with `OFL-DMSans.txt`.
- **BarlowCondensed-Bold.ttf.** Unmodified static face from [Google Fonts Barlow Condensed](https://github.com/google/fonts/tree/main/ofl/barlowcondensed), distributed with `OFL-BarlowCondensed.txt`.

[Poly Haven assets are published under CC0](https://polyhaven.com/license). The app builds its fence, stands, boards, contact shadows, and rubber strips from procedural resources.
