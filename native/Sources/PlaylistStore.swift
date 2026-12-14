import Foundation

@MainActor
final class PlaylistStore: ObservableObject {
    /// Free, publicly available channel lists maintained by the iptv-org project.
    static let defaultSources: [PlaylistSource] = [
        PlaylistSource(name: "United States", url: "https://iptv-org.github.io/iptv/countries/us.m3u"),
        PlaylistSource(name: "News", url: "https://iptv-org.github.io/iptv/categories/news.m3u", enabled: false),
        PlaylistSource(name: "Movies", url: "https://iptv-org.github.io/iptv/categories/movies.m3u", enabled: false),
        PlaylistSource(name: "Kids", url: "https://iptv-org.github.io/iptv/categories/kids.m3u", enabled: false),
    ]

    @Published var sources: [PlaylistSource] { didSet { Self.save(sources, key: "sources") } }
    @Published var favorites: [Channel] { didSet { Self.save(favorites, key: "favorites") } }
    @Published private(set) var channels: [Channel] = []
    @Published private(set) var isLoading = false
    @Published private(set) var errors: [String] = []
    @Published private(set) var isChecking = false
    @Published var deadURLs: Set<String> = []

    init() {
        sources = Self.load(key: "sources") ?? Self.defaultSources
        favorites = Self.load(key: "favorites") ?? []
    }

    var groups: [String] { Array(Set(channels.map(\.group))).sorted() }

    // MARK: Loading

    func refresh() async {
        isLoading = true
        errors = []
        defer { isLoading = false }

        var merged: [Channel] = []
        var seen = Set<String>()
        var failures: [String] = []

        await withTaskGroup(of: (String, Result<[Channel], Error>).self) { group in
            for source in sources where source.enabled {
                group.addTask { (source.name, await Self.fetch(source.url)) }
            }
            for await (name, result) in group {
                switch result {
                case .success(let list):
                    for c in list where seen.insert(c.url).inserted { merged.append(c) }
                case .failure(let error):
                    failures.append("\(name): \(error.localizedDescription)")
                }
            }
        }
        errors = failures
        channels = merged.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    nonisolated static func fetch(_ string: String) async -> Result<[Channel], Error> {
        do {
            guard let url = URL(string: string) else { throw URLError(.badURL) }
            let (data, response) = try await URLSession.shared.data(from: url)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                throw URLError(.badServerResponse)
            }
            return .success(M3U.parse(String(decoding: data, as: UTF8.self)))
        } catch {
            return .failure(error)
        }
    }

    // MARK: My Playlist

    func isFavorite(_ c: Channel) -> Bool { favorites.contains { $0.url == c.url } }

    func toggleFavorite(_ c: Channel) {
        if let i = favorites.firstIndex(where: { $0.url == c.url }) {
            favorites.remove(at: i)
        } else {
            favorites.append(c)
        }
    }

    /// Adds every channel from an M3U file to My Playlist. Returns how many were new.
    func importM3U(text: String) -> Int {
        var updated = favorites
        var added = 0
        for c in M3U.parse(text) where !updated.contains(where: { $0.url == c.url }) {
            updated.append(c)
            added += 1
        }
        favorites = updated
        return added
    }

    /// Writes My Playlist to a temporary .m3u file for sharing.
    func exportFileURL() -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("My Playlist.m3u")
        try? M3U.export(favorites).write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    func checkFavorites() async {
        isChecking = true
        defer { isChecking = false }
        var dead = Set<String>()
        await withTaskGroup(of: (String, Bool).self) { group in
            for c in favorites { group.addTask { (c.url, await Self.isAlive(c)) } }
            for await (url, ok) in group {
                if !ok { dead.insert(url) }
            }
        }
        deadURLs = dead
    }

    func removeDead() {
        favorites.removeAll { deadURLs.contains($0.url) }
        deadURLs = []
    }

    nonisolated static func isAlive(_ c: Channel) async -> Bool {
        guard let url = URL(string: c.url) else { return false }
        var request = URLRequest(url: url, timeoutInterval: 10)
        request.setValue("bytes=0-2047", forHTTPHeaderField: "Range")
        if let ua = c.userAgent { request.setValue(ua, forHTTPHeaderField: "User-Agent") }
        if let ref = c.referrer { request.setValue(ref, forHTTPHeaderField: "Referer") }
        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else { return true }
            return (200..<400).contains(http.statusCode)
        } catch {
            return false
        }
    }

    // MARK: Persistence

    private static func save<T: Encodable>(_ value: T, key: String) {
        if let data = try? JSONEncoder().encode(value) { UserDefaults.standard.set(data, forKey: key) }
    }

    private static func load<T: Decodable>(key: String) -> T? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }
}
