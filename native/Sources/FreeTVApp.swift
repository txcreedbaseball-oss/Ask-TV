import SwiftUI
import AVFoundation

@main
struct FreeTVApp: App {
    @StateObject private var store = PlaylistStore()

    init() {
        // Play sound even when the iPhone's silent switch is on.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .task { if store.channels.isEmpty { await store.refresh() } }
        }
    }
}

struct ContentView: View {
    var body: some View {
        TabView {
            ChannelBrowser()
                .tabItem { Label("Channels", systemImage: "tv") }
            MyPlaylistView()
                .tabItem { Label("My Playlist", systemImage: "star") }
            SourcesView()
                .tabItem { Label("Sources", systemImage: "antenna.radiowaves.left.and.right") }
        }
    }
}
