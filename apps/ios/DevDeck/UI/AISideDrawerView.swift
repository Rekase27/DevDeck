import SwiftUI
import WebKit

private struct PersistentAIWebView: UIViewRepresentable {
    let urlString: String

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        let wv = WKWebView(frame: .zero, configuration: config)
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
}

struct AISideDrawerView: View {
    @ObservedObject var viewModel: DevDeckViewModel
    @State private var promptText = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("AI Side Drawer (Pro / Plus)")
                    .font(.headline)
                    .foregroundStyle(DevDeckPalette.rose)
                Spacer()
                Button("Close") { viewModel.sideDrawer = .none }
                    .font(.caption)
            }

            Picker("Provider", selection: $viewModel.aiProvider) {
                Text("Claude Pro").tag("claude")
                Text("ChatGPT Plus").tag("chatgpt")
                Text("Ollama / API").tag("optional_api")
            }
            .pickerStyle(.segmented)

            HStack(spacing: 6) {
                Button("Bundle & Copy Context") {
                    viewModel.copyForAgent(openAiDrawer: true)
                }
                .buttonStyle(.borderedProminent)
                .font(.caption2)

                ShareLink(item: viewModel.inspector.lastAgentBundle ?? "DevDeck context") {
                    Label("Share", systemImage: "square.and.arrow.up")
                        .font(.caption2)
                }
                .buttonStyle(.bordered)
            }

            if viewModel.aiProvider == "optional_api" {
                TextEditor(text: $promptText)
                    .frame(height: 90)
                    .scrollContentBackground(.hidden)
                    .background(DevDeckPalette.bg)
                    .clipShape(RoundedRectangle(cornerRadius: 8))

                Button(viewModel.aiLoading ? "Running..." : "Send to Ollama / Endpoint") {
                    guard !promptText.isEmpty else { return }
                    viewModel.runOptionalAiPrompt(promptText)
                }
                .buttonStyle(.borderedProminent)
                .disabled(viewModel.aiLoading)

                ScrollView {
                    Text(viewModel.aiOptionalResponse.isEmpty ? "Configure an Ollama (Tailscale) or OpenAI-compatible URL in Settings to use automated prompts." : viewModel.aiOptionalResponse)
                        .font(.caption)
                        .foregroundStyle(DevDeckPalette.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                let targetUrl = viewModel.aiProvider == "claude" ? "https://claude.ai" : "https://chatgpt.com"
                PersistentAIWebView(urlString: targetUrl)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
        }
        .padding(10)
        .background(DevDeckPalette.surface)
    }
}
