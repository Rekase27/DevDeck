import SwiftUI
import WebKit

private struct PersistentAIWebView: UIViewRepresentable {
    let urlString: String

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.allowsInlineMediaPlayback = true
        let wv = WKWebView(frame: .zero, configuration: config)
        wv.uiDelegate = context.coordinator
        wv.isOpaque = false
        wv.backgroundColor = .clear
        if let url = URL(string: urlString) {
            wv.load(URLRequest(url: url))
        }
        return wv
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        if uiView.url?.absoluteString.hasPrefix(urlString) != true, let url = URL(string: urlString) {
            uiView.load(URLRequest(url: url))
        }
    }

    /// Handles OAuth / target=_blank popups (e.g. Sign in with Google / Apple on Claude or ChatGPT)
    /// by loading the popup request inside the same WebView so login never stalls.
    final class Coordinator: NSObject, WKUIDelegate {
        func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            if navigationAction.targetFrame == nil {
                webView.load(navigationAction.request)
            }
            return nil
        }
    }
}

struct AISideDrawerView: View {
    @ObservedObject var viewModel: DevDeckViewModel
    @State private var promptText = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Calm drawer header
            HStack {
                Label("AI Assistant", systemImage: "sparkles")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(DevDeckPalette.textPrimary)
                Spacer()
                Button {
                    withAnimation(.easeOut(duration: 0.16)) {
                        viewModel.sideDrawer = .none
                    }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(DevDeckPalette.textSecondary)
                        .frame(width: 26, height: 26)
                        .background(DevDeckPalette.surfaceElevated)
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
            }

            // Simple 3-way switch
            Picker("Provider", selection: $viewModel.aiProvider) {
                Text("Claude").tag("claude")
                Text("ChatGPT").tag("chatgpt")
                Text("Local").tag("optional_api")
            }
            .pickerStyle(.segmented)

            // One-tap context bundler with optional ATLAS note attachment
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Button {
                        viewModel.copyForAgent(openAiDrawer: true)
                    } label: {
                        Label("Copy Page Context", systemImage: "doc.on.clipboard")
                            .font(.caption.weight(.medium))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                    }
                    .buttonStyle(.borderedProminent)

                    ShareLink(item: viewModel.inspector.lastAgentBundle ?? "DevDeck context") {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(DevDeckPalette.textPrimary)
                            .frame(width: 34, height: 34)
                            .background(DevDeckPalette.surfaceElevated)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .stroke(DevDeckPalette.border, lineWidth: 1)
                            )
                    }
                }

                if let notePath = viewModel.atlasSelectedNotePath {
                    Toggle(isOn: $viewModel.attachAtlasNoteToContext) {
                        Text("Attach ATLAS note: \(notePath.split(separator: "/").last.map(String.init) ?? notePath)")
                            .font(.caption2)
                            .foregroundStyle(DevDeckPalette.textSecondary)
                            .lineLimit(1)
                    }
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                } else {
                    Text("Copies URL, selection & console errors so you can paste straight into chat.")
                        .font(.caption2)
                        .foregroundStyle(DevDeckPalette.textMuted)
                }
            }

            if viewModel.aiProvider == "optional_api" {
                VStack(alignment: .leading, spacing: 10) {
                    TextEditor(text: $promptText)
                        .frame(height: 96)
                        .scrollContentBackground(.hidden)
                        .padding(8)
                        .background(DevDeckPalette.bg)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(DevDeckPalette.border, lineWidth: 1)
                        )

                    Button {
                        guard !promptText.isEmpty else { return }
                        viewModel.runOptionalAiPrompt(promptText)
                    } label: {
                        Text(viewModel.aiLoading ? "Thinking..." : "Send Prompt")
                            .font(.caption.weight(.medium))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(viewModel.aiLoading || promptText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    ScrollView {
                        Text(
                            viewModel.aiOptionalResponse.isEmpty
                                ? "Set an Ollama or OpenAI-compatible URL in Settings to chat with local models."
                                : viewModel.aiOptionalResponse
                        )
                        .font(.callout)
                        .lineSpacing(4)
                        .foregroundStyle(viewModel.aiOptionalResponse.isEmpty ? DevDeckPalette.textMuted : DevDeckPalette.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            } else {
                let targetUrl = viewModel.aiProvider == "claude" ? "https://claude.ai" : "https://chatgpt.com"
                PersistentAIWebView(urlString: targetUrl)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(DevDeckPalette.border, lineWidth: 1)
                    )
            }
        }
        .padding(14)
        .background(DevDeckPalette.surface)
    }
}
