import Foundation
import Observation
import UniformTypeIdentifiers
import QuibleeCore

/// What the share sheet card is doing.
enum ShareStage: Equatable {
    case reading
    case ready(ParsedReelLink)
    case saved(ParsedReelLink)
    case failed(String)
}

/// Reads what the other app handed over and saves it for Quiblee.
///
/// In plain logic:
/// 1. Instagram, TikTok and YouTube share a link (sometimes with text around it), never the video.
/// 2. Find the link, clean it, and work out the platform.
/// 3. Write it into the shared inbox folder. That write works with no network and with the
///    main app closed, so a shared reel is never lost.
/// 4. The app picks it up the next time it opens and asks the quiz.
@MainActor
@Observable
final class ShareModel {
    private(set) var stage: ShareStage = .reading
    /// 0 ... 100, from the "how much does this matter" slider on the card.
    var importanceHint: Double = 50
    var note: String = ""

    private var rawText = ""
    private let queue: InboxQueue?

    init(queue: InboxQueue? = .shared()) {
        self.queue = queue
    }

    var link: ParsedReelLink? {
        switch stage {
        case .ready(let link), .saved(let link): return link
        case .reading, .failed: return nil
        }
    }

    func load(from context: NSExtensionContext?) async {
        guard let text = await Self.sharedText(from: context) else {
            stage = .failed("Nothing to save here. Share a reel, a TikTok or a Short.")
            return
        }
        rawText = text
        guard let link = ReelURLParser.parse(text) else {
            stage = .failed("That share did not include a link.")
            return
        }
        stage = .ready(link)
    }

    /// Saves the link. Returns true when it is safely in the inbox.
    @discardableResult
    func save() -> Bool {
        guard case .ready(let link) = stage else { return false }
        guard let queue else {
            stage = .failed("Quiblee is not set up on this phone yet. Open the app once, then share again.")
            return false
        }
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let item = InboxItem(
            rawText: rawText, url: link.url, platform: link.platform, externalId: link.externalId,
            importanceHint: Int(importanceHint.rounded()), note: trimmed.isEmpty ? nil : trimmed
        )
        do {
            try queue.enqueue(item)
            stage = .saved(link)
            return true
        } catch {
            stage = .failed("Could not save it. Free up some space and try again.")
            return false
        }
    }

    /// Collects every piece of text and every URL in the shared items, URLs first.
    static func sharedText(from context: NSExtensionContext?) async -> String? {
        let items = (context?.inputItems as? [NSExtensionItem]) ?? []
        var links: [String] = []
        var texts: [String] = []

        for item in items {
            if let text = item.attributedContentText?.string, !text.isEmpty {
                texts.append(text)
            }
            for provider in item.attachments ?? [] {
                if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
                    let value = try? await provider.loadItem(forTypeIdentifier: UTType.url.identifier)
                    if let url = value as? URL {
                        links.append(url.absoluteString)
                    } else if let string = value as? String {
                        links.append(string)
                    }
                } else if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
                    let value = try? await provider.loadItem(forTypeIdentifier: UTType.plainText.identifier)
                    if let string = value as? String {
                        texts.append(string)
                    }
                }
            }
        }

        let combined = (links + texts).joined(separator: " ")
        return combined.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : combined
    }
}
