# Free TV: IPTV player for iPhone and Apple TV

A native SwiftUI app with one codebase for both iPhone/iPad and Apple TV.

- **Channels**: free public channels from the iptv-org lists, with search and categories.
- **My Playlist**: star channels to build your own list. Check which streams still work, remove dead ones, reorder them, and **export as an .m3u file** (iPhone). You can also import an .m3u file.
- **Sources**: turn the built-in playlists on or off (US, News, Movies, Kids), or add any M3U URL.

## Build it (Mac with Xcode 15 or newer)

1. Install XcodeGen: `brew install xcodegen`
2. In this folder, run: `xcodegen generate`
3. Open `FreeTV.xcodeproj`.
4. For each target (FreeTV-iOS, FreeTV-tvOS), go to **Signing & Capabilities** and pick your Team. A free Apple ID works.
5. **iPhone:** plug it in, select it as the run destination, and press Run.
   **Apple TV:** on the TV, open Settings > Remotes and Devices > Remote App and Devices. In Xcode, open Window > Devices and Simulators, pair the Apple TV, select it, and press Run.

If you sign with a free Apple ID, the app expires after 7 days and you have to press Run again. A paid developer account ($99/yr) extends that to 1 year.

## Getting your iPhone playlist onto the Apple TV

My Playlist is saved separately on each device. To use the list you built on your iPhone:
1. On the iPhone, go to My Playlist > Export M3U Playlist and save the file to your GitHub repo or a Gist.
2. Copy the file's **raw** URL.
3. On the Apple TV, go to Sources > Add a Playlist URL and paste it.

## Notes

- Streams in public lists go down without warning. Run "Check Which Streams Work" now and then.
- Plain-http streams are allowed so more channels play. That setting is fine for personal sideloading, but the App Store would question it.
- Use only free, legally provided streams.
