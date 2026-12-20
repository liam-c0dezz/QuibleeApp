import Foundation

public struct ParsedReelLink: Equatable, Sendable {
    public let url: String
    public let platform: ReelPlatform
    public let externalId: String?

    public init(url: String, platform: ReelPlatform, externalId: String?) {
        self.url = url
        self.platform = platform
        self.externalId = externalId
    }
}

/// Turns whatever the share sheet hands over (a URL, or text with a URL inside it)
/// into one clean link with its platform and video id.
public enum ReelURLParser {
    private static let trackingKeys: Set<String> = [
        "igsh", "igshid", "ig_rid", "si", "feature", "is_from_webapp", "sender_device",
        "_r", "_t", "share_app_id", "share_item_id", "share_link_id", "social_sharing", "pp"
    ]

    public static func parse(_ text: String) -> ParsedReelLink? {
        guard let candidate = firstLink(in: text),
              var components = URLComponents(string: candidate),
              let rawHost = components.host?.lowercased() else { return nil }

        let host = rawHost.hasPrefix("www.") ? String(rawHost.dropFirst(4)) : rawHost
        guard host.contains(".") else { return nil }

        components.scheme = "https"
        components.fragment = nil
        let kept = (components.queryItems ?? []).filter { item in
            let name = item.name.lowercased()
            return !trackingKeys.contains(name) && !name.hasPrefix("utm_")
        }
        components.queryItems = kept.isEmpty ? nil : kept

        let platform = platform(forHost: host)
        let segments = components.path.split(separator: "/").map(String.init)
        let externalId = externalId(platform: platform, host: host, segments: segments, query: kept)

        guard let clean = components.string else { return nil }
        return ParsedReelLink(url: clean, platform: platform, externalId: externalId)
    }

    public static func platform(forHost host: String) -> ReelPlatform {
        if host == "instagram.com" || host.hasSuffix(".instagram.com") || host == "instagr.am" {
            return .instagram
        }
        if host == "tiktok.com" || host.hasSuffix(".tiktok.com") {
            return .tiktok
        }
        if host == "youtube.com" || host.hasSuffix(".youtube.com") || host == "youtu.be" {
            return .youtube
        }
        return .other
    }

    static func firstLink(in text: String) -> String? {
        let tokens = text.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        if let explicit = tokens.first(where: { $0.lowercased().hasPrefix("http://") || $0.lowercased().hasPrefix("https://") }) {
            return trimPunctuation(explicit)
        }
        let knownHosts = ["instagram.com", "instagr.am", "tiktok.com", "youtube.com", "youtu.be"]
        if let bare = tokens.first(where: { token in knownHosts.contains { token.lowercased().contains($0) } }) {
            return "https://" + trimPunctuation(bare)
        }
        return nil
    }

    private static func trimPunctuation(_ token: String) -> String {
        token.trimmingCharacters(in: CharacterSet(charactersIn: ".,;:!?)]}>\"'"))
    }

    private static func externalId(
        platform: ReelPlatform, host: String, segments: [String], query: [URLQueryItem]
    ) -> String? {
        switch platform {
        case .instagram:
            return value(after: ["reel", "reels", "p", "tv"], in: segments)
        case .tiktok:
            if let id = value(after: ["video", "photo"], in: segments) { return id }
            // Short links (vm.tiktok.com/XXXX, tiktok.com/t/XXXX) only carry a share code.
            if let code = value(after: ["t"], in: segments) { return code }
            return host == "tiktok.com" ? nil : segments.first
        case .youtube:
            if host == "youtu.be" { return segments.first }
            if let id = value(after: ["shorts", "embed", "live"], in: segments) { return id }
            return query.first { $0.name == "v" }?.value
        case .other:
            return nil
        }
    }

    private static func value(after markers: [String], in segments: [String]) -> String? {
        guard let index = segments.firstIndex(where: { markers.contains($0.lowercased()) }),
              segments.indices.contains(index + 1) else { return nil }
        let value = segments[index + 1]
        return value.isEmpty ? nil : value
    }
}
