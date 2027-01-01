import Foundation

struct VaultNoteSummary: Identifiable, Equatable {
    var id: String { path }
    let path: String
    let title: String
    let sha: String
}

enum AtlasVaultError: LocalizedError, Equatable {
    case invalidRepoFormat
    case forbiddenPath(String)
    case httpError(Int)
    case decodeFailed

    var errorDescription: String? {
        switch self {
        case .invalidRepoFormat: return "Vault repository must be in owner/repo format."
        case .forbiddenPath(let msg): return msg
        case .httpError(let code): return "GitHub vault request failed (HTTP \(code))."
        case .decodeFailed: return "Failed to decode vault note content."
        }
    }
}

/// Strictly additive-only GitHub Vault connector for ATLAS.
/// Never exposes delete or rename operations, and refuses writes to .atlas/, .trash/, or traversal paths.
final class AtlasVaultService {
    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    static func parseOwnerRepo(_ raw: String) throws -> (owner: String, repo: String) {
        var cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        for prefix in ["https://github.com/", "http://github.com/"] {
            if cleaned.hasPrefix(prefix) { cleaned.removeFirst(prefix.count) }
        }
        if cleaned.hasSuffix(".git") { cleaned.removeLast(4) }
        cleaned = cleaned.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let parts = cleaned.split(separator: "/").map(String.init)
        guard parts.count == 2, !parts[0].isEmpty, !parts[1].isEmpty else {
            throw AtlasVaultError.invalidRepoFormat
        }
        return (parts[0], parts[1])
    }

    static func validateVaultPath(_ rawPath: String) throws -> String {
        let trimmed = rawPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw AtlasVaultError.forbiddenPath("Vault path cannot be empty.") }
        guard !trimmed.hasPrefix("/") else { throw AtlasVaultError.forbiddenPath("Vault path must be relative.") }
        guard !trimmed.contains("\\") else { throw AtlasVaultError.forbiddenPath("Vault path cannot contain backslashes.") }
        guard !trimmed.contains("..") else { throw AtlasVaultError.forbiddenPath("Vault path cannot contain '..' traversal.") }
        if trimmed.unicodeScalars.contains(where: { $0.value < 0x20 || $0.value == 0x7F }) {
            throw AtlasVaultError.forbiddenPath("Vault path contains invalid control characters.")
        }

        let segments = trimmed.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        for seg in segments {
            if seg.isEmpty || seg == "." || seg == ".." {
                throw AtlasVaultError.forbiddenPath("Invalid vault path segment '\(seg)'.")
            }
            let lower = seg.lowercased()
            if lower == ".atlas" || lower == ".trash" {
                throw AtlasVaultError.forbiddenPath("Writes to reserved folder '\(seg)' are forbidden.")
            }
        }
        guard trimmed.lowercased().hasSuffix(".md") else {
            throw AtlasVaultError.forbiddenPath("Vault notes must end with .md.")
        }
        return segments.joined(separator: "/")
    }

    private func makeRequest(url: URL, token: String, method: String = "GET", body: Data? = nil) -> URLRequest {
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        if let body {
            req.httpBody = body
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        return req
    }

    func searchNotes(ownerRepo: String, branch: String, token: String, query: String) async throws -> [VaultNoteSummary] {
        struct TreeResponse: Decodable {
            struct Entry: Decodable { let path: String; let type: String; let sha: String }
            let tree: [Entry]
        }
        let (owner, repo) = try Self.parseOwnerRepo(ownerRepo)
        guard let url = URL(string: "https://api.github.com/repos/\(owner)/\(repo)/git/trees/\(branch)?recursive=1") else {
            throw AtlasVaultError.invalidRepoFormat
        }
        let (data, res) = try await session.data(for: makeRequest(url: url, token: token))
        let status = (res as? HTTPURLResponse)?.statusCode ?? 0
        guard (200...299).contains(status) else { throw AtlasVaultError.httpError(status) }

        let parsed = try JSONDecoder().decode(TreeResponse.self, from: data)
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return parsed.tree
            .filter { $0.type == "blob" && $0.path.lowercased().hasSuffix(".md") }
            .filter { !$0.path.lowercased().hasPrefix(".atlas/") && !$0.path.lowercased().hasPrefix(".trash/") }
            .filter { needle.isEmpty || $0.path.lowercased().contains(needle) }
            .prefix(80)
            .map { entry in
                let filename = entry.path.split(separator: "/").last.map(String.init) ?? entry.path
                let title = filename.hasSuffix(".md") ? String(filename.dropLast(3)) : filename
                return VaultNoteSummary(path: entry.path, title: title, sha: entry.sha)
            }
    }

    func readNote(ownerRepo: String, branch: String, token: String, path: String) async throws -> String {
        struct ContentsResponse: Decodable { let content: String }
        let safePath = try Self.validateVaultPath(path)
        let (owner, repo) = try Self.parseOwnerRepo(ownerRepo)
        let encoded = Self.encodePathSegments(safePath)
        guard let url = URL(string: "https://api.github.com/repos/\(owner)/\(repo)/contents/\(encoded)?ref=\(branch)") else {
            throw AtlasVaultError.invalidRepoFormat
        }
        let (data, res) = try await session.data(for: makeRequest(url: url, token: token))
        let status = (res as? HTTPURLResponse)?.statusCode ?? 0
        guard (200...299).contains(status) else { throw AtlasVaultError.httpError(status) }

        let dto = try JSONDecoder().decode(ContentsResponse.self, from: data)
        let cleaned = dto.content.replacingOccurrences(of: "\n", with: "").replacingOccurrences(of: "\r", with: "")
        guard let decoded = Data(base64Encoded: cleaned), let text = String(data: decoded, encoding: .utf8) else {
            throw AtlasVaultError.decodeFailed
        }
        return text
    }

    /// Additive-only write: creates a timestamped copy if the exact path already exists.
    func clipNote(
        ownerRepo: String,
        branch: String,
        token: String,
        relativePath: String,
        markdown: String,
        commitMessage: String = "Clip note from DevDeck"
    ) async throws -> String {
        struct PutBody: Encodable {
            let message: String
            let content: String
            let branch: String
        }
        let safePath = try Self.validateVaultPath(relativePath)
        let (owner, repo) = try Self.parseOwnerRepo(ownerRepo)

        // Check existence to avoid overwriting an existing note
        let checkEncoded = Self.encodePathSegments(safePath)
        var finalPath = safePath
        if let checkURL = URL(string: "https://api.github.com/repos/\(owner)/\(repo)/contents/\(checkEncoded)?ref=\(branch)") {
            let (_, checkRes) = try await session.data(for: makeRequest(url: checkURL, token: token))
            if let code = (checkRes as? HTTPURLResponse)?.statusCode, (200...299).contains(code) {
                let stem = String(safePath.dropLast(3))
                let stamp = Int(Date().timeIntervalSince1970)
                finalPath = try Self.validateVaultPath("\(stem) (\(stamp)).md")
            }
        }

        let putEncoded = Self.encodePathSegments(finalPath)
        guard let putURL = URL(string: "https://api.github.com/repos/\(owner)/\(repo)/contents/\(putEncoded)") else {
            throw AtlasVaultError.invalidRepoFormat
        }
        let body = try JSONEncoder().encode(
            PutBody(
                message: commitMessage,
                content: Data(markdown.utf8).base64EncodedString(),
                branch: branch
            )
        )
        let (_, putRes) = try await session.data(for: makeRequest(url: putURL, token: token, method: "PUT", body: body))
        let status = (putRes as? HTTPURLResponse)?.statusCode ?? 0
        guard (200...299).contains(status) else { throw AtlasVaultError.httpError(status) }
        return finalPath
    }

    private static func encodePathSegments(_ path: String) -> String {
        path.split(separator: "/").map { seg in
            String(seg).addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? String(seg)
        }.joined(separator: "/")
    }
}
