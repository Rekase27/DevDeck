import SwiftUI

private struct TouchCodingKey: Identifiable {
    let id = UUID()
    let label: String
    let shortcutId: String
    let sshSequence: String
}

private let touchCodingKeys: [TouchCodingKey] = [
    TouchCodingKey(label: "Esc", shortcutId: "esc", sshSequence: "\u{1B}"),
    TouchCodingKey(label: "Tab", shortcutId: "tab", sshSequence: "\t"),
    TouchCodingKey(label: "Ctrl+C", shortcutId: "ctrl+c", sshSequence: "\u{03}"),
    TouchCodingKey(label: "Ctrl+D", shortcutId: "ctrl+d", sshSequence: "\u{04}"),
    TouchCodingKey(label: "Ctrl+`", shortcutId: "ctrl+backtick", sshSequence: "`"),
    TouchCodingKey(label: "⌘P", shortcutId: "cmd+p", sshSequence: ""),
    TouchCodingKey(label: "⌘⇧P", shortcutId: "cmd+shift+p", sshSequence: ""),
    TouchCodingKey(label: "⌘W", shortcutId: "cmd+w", sshSequence: ""),
    TouchCodingKey(label: "⌘S", shortcutId: "cmd+s", sshSequence: ""),
    TouchCodingKey(label: "←", shortcutId: "arrow_left", sshSequence: "\u{1B}[D"),
    TouchCodingKey(label: "↓", shortcutId: "arrow_down", sshSequence: "\u{1B}[B"),
    TouchCodingKey(label: "↑", shortcutId: "arrow_up", sshSequence: "\u{1B}[A"),
    TouchCodingKey(label: "→", shortcutId: "arrow_right", sshSequence: "\u{1B}[C"),
]

struct TouchCodingBar: View {
    let onKey: (_ shortcutId: String, _ sshSequence: String) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(touchCodingKeys) { item in
                    Button {
                        onKey(item.shortcutId, item.sshSequence)
                    } label: {
                        Text(item.label)
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                            .foregroundStyle(DevDeckPalette.textPrimary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(DevDeckPalette.surfaceElevated)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
        }
        .background(DevDeckPalette.surface)
    }
}
