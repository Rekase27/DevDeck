import Foundation

enum TabType: String, Codable, CaseIterable {
    case remoteIDE
    case browser
    case privateBrowser
    case ssh
    case atlasPWA
}

struct BrowserTab: Identifiable, Codable, Equatable {
    var id: String = UUID().uuidString
    var title: String
    var url: String = ""
    var type: TabType
    var sshProfileId: String? = nil
    var isPinned: Bool = false
}

struct SavedServer: Identifiable, Codable, Equatable {
    var id: String = UUID().uuidString
    var name: String
    var url: String
    var provider: String = "code-server"
}

enum SshAuthType: String, Codable, CaseIterable {
    case password
    case privateKey
}

struct SshProfile: Identifiable, Codable, Equatable {
    var id: String = UUID().uuidString
    var name: String
    var host: String
    var port: Int = 22
    var username: String
    var authType: SshAuthType = .privateKey
}

struct CodespaceInfo: Identifiable, Codable, Equatable {
    var id: String { name }
    var name: String
    var displayName: String
    var repository: String
    var state: String
    var webUrl: String
}

struct BookmarkItem: Identifiable, Codable, Equatable {
    var id: String = UUID().uuidString
    var title: String
    var url: String
}

struct HistoryItem: Identifiable, Codable, Equatable {
    var id: String = UUID().uuidString
    var title: String
    var url: String
    var visitedAtIso: String
}

struct AppSettings: Codable, Equatable {
    var atlasPwaUrl: String = ""
    var atlasVaultRepo: String = ""
    var atlasVaultBranch: String = "main"
    var atlasClipFolder: String = "DevDeck"
    var keepScreenAwake: Bool = true
    var biometricLockEnabled: Bool = false
    var aiEndpointUrl: String = ""
    var aiModelName: String = ""
}

struct WorkspaceBackup: Codable, Equatable {
    var version: Int = 1
    var servers: [SavedServer] = []
    var sshProfiles: [SshProfile] = []
    var bookmarks: [BookmarkItem] = []
    var history: [HistoryItem] = []
    var settings: AppSettings = AppSettings()
}

struct ConsoleLogItem: Identifiable, Equatable {
    var id: Int
    var timestamp: String
    var level: String
    var message: String
    var source: String?
}

struct NetworkLogItem: Identifiable, Equatable {
    var id: Int
    var timestamp: String
    var method: String
    var url: String
    var status: Int
    var ok: Bool
    var durationMs: Int
    var responsePreview: String
    var error: String?
}

struct StorageEntryItem: Identifiable, Equatable {
    var id: String { key }
    var key: String
    var value: String
}

struct InspectorState: Equatable {
    var enabled: Bool = false
    var picking: Bool = false
    var selectedSelector: String?
    var selectedTag: String?
    var computedStyles: [String: String] = [:]
    var domSummary: String = ""
    var consoleLogs: [ConsoleLogItem] = []
    var networkLogs: [NetworkLogItem] = []
    var localStorage: [StorageEntryItem] = []
    var sessionStorage: [StorageEntryItem] = []
    var cookies: [StorageEntryItem] = []
    var lastReplOutput: String?
    var lastAgentBundle: String?
}

struct HostKeyPrompt: Identifiable {
    let id = UUID()
    let host: String
    let port: Int
    let keyType: String
    let fingerprint: String
    let expectedFingerprint: String?
    let isMismatch: Bool
    let onDecision: (Bool) -> Void
}

enum SideDrawerMode: Equatable {
    case none
    case inspector
    case ai
    case atlas
}
