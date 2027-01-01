import Foundation

/// Local JSON persistence and export/import backup (no paid iCloud/CloudKit entitlement required).
final class WorkspaceStore {
    private let fileURL: URL

    init(fileURL: URL? = nil) {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            self.fileURL = base.appendingPathComponent("DevDeck", isDirectory: true)
                .appendingPathComponent("workspace.json")
        }
    }

    func load() -> WorkspaceBackup {
        guard let data = try? Data(contentsOf: fileURL),
              let backup = try? Self.decode(data) else {
            return WorkspaceBackup()
        }
        return backup
    }

    func save(_ backup: WorkspaceBackup) {
        guard let data = try? Self.encode(backup) else { return }
        let dir = fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try? data.write(to: fileURL, options: [.atomic])
    }

    static func encode(_ backup: WorkspaceBackup) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(backup)
    }

    static func decode(_ data: Data) throws -> WorkspaceBackup {
        try JSONDecoder().decode(WorkspaceBackup.self, from: data)
    }
}
