import Foundation

/// Why a pasted link was not saved.
public enum PastedLinkError: Error, Equatable, Sendable {
    case empty
    case tooLong
    case notALink
    /// A real link, but not Instagram, TikTok or YouTube.
    case unsupportedPlatform

    /// A short line that is safe to show.
    public var message: String {
        switch self {
        case .empty: return "Paste a link first."
        case .tooLong: return "That link is too long."
        case .notALink: return "That does not look like a link."
        case .unsupportedPlatform: return "Quiblee takes Instagram, TikTok and YouTube links."
        }
    }
}

/// Checks a link the person pasted by hand, with the same parser the share sheet uses.
public enum PastedLink {
    public static let maxLength = 2048
    public static let maxNoteLength = 200
    public static let supportedPlatforms: Set<ReelPlatform> = [.instagram, .tiktok, .youtube]

    public static func validate(_ text: String) -> Result<ParsedReelLink, PastedLinkError> {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .failure(.empty) }
        guard trimmed.count <= maxLength else { return .failure(.tooLong) }
        guard let link = ReelURLParser.parse(trimmed) else { return .failure(.notALink) }
        guard supportedPlatforms.contains(link.platform) else { return .failure(.unsupportedPlatform) }
        return .success(link)
    }

    /// The first non-empty line of the note, trimmed and capped, or nil when there is none.
    public static func cleanNote(_ note: String) -> String? {
        let line = note
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first { !$0.isEmpty }
        guard let line else { return nil }
        return String(line.prefix(maxNoteLength))
    }
}
