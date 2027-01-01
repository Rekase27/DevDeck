import Citadel
import Foundation
import NIOCore
import NIOSSH

/// Custom NIOSSH host-key validator wired into DevDeck's TOFU KnownHostsStore.
private final class TofuHostKeyValidator: NIOSSHClientServerAuthenticationDelegate, @unchecked Sendable {
    let host: String
    let port: Int
    let store: KnownHostsStore
    let onPrompt: @Sendable (
        _ host: String,
        _ port: Int,
        _ keyType: String,
        _ fingerprint: String,
        _ expected: String?,
        _ isMismatch: Bool
    ) async -> Bool

    init(
        host: String,
        port: Int,
        store: KnownHostsStore,
        onPrompt: @escaping @Sendable (String, Int, String, String, String?, Bool) async -> Bool
    ) {
        self.host = host
        self.port = port
        self.store = store
        self.onPrompt = onPrompt
    }

    func validateHostKey(hostKey: NIOSSHPublicKey, validationCompletePromise: EventLoopPromise<Void>) {
        var buffer = ByteBufferAllocator().buffer(capacity: 256)
        hostKey.write(to: &buffer)
        let bytes = buffer.readBytes(length: buffer.readableBytes) ?? []
        let keyData = Data(bytes)
        let keyType = String(describing: hostKey)

        let trust = store.verify(host: host, port: port, keyType: keyType, keyData: keyData)
        switch trust {
        case .trusted:
            validationCompletePromise.succeed(())
        case .newHost(let fp):
            Task {
                let approved = await self.onPrompt(self.host, self.port, keyType, fp, nil, false)
                if approved {
                    self.store.pinFingerprint(host: self.host, port: self.port, keyType: keyType, fingerprint: fp)
                    validationCompletePromise.succeed(())
                } else {
                    validationCompletePromise.fail(NSError(domain: "DevDeckSSH", code: 1, userInfo: [NSLocalizedDescriptionKey: "Host key rejected by user."]))
                }
            }
        case .mismatch(let expected, let actual):
            Task {
                let approved = await self.onPrompt(self.host, self.port, keyType, actual, expected, true)
                if approved {
                    self.store.pinFingerprint(host: self.host, port: self.port, keyType: keyType, fingerprint: actual)
                    validationCompletePromise.succeed(())
                } else {
                    validationCompletePromise.fail(NSError(domain: "DevDeckSSH", code: 2, userInfo: [NSLocalizedDescriptionKey: "SSH host key mismatch rejected."]))
                }
            }
        }
    }
}

/// Manages a live Citadel SSH2 PTY session for a DevDeck SSH tab.
final class SSHSessionController {
    private var client: SSHClient?
    private var writer: TTYStdinWriter?
    private var sessionTask: Task<Void, Never>?

    func connect(
        profile: SshProfile,
        secret: String,
        knownHostsStore: KnownHostsStore,
        onOutput: @escaping @Sendable ([UInt8]) -> Void,
        onStatus: @escaping @Sendable (String) -> Void,
        onHostKeyPrompt: @escaping @Sendable (String, Int, String, String, String?, Bool) async -> Bool
    ) {
        disconnect()
        sessionTask = Task {
            onStatus("Connecting to \(profile.username)@\(profile.host):\(profile.port)...")
            do {
                let authMethod: SSHAuthenticationMethod
                switch profile.authType {
                case .password:
                    authMethod = .passwordBased(username: profile.username, password: secret)
                case .privateKey:
                    let key = try OpenSSHKeyParser.parseEd25519PrivateKey(secret)
                    authMethod = .ed25519(username: profile.username, privateKey: key)
                }

                let validator = TofuHostKeyValidator(
                    host: profile.host,
                    port: profile.port,
                    store: knownHostsStore,
                    onPrompt: onHostKeyPrompt
                )

                let sshClient = try await SSHClient.connect(
                    host: profile.host,
                    port: profile.port,
                    authenticationMethod: authMethod,
                    hostKeyValidator: .custom(validator),
                    reconnect: .never
                )
                self.client = sshClient
                onStatus("Connected (\(profile.host):\(profile.port))")

                let ptyRequest = SSHChannelRequestEvent.PseudoTerminalRequest(
                    wantReply: true,
                    term: "xterm-256color",
                    terminalCharacterWidth: 100,
                    terminalRowHeight: 32,
                    terminalPixelWidth: 0,
                    terminalPixelHeight: 0,
                    terminalModes: .init([.ECHO: 1])
                )

                try await sshClient.withPTY(ptyRequest) { inbound, outbound in
                    self.writer = outbound
                    for try await chunk in inbound {
                        switch chunk {
                        case .stdout(var buf), .stderr(var buf):
                            if let bytes = buf.readBytes(length: buf.readableBytes) {
                                onOutput(bytes)
                            }
                        }
                    }
                }
                onStatus("SSH session closed.")
            } catch {
                onStatus("SSH error: \(error.localizedDescription)")
            }
        }
    }

    func send(_ bytes: [UInt8]) {
        guard let writer else { return }
        var buf = ByteBufferAllocator().buffer(capacity: bytes.count)
        buf.writeBytes(bytes)
        Task {
            try? await writer.write(buf)
        }
    }

    func sendString(_ text: String) {
        send(Array(text.utf8))
    }

    func resize(cols: Int, rows: Int) {
        guard let writer else { return }
        Task {
            try? await writer.changeSize(
                cols: max(cols, 20),
                rows: max(rows, 8),
                pixelWidth: 0,
                pixelHeight: 0
            )
        }
    }

    func disconnect() {
        sessionTask?.cancel()
        sessionTask = nil
        writer = nil
        let existing = client
        client = nil
        if let existing {
            Task { try? await existing.close() }
        }
    }
}
