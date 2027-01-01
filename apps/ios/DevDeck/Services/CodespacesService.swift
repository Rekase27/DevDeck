import Foundation

struct GitHubUser: Decodable {
    let login: String
    let name: String?
}

enum GitHubServiceError: LocalizedError {
    case invalidResponse(Int)
    case invalidURL

    var errorDescription: String? {
        switch self {
        case .invalidResponse(let code): return "GitHub API error (HTTP \(code))."
        case .invalidURL: return "Invalid GitHub API URL."
        }
    }
}

final class CodespacesService {
    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    private func makeRequest(_ path: String, token: String, method: String = "GET", body: Data? = nil) throws -> URLRequest {
        guard let url = URL(string: "https://api.github.com\(path)") else { throw GitHubServiceError.invalidURL }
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

    func fetchCurrentUser(token: String) async throws -> GitHubUser {
        let req = try makeRequest("/user", token: token)
        let (data, res) = try await session.data(for: req)
        let status = (res as? HTTPURLResponse)?.statusCode ?? 0
        guard (200...299).contains(status) else { throw GitHubServiceError.invalidResponse(status) }
        return try JSONDecoder().decode(GitHubUser.self, from: data)
    }

    func listCodespaces(token: String) async throws -> [CodespaceInfo] {
        struct Envelope: Decodable {
            struct Item: Decodable {
                struct Repo: Decodable { let full_name: String }
                let name: String
                let display_name: String?
                let state: String?
                let web_url: String?
                let repository: Repo?
            }
            let codespaces: [Item]
        }

        let req = try makeRequest("/user/codespaces", token: token)
        let (data, res) = try await session.data(for: req)
        let status = (res as? HTTPURLResponse)?.statusCode ?? 0
        guard (200...299).contains(status) else { throw GitHubServiceError.invalidResponse(status) }
        let env = try JSONDecoder().decode(Envelope.self, from: data)
        return env.codespaces.map { item in
            CodespaceInfo(
                name: item.name,
                displayName: (item.display_name?.isEmpty == false ? item.display_name! : item.name),
                repository: item.repository?.full_name ?? "unknown",
                state: item.state ?? "Unknown",
                webUrl: item.web_url ?? ""
            )
        }
    }

    func startCodespace(token: String, name: String) async throws {
        let req = try makeRequest("/user/codespaces/\(name)/start", token: token, method: "POST", body: Data("{}".utf8))
        let (_, res) = try await session.data(for: req)
        let status = (res as? HTTPURLResponse)?.statusCode ?? 0
        guard (200...299).contains(status) else { throw GitHubServiceError.invalidResponse(status) }
    }

    func stopCodespace(token: String, name: String) async throws {
        let req = try makeRequest("/user/codespaces/\(name)/stop", token: token, method: "POST", body: Data("{}".utf8))
        let (_, res) = try await session.data(for: req)
        let status = (res as? HTTPURLResponse)?.statusCode ?? 0
        guard (200...299).contains(status) else { throw GitHubServiceError.invalidResponse(status) }
    }

    func createCodespace(token: String, ownerRepo: String) async throws -> CodespaceInfo {
        struct CreatedItem: Decodable {
            struct Repo: Decodable { let full_name: String }
            let name: String
            let display_name: String?
            let state: String?
            let web_url: String?
            let repository: Repo?
        }
        let cleaned = ownerRepo.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = cleaned.split(separator: "/")
        guard parts.count == 2 else { throw GitHubServiceError.invalidURL }
        let req = try makeRequest("/repos/\(parts[0])/\(parts[1])/codespaces", token: token, method: "POST", body: Data("{}".utf8))
        let (data, res) = try await session.data(for: req)
        let status = (res as? HTTPURLResponse)?.statusCode ?? 0
        guard (200...299).contains(status) else { throw GitHubServiceError.invalidResponse(status) }
        let item = try JSONDecoder().decode(CreatedItem.self, from: data)
        return CodespaceInfo(
            name: item.name,
            displayName: (item.display_name?.isEmpty == false ? item.display_name! : item.name),
            repository: item.repository?.full_name ?? cleaned,
            state: item.state ?? "Queued",
            webUrl: item.web_url ?? ""
        )
    }

    func deleteCodespace(token: String, name: String) async throws {
        let req = try makeRequest("/user/codespaces/\(name)", token: token, method: "DELETE")
        let (_, res) = try await session.data(for: req)
        let status = (res as? HTTPURLResponse)?.statusCode ?? 0
        guard (200...299).contains(status) else { throw GitHubServiceError.invalidResponse(status) }
    }
}
