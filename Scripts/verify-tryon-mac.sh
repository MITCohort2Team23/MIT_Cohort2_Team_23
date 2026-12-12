#!/bin/bash
# Created by Ameya Palamwar
set -euo pipefail

if [[ "$(uname -s)" != Darwin ]]; then
    echo "Run this preflight on a Mac with Xcode 27 or newer." >&2
    exit 1
fi

cd "$(cd "$(dirname "$0")/.." && pwd)"
project=f1_team23.xcodeproj
workdir="$(mktemp -d "${TMPDIR:-/tmp}/tryon-preflight.XXXXXX")"
log="$workdir/build.log"
echo "Build log: $log"

xcodebuild -version
xcodebuild -list -project "$project"
xcodebuild -project "$project" -scheme f1 -configuration Debug \
    -destination 'generic/platform=iOS Simulator' \
    -derivedDataPath "$workdir/DerivedData" \
    CODE_SIGNING_ALLOWED=NO build 2>&1 | tee "$log"

app="$workdir/DerivedData/Build/Products/Debug-iphonesimulator/f1.app"
if [[ ! -d "$app" ]]; then
    echo "Expected build product missing: $app" >&2
    exit 1
fi

for preset in RaceDay RaceDusk RaceNight; do
    box="APEXGP/Resources/TryOnRace/$preset.skybox"
    if [[ ! -s "$box/$preset.hdr" || -e "APEXGP/Resources/TryOnRace/$preset.hdr" ]]; then
        echo "Missing or duplicate skybox input for $preset. Extract the ZIP into a clean folder." >&2
        exit 1
    fi
    # Compiled skyboxes can be packaged differently by Xcode. Confirm actual loading on device.
    find "$app" -iname "$preset.*" -print
    echo "Check Xcode for loaded $preset.skybox or $preset.hdr when switching presets."
done
missing=0
resources=(
    FormulaHero.usdz FormulaRace.usdz
    AsphaltColor.jpg AsphaltNormal.png AsphaltRoughness.png GrassColor.jpg
    RaceDaySky.jpg RaceDuskSky.jpg RaceNightSky.jpg TyreSmoke.png
    BarlowCondensed-Bold.ttf DMSans-Bold.ttf DMSans-Regular.ttf
)
for resource in "${resources[@]}"; do
    match="$(find "$app" -name "$resource" -type f -print -quit)"
    if [[ -n "$match" ]]; then
        echo "OK ${match#"$app"/}"
    else
        echo "Missing app resource: $resource" >&2
        missing=1
    fi
done

if [[ "$missing" == 1 ]]; then
    echo "Check the f1 target resource membership and its synchronized APEXGP folder." >&2
    exit 1
fi
echo "Simulator build and resource inclusion passed. Run Melbourne / Chase / all three skies on an iPhone next."
