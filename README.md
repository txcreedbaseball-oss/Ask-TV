# Ask TV

A live TV player for free, legal public channels. It looks like an iPhone app and can AirPlay to Apple TV.

**Open it:** https://txcreedbaseball-oss.github.io/Ask-TV/

## On your iPhone
1. Open the link above in **Safari**.
2. Tap **Share**, then **Add to Home Screen**. It gets its own icon and opens full screen like an app.
3. Tap any channel to play it, then tap **AirPlay to Apple TV**.

## What it does
- **Channels:** free public channel lists from iptv-org, with search and categories.
- **My Playlist:** star channels to build your own M3U playlist, then export it or copy it. You can also import an .m3u file.
- **Sources:** turn the built-in lists on or off (US, News, Sports, Movies, Kids), or add any M3U link.

Favorites and sources are saved in the browser on each device.

## Files
- `index.html`: the whole web app in one file.
- `icon-180.png`: the Home Screen icon.
- `native/`: a SwiftUI version for iPhone and Apple TV. Building it needs a Mac with Xcode (see `native/README.md`).
