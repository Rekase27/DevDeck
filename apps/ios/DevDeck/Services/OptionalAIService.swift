import Foundation

/// Opt-in Ollama / OpenAI-compatible client (DevDeck's primary AI flow uses Claude Pro / ChatGPT Plus with zero API keys).
final class OptionalAIService {
    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    func complete(endpointBaseUrl: String, model: String, apiKey: String?, prompt: String) async throws -> String {
        struct ChatMessage: Codable { let role: String; let content: String }
        struct ChatRequest: Encodable { let model: String; let messages: [ChatMessage] }
        struct ChatResponse: Decodable {
            struct Choice: Decodable { let message: ChatMessage? }
            let choices: [Choice]
        }

        let trimmed = endpointBaseUrl.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let full = trimmed.hasSuffix("/chat/completions") ? trimmed : "\(trimmed)/chat/completions"
        guard let url = URL(string: full) else {
            throw URLError(.badURL)
        }

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let apiKey, !apiKey.isEmpty {
            req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        }
        req.httpBody = try JSONEncoder().encode(
            ChatRequest(
                model: model.isEmpty ? "llama3.2" : model,
                messages: [
                    ChatMessage(role: "system", content: "You are a concise developer assistant inside DevDeck."),
                    ChatMessage(role: "user", content: prompt),
                ]
            )
        )

        let (data, res) = try await session.data(for: req)
        let status = (res as? HTTPURLResponse)?.statusCode ?? 0
        guard (200...299).contains(status) else {
            throw NSError(domain: "OptionalAIService", code: status, userInfo: [NSLocalizedDescriptionKey: "AI endpoint returned HTTP \(status)."])
        }
        let parsed = try JSONDecoder().decode(ChatResponse.self, from: data)
        return parsed.choices.first?.message?.content.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }
}
