import Foundation

enum IncomingBridgeMessage {
    case response(id: String, ok: Bool, result: [String: Any]?, errorCode: String?, errorMessage: String?)
    case event(name: String, payload: [String: Any])
}

/// Encodes and decodes JSON envelopes conforming strictly to docs/BRIDGE_CONTRACT.md v1.0.0.
enum BridgeProtocol {
    static let version = "1.0.0"

    static func buildRequest(
        command: String,
        payload: [String: Any] = [:],
        id: String = "req-\(UUID().uuidString)"
    ) -> (id: String, json: String)? {
        let envelope: [String: Any] = [
            "kind": "request",
            "version": version,
            "id": id,
            "command": command,
            "payload": payload,
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: envelope),
              let str = String(data: data, encoding: .utf8) else {
            return nil
        }
        return (id, str)
    }

    static func parseIncoming(_ rawJson: String) -> IncomingBridgeMessage? {
        guard let data = rawJson.data(using: .utf8),
              let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let kind = obj["kind"] as? String else {
            return nil
        }

        if kind == "response", let id = obj["id"] as? String {
            let ok = obj["ok"] as? Bool ?? false
            let result = obj["result"] as? [String: Any]
            let errorObj = obj["error"] as? [String: Any]
            return .response(
                id: id,
                ok: ok,
                result: result,
                errorCode: errorObj?["code"] as? String,
                errorMessage: errorObj?["message"] as? String
            )
        }

        if kind == "event", let name = obj["event"] as? String {
            let payload = obj["payload"] as? [String: Any] ?? [:]
            return .event(name: name, payload: payload)
        }

        return nil
    }
}
