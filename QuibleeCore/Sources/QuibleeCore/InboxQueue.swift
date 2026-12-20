import Foundation

/// One link handed over by the share sheet, waiting for the app to pick it up.
public struct InboxItem: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var rawText: String
    public var url: String
    public var platform: ReelPlatform
    public var externalId: String?
    /// 0-100, set when the person rates the reel inside the share sheet.
    public var importanceHint: Int?
    public var note: String?
    public var receivedAt: Date

    public init(
        id: UUID = UUID(), rawText: String, url: String, platform: ReelPlatform,
        externalId: String? = nil, importanceHint: Int? = nil, note: String? = nil,
        receivedAt: Date = Date()
    ) {
        self.id = id
        self.rawText = rawText
        self.url = url
        self.platform = platform
        self.externalId = externalId
        self.importanceHint = importanceHint
        self.note = note
        self.receivedAt = receivedAt
    }

    enum CodingKeys: String, CodingKey {
        case id, url, platform, note
        case rawText = "raw_text"
        case externalId = "external_id"
        case importanceHint = "importance_hint"
        case receivedAt = "received_at"
    }

    public init?(sharedText: String, importanceHint: Int? = nil, note: String? = nil) {
        guard let link = ReelURLParser.parse(sharedText) else { return nil }
        self.init(
            rawText: sharedText, url: link.url, platform: link.platform,
            externalId: link.externalId, importanceHint: importanceHint, note: note
        )
    }
}

/// A folder of small JSON files, one per shared link.
///
/// The share extension writes here; the app reads and clears it. Both reach the same folder
/// through the App Group container, so a shared reel is never lost, even with no network and
/// even if the app is not running. Each write is atomic, so a half-written file is never read.
public struct InboxQueue: Sendable {
    public static let appGroup = "group.app.quiblee"
    public static let folderName = "Inbox"

    public let directory: URL

    public init(directory: URL) {
        self.directory = directory
    }

    /// The queue inside the shared App Group container, or nil when the group is not set up.
    public static func shared(fileManager: FileManager = .default) -> InboxQueue? {
        #if canImport(Darwin)
        guard let container = fileManager.containerURL(forSecurityApplicationGroupIdentifier: appGroup) else {
            return nil
        }
        return InboxQueue(directory: container.appendingPathComponent(folderName, isDirectory: true))
        #else
        return nil
        #endif
    }

    public func enqueue(_ item: InboxItem) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let data = try QuibleeJSON.encoder().encode(item)
        try data.write(to: fileURL(for: item.id), options: .atomic)
    }

    /// Everything waiting, oldest first. Files that cannot be read are skipped, not deleted.
    public func pending() throws -> [InboxItem] {
        let manager = FileManager.default
        guard manager.fileExists(atPath: directory.path) else { return [] }
        let files = try manager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        let decoder = QuibleeJSON.decoder()
        let items = files
            .filter { $0.pathExtension == "json" }
            .compactMap { file -> InboxItem? in
                guard let data = try? Data(contentsOf: file) else { return nil }
                return try? decoder.decode(InboxItem.self, from: data)
            }
        return items.sorted { $0.receivedAt < $1.receivedAt }
    }

    public func remove(id: UUID) throws {
        let file = fileURL(for: id)
        guard FileManager.default.fileExists(atPath: file.path) else { return }
        try FileManager.default.removeItem(at: file)
    }

    public var count: Int {
        (try? pending().count) ?? 0
    }

    private func fileURL(for id: UUID) -> URL {
        directory.appendingPathComponent(id.uuidString).appendingPathExtension("json")
    }
}
