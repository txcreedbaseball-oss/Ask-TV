import Foundation

struct Channel: Identifiable, Hashable, Codable {
    var id: String { url }
    var name: String
    var url: String
    var logo: String?
    var group: String
    var tvgID: String?
    var userAgent: String?
    var referrer: String?
}

struct PlaylistSource: Identifiable, Hashable, Codable {
    var id = UUID()
    var name: String
    var url: String
    var enabled: Bool = true
}

/// Reads and writes standard M3U / M3U8 playlists.
enum M3U {
    static func parse(_ text: String) -> [Channel] {
        var result: [Channel] = []
        var pending: (name: String, attrs: [String: String])?
        var userAgent: String?
        var referrer: String?

        for raw in text.components(separatedBy: .newlines) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { continue }

            if line.hasPrefix("#EXTINF") {
                pending = parseInfo(line)
                userAgent = nil
                referrer = nil
            } else if line.hasPrefix("#EXTVLCOPT:") {
                let opt = String(line.dropFirst("#EXTVLCOPT:".count))
                if let v = value(opt, key: "http-user-agent=") { userAgent = v }
                if let v = value(opt, key: "http-referrer=") { referrer = v }
            } else if line.hasPrefix("#") {
                continue
            } else if let info = pending {
                let rawGroup = info.attrs["group-title"] ?? ""
                let group = rawGroup.split(separator: ";").first.map(String.init) ?? ""
                result.append(Channel(
                    name: info.name,
                    url: line,
                    logo: nonEmpty(info.attrs["tvg-logo"]),
                    group: group.isEmpty ? "Other" : group,
                    tvgID: nonEmpty(info.attrs["tvg-id"]),
                    userAgent: userAgent ?? nonEmpty(info.attrs["http-user-agent"]),
                    referrer: referrer ?? nonEmpty(info.attrs["http-referrer"])
                ))
                pending = nil
            }
        }
        return result
    }

    static func export(_ channels: [Channel]) -> String {
        var out = "#EXTM3U\n"
        for c in channels {
            var attrs = ""
            if let id = c.tvgID { attrs += " tvg-id=\"\(id)\"" }
            if let logo = c.logo { attrs += " tvg-logo=\"\(logo)\"" }
            attrs += " group-title=\"\(c.group)\""
            out += "#EXTINF:-1\(attrs),\(c.name)\n"
            if let ua = c.userAgent { out += "#EXTVLCOPT:http-user-agent=\(ua)\n" }
            if let ref = c.referrer { out += "#EXTVLCOPT:http-referrer=\(ref)\n" }
            out += c.url + "\n"
        }
        return out
    }

    private static let attrRegex = try! NSRegularExpression(pattern: #"([A-Za-z0-9_-]+)="([^"]*)""#)

    private static func parseInfo(_ line: String) -> (name: String, attrs: [String: String]) {
        var attrs: [String: String] = [:]
        let ns = line as NSString
        for m in attrRegex.matches(in: line, range: NSRange(location: 0, length: ns.length)) {
            attrs[ns.substring(with: m.range(at: 1)).lowercased()] = ns.substring(with: m.range(at: 2))
        }
        // Channel name is everything after the first comma that follows the attributes.
        let start = line.lastIndex(of: "\"") ?? line.startIndex
        var name = ""
        if let comma = line[start...].firstIndex(of: ",") {
            name = String(line[line.index(after: comma)...]).trimmingCharacters(in: .whitespaces)
        }
        if name.isEmpty { name = attrs["tvg-name"] ?? "Unnamed" }
        return (name, attrs)
    }

    private static func value(_ s: String, key: String) -> String? {
        s.hasPrefix(key) ? String(s.dropFirst(key.count)) : nil
    }

    private static func nonEmpty(_ s: String?) -> String? {
        guard let s, !s.isEmpty else { return nil }
        return s
    }
}
