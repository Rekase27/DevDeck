import SwiftTerm
import SwiftUI
import UIKit

/// Wraps SwiftTerm's TerminalView and wires keyboard/touch input and resize events to SSHSessionController.
struct SSHTerminalTabView: UIViewRepresentable {
    let tabId: String
    let profileId: String
    let onReady: (_ tabId: String, _ profileId: String, _ feed: @escaping ([UInt8]) -> Void) -> Void
    let onSendBytes: (_ tabId: String, _ bytes: [UInt8]) -> Void
    let onResize: (_ tabId: String, _ cols: Int, _ rows: Int) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(tabId: tabId, onSendBytes: onSendBytes, onResize: onResize)
    }

    func makeUIView(context: Context) -> TerminalView {
        let term = TerminalView(frame: .zero)
        term.terminalDelegate = context.coordinator
        term.nativeBackgroundColor = UIColor(red: 0.035, green: 0.055, blue: 0.102, alpha: 1.0)
        term.nativeForegroundColor = UIColor(red: 0.886, green: 0.910, blue: 0.941, alpha: 1.0)
        term.font = UIFont.monospacedSystemFont(ofSize: 13, weight: .regular)

        DispatchQueue.main.async {
            onReady(tabId, profileId) { bytes in
                DispatchQueue.main.async {
                    term.feed(byteArray: bytes[...])
                }
            }
        }
        return term
    }

    func updateUIView(_ uiView: TerminalView, context: Context) {}

    final class Coordinator: NSObject, TerminalViewDelegate {
        let tabId: String
        let onSendBytes: (_ tabId: String, _ bytes: [UInt8]) -> Void
        let onResize: (_ tabId: String, _ cols: Int, _ rows: Int) -> Void

        init(
            tabId: String,
            onSendBytes: @escaping (_ tabId: String, _ bytes: [UInt8]) -> Void,
            onResize: @escaping (_ tabId: String, _ cols: Int, _ rows: Int) -> Void
        ) {
            self.tabId = tabId
            self.onSendBytes = onSendBytes
            self.onResize = onResize
        }

        func sizeChanged(source: TerminalView, newCols: Int, newRows: Int) {
            onResize(tabId, newCols, newRows)
        }

        func setTerminalTitle(source: TerminalView, title: String) {}
        func hostCurrentDirectoryUpdate(source: TerminalView, directory: String?) {}

        func send(source: TerminalView, data: ArraySlice<UInt8>) {
            onSendBytes(tabId, Array(data))
        }

        func scrolled(source: TerminalView, position: Double) {}
        func requestOpenLink(source: TerminalView, link: String, params: [String: String]) {}
        func bell(source: TerminalView) {}

        func clipboardCopy(source: TerminalView, content: Data) {
            if let text = String(data: content, encoding: .utf8) {
                UIPasteboard.general.string = text
            }
        }

        func rangeChanged(source: TerminalView, startY: Int, endY: Int) {}
    }
}
