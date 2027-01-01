import Crypto
import Foundation

enum OpenSSHKeyParseError: LocalizedError {
    case invalidFormat
    case encryptedKeyUnsupported
    case unsupportedKeyType(String)

    var errorDescription: String? {
        switch self {
        case .invalidFormat: return "Invalid OpenSSH private key format."
        case .encryptedKeyUnsupported: return "Passphrase-encrypted OpenSSH keys are not yet supported on iOS; use an unencrypted key stored in Keychain or password auth."
        case .unsupportedKeyType(let type): return "Unsupported OpenSSH key type '\(type)' (use ssh-ed25519)."
        }
    }
}

/// Parses an unencrypted OpenSSH Ed25519 private key (`-----BEGIN OPENSSH PRIVATE KEY-----`)
/// into a Crypto.Curve25519.Signing.PrivateKey for Citadel authentication.
enum OpenSSHKeyParser {
    static func parseEd25519PrivateKey(_ pem: String) throws -> Curve25519.Signing.PrivateKey {
        let lines = pem
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && !$0.hasPrefix("-----") }
        guard let blob = Data(base64Encoded: lines.joined()) else {
            throw OpenSSHKeyParseError.invalidFormat
        }

        let magic = Data("openssh-key-v1\0".utf8)
        guard blob.starts(with: magic) else {
            throw OpenSSHKeyParseError.invalidFormat
        }

        var cursor = magic.count

        func readUInt32() throws -> Int {
            guard cursor + 4 <= blob.count else { throw OpenSSHKeyParseError.invalidFormat }
            let val = (Int(blob[cursor]) << 24)
                | (Int(blob[cursor + 1]) << 16)
                | (Int(blob[cursor + 2]) << 8)
                | Int(blob[cursor + 3])
            cursor += 4
            return val
        }

        func readChunk() throws -> Data {
            let len = try readUInt32()
            guard len >= 0, cursor + len <= blob.count else { throw OpenSSHKeyParseError.invalidFormat }
            let slice = blob.subdata(in: cursor..<(cursor + len))
            cursor += len
            return slice
        }

        let cipherName = String(data: try readChunk(), encoding: .utf8) ?? ""
        let kdfName = String(data: try readChunk(), encoding: .utf8) ?? ""
        _ = try readChunk() // kdfOptions

        guard cipherName == "none" && kdfName == "none" else {
            throw OpenSSHKeyParseError.encryptedKeyUnsupported
        }

        let numKeys = try readUInt32()
        guard numKeys >= 1 else { throw OpenSSHKeyParseError.invalidFormat }
        _ = try readChunk() // public key blob

        let privSection = try readChunk()
        var pCursor = 0

        func readPrivUInt32() throws -> UInt32 {
            guard pCursor + 4 <= privSection.count else { throw OpenSSHKeyParseError.invalidFormat }
            let val = (UInt32(privSection[pCursor]) << 24)
                | (UInt32(privSection[pCursor + 1]) << 16)
                | (UInt32(privSection[pCursor + 2]) << 8)
                | UInt32(privSection[pCursor + 3])
            pCursor += 4
            return val
        }

        func readPrivChunk() throws -> Data {
            let len = Int(try readPrivUInt32())
            guard len >= 0, pCursor + len <= privSection.count else { throw OpenSSHKeyParseError.invalidFormat }
            let slice = privSection.subdata(in: pCursor..<(pCursor + len))
            pCursor += len
            return slice
        }

        let check1 = try readPrivUInt32()
        let check2 = try readPrivUInt32()
        guard check1 == check2 else { throw OpenSSHKeyParseError.invalidFormat }

        let keyType = String(data: try readPrivChunk(), encoding: .utf8) ?? ""
        guard keyType == "ssh-ed25519" else {
            throw OpenSSHKeyParseError.unsupportedKeyType(keyType)
        }

        _ = try readPrivChunk() // 32-byte pubkey
        let privPub64 = try readPrivChunk() // 64 bytes: 32-byte seed || 32-byte pubkey
        guard privPub64.count >= 32 else { throw OpenSSHKeyParseError.invalidFormat }
        let seed = privPub64.prefix(32)
        return try Curve25519.Signing.PrivateKey(rawRepresentation: seed)
    }
}
