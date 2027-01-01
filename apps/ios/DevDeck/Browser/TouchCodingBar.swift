import SwiftUI

private struct TouchCodingKey: Identifiable {
    let id = UUID()
    let label: String
    let shortcutId: String
    let sshSequence: String
    let literalText: String
}

private let touchCodingKeys: [TouchCodingKey] = [
    TouchCodingKey(label: "Esc", shortcutId: "esc", sshSequence: "\u{1B}", literalText: ""),
    TouchCodingKey(label: "Tab", shortcutId: "tab", sshSequence: "\t", literalText: ""),
    TouchCodingKey(label: "Ctrl+C", shortcutId: "ctrl+c", sshSequence: "\u{03}", literalText: ""),
    TouchCodingKey(label: "Ctrl+`", shortcutId: "ctrl+backtick", sshSequence: "`", literalText: ""),
    TouchCodingKey(label: "⌘P", shortcutId: "cmd+p", sshSequence: "", literalText: ""),
    TouchCodingKey(label: "⌘⇧P", shortcutId: "cmd+shift+p", sshSequence: "", literalText: ""),
    TouchCodingKey(label: "⌘S", shortcutId: "cmd+s", sshSequence: "", literalText: ""),
    TouchCodingKey(label: "{", shortcutId: "", sshSequence: "{", literalText: "{"),
    TouchCodingKey(label: "}", shortcutId: "", sshSequence: "}", literalText: "}"),
    TouchCodingKey(label: "[", shortcutId: "", sshSequence: "[", literalText: "["),
    TouchCodingKey(label: "]", shortcutId: "", sshSequence: "]", literalText: "]"),
    TouchCodingKey(label: "/", shortcutId: "", sshSequence: "/", literalText: "/"),
    TouchCodingKey(label: "|", shortcutId: "", sshSequence: "|", literalText: "|"),
    TouchCodingKey(label: "~", shortcutId: "", sshSequence: "~", literalText: "~"),
    TouchCodingKey(label: "←", shortcutId: "arrow_left", sshSequence: "\u{1B}[D", literalText: ""),
    TouchCodingKey(label: "↓", shortcutId: "arrow_down", sshSequence: "\u{1B}[B", literalText: ""),
    TouchCodingKey(label: "↑", shortcutId: "arrow_up", sshSequence: "\u{1B}[A", literalText: ""),
    TouchCodingKey(label: "→", shortcutId: "arrow_right", sshSequence: "\u{1B}[C", literalText: ""),
]

struct TouchCodingBar: View {
    let onKey: (_ shortcutId: String, _ sshSequence: String, _ literalText: String) -> Void
    var onDismiss: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(touchCodingKeys) { item in
                        Button {
                            onKey(item.shortcutId, item.sshSequence, item.literalText)
                        } label: {
                            Text(item.label)
                                .font(.system(size: 12, weight: .medium, design: .monospaced))
                                .foregroundStyle(DevDeckPalette.textPrimary)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .background(DevDeckPalette.surfaceElevated)
                                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .stroke(DevDeckPalette.border, lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.leading, 12)
                .padding(.vertical, 7)
            }

            if let onDismiss {
                Button(action: onDismiss) {
                    Image(systemName: "keyboard.chevron.compact.down")
                        .font(.system(size: 13))
                        .foregroundStyle(DevDeckPalette.textSecondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.plain)
            }
        }
        .background(DevDeckPalette.surface)
    }
}
