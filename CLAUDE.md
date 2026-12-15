# Ask TV

A personal live-TV player for **free, legal public channels**, owned by Hans Ask. It has two parts:

1. **Web app** (`index.html`): the current, full-featured version. It is hosted on GitHub Pages at https://txcreedbaseball-oss.github.io/Ask-TV/ and used on iPhone as a Home Screen app, with AirPlay to Apple TV.
2. **Native app** (`native/`): an older SwiftUI project for iPhone, iPad and Apple TV, generated with XcodeGen. It is far behind the web app (see "Next task").

## Rules

- Use only free, legally provided streams (for example the iptv-org lists). Do not add relays, CORS proxies, DRM workarounds, or anything tailored to a particular paid or unlicensed IPTV provider. The players stay general-purpose: any standard M3U plus optional XMLTV guide.
- Never commit passwords, provider logins or private playlist URLs. **The repo is public.**
- The user wants touch-first, Apple-style UI. No arrow-key or remote navigation is needed in the web app.

## Web app (`index.html`)

One self-contained file with no build step: HTML, then `<style>`, then a single `<script>` block wrapped in `{ }`. The only external script is hls.js 1.5.17 from jsdelivr, loaded lazily for browsers without native HLS.

### Layout
- **≥900px wide** (iPad, laptop): fixed left sidebar (`aside#side`) plus `main`.
- **iPhone portrait (<900px):** the sidebar becomes a slide-out drawer (opened by `[data-menu]` or a swipe from the left edge). A floating `nav.tabbar` holds Home, Search, Guide, My List and More.
- **iPhone landscape** (`max-width:999px, landscape, max-height:540px`): a slim 72px icon rail, with the hero video filling the screen.

### Views
Each view is a `section#v-<name>`, switched with `showTab(name)`:
`home` (hero player + rails), `search`, `multiview`, `recents`, `guide` (EPG grid), `channels`, `movies`, `mine` ("My List"), `sources` (shown as "Settings": Security, playlists, guide links).

### Key pieces in the script
- `parse(text)`: M3U parser (tvg-id, tvg-logo, group-title, `#EXTVLCOPT` user-agent/referrer). `headerGuides()` reads `x-tvg-url`/`url-tvg`.
- `refresh()`: fetches the enabled playlists, dedupes by URL, keeps only https streams on https pages, then calls `loadGuide()`. Falls back to `SAMPLE` channels plus drawn `scene()` posters when offline.
- **Guide:** `fetchText()` (handles gzip via DecompressionStream), `ingestXMLTV()` (regex parse, matched by tvg-id or normalized name, keeps now-4h to now+14h), `epg` is a Map of channel key to programs. `nowNext(c)`, `renderGuide()` (sticky channel column and time header, red now-line).
- **Player:** one `<video id="vid">` inside `#player` (the hero). `feature(c)` autoplays muted with a "Tap for Sound" button, and falls back through `featQ` via `failStream()` if a stream dies or stalls for 12s. `start(c, expand)` means the user picked a channel: unmute and add it to history. `setExpanded()` toggles full-screen (swipe down to close). `sync()` keeps every `[data-pp]` button and the mini player accurate.
- **Multiview:** up to 4 tiles, each with its own `<video>` (`streamInto()`). Only the tapped tile (`mvAudio`) has sound. To show all tiles on a TV, the user mirrors the iPhone screen (AirPlay sends only one stream).
- **Passcode lock:** 6 digits, PBKDF2-SHA256 (150k iterations) hash plus salt in `ftv.lock`. Optional Face ID via a WebAuthn platform credential (checked only on the device). Auto-locks after `lockCfg.after` seconds hidden. `boot` defers `refresh()` until unlocked.
- **Self-update:** `const BUILD="…"`. On load the app re-fetches itself with `cache:"no-store"` and redirects to `?v=<new>` if BUILD differs. **Bump BUILD on every release.**

### localStorage keys (each is one device's data)
`ftv.sources` playlists, `ftv.guides` guide links, `ftv.favs` My List, `ftv.hist` recents (with `t` timestamps, max 40), `ftv.mv` multiview keys, `ftv.q` recent searches, `ftv.lock` passcode config, `ftv.upd` (sessionStorage) update guard. A channel's key is its URL (or its name for samples).

### Testing
Serve the folder (`python3 -m http.server 8765`), then drive it with Playwright at 393×852 and 852×393 (`hasTouch`, `isMobile`) and at 1280×720. To test without internet, point `ftv.sources` at a local M3U with `.webm` test clips (make them with ffmpeg testsrc) and a local gzipped XMLTV file linked via `x-tvg-url`. Check that `pageerror` is empty.

### Deploy
Push to `main`. GitHub Pages serves the repo root.

## Native app (`native/`)
- XcodeGen: `brew install xcodegen && cd native && xcodegen generate`, then open `FreeTV.xcodeproj`. There are targets `FreeTV-iOS` and `FreeTV-tvOS`, sharing `native/Sources`. Signing needs a Team (a free Apple ID re-signs every 7 days).
- It uses AVPlayer through `AVPlayerViewController`, with `NSAllowsArbitraryLoads` so http streams play. Native apps aren't subject to browser CORS limits.
- Current features: channel list and search, favorites with M3U export/import, sources list, stream health check. It is still branded "Free TV".

## Next task: bring the native app up to the web app
Rebuild `native/` as **Ask TV** in SwiftUI with feature parity, iOS 17 / tvOS 17:
1. Rename to Ask TV (bundle id `com.hansask.asktv`), dark navy theme (`#0e1218` background, `#3cc4e6` accent), app icon.
2. Navigation: `NavigationSplitView` sidebar on iPad and tvOS; `TabView` on iPhone (Home, Search, Guide, My List, More).
3. Home: hero player that autoplays muted with Tap for Sound and fallback channels; rails for Continue Watching, On Now, My List and top categories.
4. XMLTV guide (gzip, id/name matching), guide grid with a now-line, now/next in the player.
5. Search across channels, current and upcoming shows, and movies; Recents grouped by day; Movies grid.
6. Multiview: 2×2 `AVPlayer`s, one with audio; full screen; AirPlay route picker per tile.
7. Passcode plus Face ID through LocalAuthentication; lock on background after a chosen delay.
8. AirPlay (`AVRoutePickerView`), Picture in Picture, Now Playing info.
9. Keep M3U/XMLTV parsing in shared, unit-tested Swift. Keep settings in UserDefaults (move the passcode hash to Keychain).

There is no Mac in the cloud workspace, so build and run on Hans's Mac. Expect to fix compile errors iteratively.
