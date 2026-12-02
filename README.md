# F1-final
# F1-final

## Currents F1 News

The News section loads English Formula 1 headlines from Currents API. It requests
10 stories at a time and caches a successful response for 15 minutes; pull down
on the News screen to refresh immediately.

### Configure the API key

1. Obtain a Currents API key from Currents.
2. Copy `CurrentsAPI.local.xcconfig.example` to `CurrentsAPI.local.xcconfig` and
   replace `YOUR_CURRENTS_API_KEY` with your key. The local file is ignored by Git.
3. For command-line builds, pass the local file with
   `xcodebuild -project f1_team23.xcodeproj -scheme f1 -xcconfig CurrentsAPI.local.xcconfig`.
   In Xcode, set `CURRENTS_API_KEY` as a local User-Defined build setting (or
   select the local xcconfig for the target configuration).

The app reads the generated `CurrentsAPIKey` Info.plist value. Never commit a
real API key. Keys embedded in an iOS app can be extracted, so this direct
integration is for demos only; production apps should proxy requests through a
server that protects the key.
