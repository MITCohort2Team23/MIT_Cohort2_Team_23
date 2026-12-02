# F1-final
# F1-final

## F1 News

The News section combines English Formula 1 search results from Currents API and
GNews. Each source is queried independently; a failure from one does not block
the other. Results are de-duplicated by normalized URL and title, sorted newest
first, and cached locally for offline fallback. Pull down on News to refresh.
Sorting and displayed timestamps use each article's publication time, not its
fetch or cache time. Currents searches a rolling seven-day window; GNews requests
up to 10 articles sorted by publication time from the last 48 hours, ending
12 hours ago to respect the Free plan's publication delay.

### Configure API keys once

Copy `CurrentsAPI.local.xcconfig.example` to
`CurrentsAPI.local.xcconfig` and replace both placeholder values with your
provider keys. The local file is ignored by Git. The app target's Debug and
Release configurations are linked to it, so normal Xcode Run and command-line
builds load both keys through the generated Info.plist without scheme or
environment-variable changes. The example contains placeholders only.

Currents uses its Bearer authorization header. GNews uses its official `apikey`
search parameter. Never commit real keys. API keys embedded in an iOS app (and
GNews query URLs) can be extracted; this direct integration is demo-only.
Production apps should proxy requests through a server that protects the keys.
