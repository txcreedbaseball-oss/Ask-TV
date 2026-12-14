import SwiftUI
import AVKit
import UniformTypeIdentifiers

// MARK: - Channels

struct ChannelBrowser: View {
    @EnvironmentObject private var store: PlaylistStore
    @State private var search = ""
    @State private var category = "All"
    @State private var playing: Channel?

    private var filtered: [Channel] {
        store.channels.filter {
            (category == "All" || $0.group == category) &&
            (search.isEmpty || $0.name.localizedCaseInsensitiveContains(search))
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Category", selection: $category) {
                        Text("All").tag("All")
                        ForEach(store.groups, id: \.self) { Text($0).tag($0) }
                    }
                }

                if store.isLoading && store.channels.isEmpty {
                    HStack { Spacer(); ProgressView("Loading channels…"); Spacer() }
                        .listRowBackground(Color.clear)
                }

                ForEach(store.errors, id: \.self) { error in
                    Label(error, systemImage: "exclamationmark.triangle")
                        .font(.footnote)
                        .foregroundStyle(.orange)
                }

                if !filtered.isEmpty {
                    Section("\(filtered.count) Channels") {
                        ForEach(filtered) { channel in
                            ChannelRow(channel: channel) { playing = channel }
                        }
                    }
                }
            }
            .navigationTitle("Channels")
            .searchable(text: $search, prompt: "Search channels")
            .refreshable { await store.refresh() }
            .overlay {
                if !store.isLoading && store.channels.isEmpty {
                    ContentUnavailableView("No Channels",
                                           systemImage: "tv.slash",
                                           description: Text("Turn on a source in the Sources tab."))
                }
            }
        }
        .playerCover(item: $playing)
    }
}

// MARK: - Row

struct ChannelRow: View {
    @EnvironmentObject private var store: PlaylistStore
    let channel: Channel
    var isDead = false
    let play: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            Button(action: play) {
                HStack(spacing: 14) {
                    ChannelLogo(url: channel.logo)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(channel.name)
                            .font(.body.weight(.medium))
                            .lineLimit(1)
                        Text(channel.group)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                    if isDead {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                            .accessibilityLabel("Stream not responding")
                    }
                }
                .contentShape(Rectangle())
            }
            #if os(iOS)
            .buttonStyle(.borderless)
            .tint(.primary)

            Button { store.toggleFavorite(channel) } label: {
                Image(systemName: store.isFavorite(channel) ? "star.fill" : "star")
                    .foregroundStyle(store.isFavorite(channel) ? .yellow : .secondary)
                    .imageScale(.large)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(store.isFavorite(channel) ? "Remove from My Playlist" : "Add to My Playlist")
            #endif
        }
        .contextMenu {
            Button { store.toggleFavorite(channel) } label: {
                if store.isFavorite(channel) {
                    Label("Remove from My Playlist", systemImage: "star.slash")
                } else {
                    Label("Add to My Playlist", systemImage: "star")
                }
            }
        }
    }
}

struct ChannelLogo: View {
    let url: String?

    #if os(tvOS)
    private let size = CGSize(width: 120, height: 68)
    #else
    private let size = CGSize(width: 64, height: 40)
    #endif

    var body: some View {
        AsyncImage(url: url.flatMap(URL.init(string:))) { phase in
            if let image = phase.image {
                image.resizable().scaledToFit().padding(4)
            } else {
                Image(systemName: "tv")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: size.width, height: size.height)
        .background(.quaternary, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

// MARK: - My Playlist

struct MyPlaylistView: View {
    @EnvironmentObject private var store: PlaylistStore
    @State private var playing: Channel?
    #if os(iOS)
    @State private var importing = false
    @State private var message: String?
    #endif

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        Task { await store.checkFavorites() }
                    } label: {
                        Label(store.isChecking ? "Checking Streams…" : "Check Which Streams Work",
                              systemImage: "checkmark.circle")
                    }
                    .disabled(store.isChecking || store.favorites.isEmpty)

                    if !store.deadURLs.isEmpty {
                        Button(role: .destructive) { store.removeDead() } label: {
                            Label("Remove \(store.deadURLs.count) Dead Streams", systemImage: "trash")
                        }
                    }

                    #if os(iOS)
                    ShareLink(item: store.exportFileURL()) {
                        Label("Export M3U Playlist", systemImage: "square.and.arrow.up")
                    }
                    .disabled(store.favorites.isEmpty)

                    Button { importing = true } label: {
                        Label("Import M3U File", systemImage: "square.and.arrow.down")
                    }
                    #endif
                }

                if !store.favorites.isEmpty {
                    Section("\(store.favorites.count) Channels") {
                        ForEach(store.favorites) { channel in
                            ChannelRow(channel: channel, isDead: store.deadURLs.contains(channel.url)) {
                                playing = channel
                            }
                        }
                        #if os(iOS)
                        .onDelete { store.favorites.remove(atOffsets: $0) }
                        .onMove { store.favorites.move(fromOffsets: $0, toOffset: $1) }
                        #endif
                    }
                }
            }
            .navigationTitle("My Playlist")
            .overlay {
                if store.favorites.isEmpty {
                    ContentUnavailableView("Your Playlist Is Empty",
                                           systemImage: "star",
                                           description: Text("Star channels to build your own M3U playlist."))
                }
            }
            #if os(iOS)
            .toolbar { EditButton() }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.item]) { result in
                guard case .success(let url) = result else { return }
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                if let text = try? String(contentsOf: url, encoding: .utf8) {
                    message = "Added \(store.importM3U(text: text)) channels."
                } else {
                    message = "Couldn't read that file."
                }
            }
            .alert(message ?? "", isPresented: Binding(get: { message != nil },
                                                       set: { if !$0 { message = nil } })) {
                Button("OK", role: .cancel) {}
            }
            #endif
        }
        .playerCover(item: $playing)
    }
}

// MARK: - Sources

struct SourcesView: View {
    @EnvironmentObject private var store: PlaylistStore
    @State private var name = ""
    @State private var url = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach($store.sources) { $source in
                        Toggle(isOn: $source.enabled) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(source.name)
                                Text(source.url)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                    }
                    #if os(iOS)
                    .onDelete { store.sources.remove(atOffsets: $0) }
                    #endif
                } header: {
                    Text("Playlists")
                } footer: {
                    Text("Channels from every playlist that's turned on appear in Channels. Pull down there to reload.")
                }

                Section("Add a Playlist URL") {
                    TextField("Name", text: $name)
                    TextField("https://example.com/playlist.m3u", text: $url)
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.URL)
                        .autocorrectionDisabled()
                        #endif
                    Button("Add Playlist") {
                        store.sources.append(PlaylistSource(name: name.isEmpty ? "Custom" : name,
                                                            url: url.trimmingCharacters(in: .whitespaces)))
                        name = ""
                        url = ""
                    }
                    .disabled(URL(string: url.trimmingCharacters(in: .whitespaces))?.scheme == nil)
                }

                Section {
                    Button(store.isLoading ? "Loading…" : "Reload Channels") {
                        Task { await store.refresh() }
                    }
                    .disabled(store.isLoading)
                    Button("Restore Default Playlists") { store.sources = PlaylistStore.defaultSources }
                }
            }
            .navigationTitle("Sources")
        }
    }
}

// MARK: - Player

struct PlayerView: UIViewControllerRepresentable {
    let channel: Channel

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        var headers: [String: String] = [:]
        if let ua = channel.userAgent { headers["User-Agent"] = ua }
        if let ref = channel.referrer { headers["Referer"] = ref }
        let url = URL(string: channel.url) ?? URL(string: "about:blank")!
        let asset = AVURLAsset(url: url,
                               options: headers.isEmpty ? nil : ["AVURLAssetHTTPHeaderFieldsKey": headers])
        let player = AVPlayer(playerItem: AVPlayerItem(asset: asset))
        let controller = AVPlayerViewController()
        controller.player = player
        player.play()
        return controller
    }

    func updateUIViewController(_ controller: AVPlayerViewController, context: Context) {}

    static func dismantleUIViewController(_ controller: AVPlayerViewController, coordinator: ()) {
        controller.player?.pause()
    }
}

extension View {
    func playerCover(item: Binding<Channel?>) -> some View {
        fullScreenCover(item: item) { channel in
            ZStack(alignment: .topTrailing) {
                Color.black.ignoresSafeArea()
                PlayerView(channel: channel).ignoresSafeArea()
                #if os(iOS)
                Button { item.wrappedValue = nil } label: {
                    Image(systemName: "xmark")
                        .font(.headline)
                        .padding(12)
                        .background(.ultraThinMaterial, in: Circle())
                }
                .tint(.white)
                .padding()
                .accessibilityLabel("Close")
                #endif
            }
            #if os(tvOS)
            .onExitCommand { item.wrappedValue = nil }
            #endif
        }
    }
}
