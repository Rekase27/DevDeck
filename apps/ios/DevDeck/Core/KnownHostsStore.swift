import CryptoKit
import Foundation

struct KnownHostRecord: Codable, Equatable {
    let hostPort: String
    let keyType: String
    let sha256Fingerprint: String
}

enum HostTrustResult: Equatable {
    case trusted
    case newHost(fingerprint: String)
    case mismatch(expected: String, actual: String)
}

/// Trust-On-First-Use (TOFU) SHA-256 SSH host-key store.
/// Never silently accepts a changed host key.
final class KnownHostsStore {
    private var records: [String: KnownHostRecord] = [:]
    private let fileURL: URL?

    init(fileURL: URL? = nil, persist: Bool = true) {
        if let fileURL {
            self.fileURL = fileURL
        } else if persist {
            let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            self.fileURL = base.appendingPathComponent("DevDeck", isDirectory: true)
                .appendingPathComponent("known_hosts.json")
        } else {
            self.fileURL = nil
        }
        load()
    }

    func verify(host: String, port: Int, keyType: String, keyData: Data) -> HostTrustResult {
        let id = Self.hostKeyId(host: host, port: port)
        let fp = Self.sha256Fingerprint(keyData)
        guard let existing = records[id] else {
            return .newHost(fingerprint: fp)
        }
        if existing.sha256Fingerprint == fp && existing.keyType == keyType {
            return .trusted
        }
        return .mismatch(expected: existing.sha256Fingerprint, actual: fp)
    }

    @discardableResult
    func pin(host: String, port: Int, keyType: String, keyData: Data) -> String {
        let fp = Self.sha256Fingerprint(keyData)
        pinFingerprint(host: host, port: port, keyType: keyType, fingerprint: fp)
        return fp
    }

    func pinFingerprint(host: String, port: Int, keyType: String, fingerprint: String) {
        let id = Self.hostKeyId(host: host, port: port)
        records[id] = KnownHostRecord(hostPort: id, keyType: keyType, sha256Fingerprint: fingerprint)
        save()
    }

    private func load() {
        guard let fileURL, let data = try? Data(contentsOf: fileURL),
              let list = try? JSONDecoder().decode([KnownHostRecord].self, from: data) else {
            return
        }
        records = Dictionary(uniqueKeysWithValues: list.map { ($0.hostPort, $0) })
    }

    private func save() {
        guard let fileURL, let data = try? JSONEncoder().encode(Array(records.values)) else { return }
        try? FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: fileURL, options: [.atomic])
    }

    static func hostKeyId(host: String, port: Int) -> String {
        "\(host.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()):\(port)"
    }

    static func sha256Fingerprint(_ data: Data) -> String {
        let digest = SHA256.hash(data: data)
        let b64 = Data(digest).base64EncodedString().replacingOccurrences(of: "=", with: "")
        return "SHA256:\(b64)"
    }
}
