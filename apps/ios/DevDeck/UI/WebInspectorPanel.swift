import SwiftUI

struct WebInspectorPanel: View {
    @ObservedObject var viewModel: DevDeckViewModel
    @State private var selectedTab = 0
    @State private var cssProp = "background-color"
    @State private var cssVal = "#1e293b"
    @State private var replExpr = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Web Inspector")
                    .font(.headline)
                    .foregroundStyle(DevDeckPalette.amber)
                Spacer()
                Button("Refresh") { viewModel.refreshInspectorData() }
                    .font(.caption)
                Button("Close") { viewModel.sideDrawer = .none }
                    .font(.caption)
            }

            HStack(spacing: 6) {
                Button("Copy for Agent") { viewModel.copyForAgent(openAiDrawer: false) }
                    .buttonStyle(.borderedProminent)
                    .tint(DevDeckPalette.amber)
                    .font(.caption2)
                Button("Send to AI") { viewModel.copyForAgent(openAiDrawer: true) }
                    .buttonStyle(.bordered)
                    .font(.caption2)
                Button("Clip ATLAS") { viewModel.clipActivePageToAtlas() }
                    .buttonStyle(.bordered)
                    .font(.caption2)
            }

            Picker("Inspector", selection: $selectedTab) {
                Text("DOM").tag(0)
                Text("CSS").tag(1)
                Text("Console").tag(2)
                Text("Network").tag(3)
                Text("Storage").tag(4)
            }
            .pickerStyle(.segmented)

            Divider().overlay(DevDeckPalette.border)

            switch selectedTab {
            case 0:
                HStack {
                    Button(viewModel.inspector.picking ? "Stop Picker" : "Tap to Inspect") {
                        viewModel.toggleElementPicker()
                    }
                    .buttonStyle(.borderedProminent)
                    .font(.caption)
                    if let sel = viewModel.inspector.selectedSelector {
                        Text(sel)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(DevDeckPalette.sky)
                            .lineLimit(1)
                    }
                }
                ScrollView {
                    Text(viewModel.inspector.domSummary.isEmpty ? "Tap Refresh to capture bounded DOM snapshot." : viewModel.inspector.domSummary)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(DevDeckPalette.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

            case 1:
                let target = viewModel.inspector.selectedSelector ?? "body"
                Text("Target: \(target)")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(DevDeckPalette.sky)
                HStack {
                    TextField("Property", text: $cssProp).textFieldStyle(.roundedBorder)
                    TextField("Value", text: $cssVal).textFieldStyle(.roundedBorder)
                }
                HStack {
                    Button("Apply CSS") { viewModel.applyLiveStyle(selector: target, property: cssProp, value: cssVal) }
                        .buttonStyle(.borderedProminent)
                        .font(.caption)
                    Button("Revert All") { viewModel.revertAllLiveStyles() }
                        .buttonStyle(.bordered)
                        .font(.caption)
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(viewModel.inspector.computedStyles.sorted(by: { $0.key < $1.key }), id: \.key) { k, v in
                            Text("\(k): \(v);")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(DevDeckPalette.textMuted)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

            case 2:
                HStack {
                    TextField("JS REPL expression", text: $replExpr).textFieldStyle(.roundedBorder)
                    Button("Run") {
                        guard !replExpr.isEmpty else { return }
                        viewModel.evalConsole(replExpr)
                        replExpr = ""
                    }
                    .buttonStyle(.borderedProminent)
                    .font(.caption)
                }
                if let out = viewModel.inspector.lastReplOutput {
                    Text("=> \(out)")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(DevDeckPalette.emerald)
                }
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 4) {
                        ForEach(viewModel.inspector.consoleLogs.reversed()) { log in
                            Text("[\(log.level.uppercased())] \(log.message)")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(log.level == "error" ? DevDeckPalette.rose : (log.level == "warn" ? DevDeckPalette.amber : DevDeckPalette.textPrimary))
                        }
                    }
                }

            case 3:
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 6) {
                        ForEach(viewModel.inspector.networkLogs.reversed()) { req in
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(req.method) \(req.status) (\(req.durationMs)ms)")
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundStyle(req.ok ? DevDeckPalette.emerald : DevDeckPalette.rose)
                                Text(req.url)
                                    .font(.caption2)
                                    .foregroundStyle(DevDeckPalette.textPrimary)
                                    .lineLimit(2)
                            }
                            .padding(6)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(DevDeckPalette.surfaceElevated)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                        }
                    }
                }

            default:
                ScrollView {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("localStorage (\(viewModel.inspector.localStorage.count))")
                            .font(.caption.bold()).foregroundStyle(DevDeckPalette.sky)
                        ForEach(viewModel.inspector.localStorage) { item in
                            Text("\(item.key) = \(item.value)").font(.system(size: 11, design: .monospaced))
                        }
                        Text("sessionStorage (\(viewModel.inspector.sessionStorage.count))")
                            .font(.caption.bold()).foregroundStyle(DevDeckPalette.sky)
                        ForEach(viewModel.inspector.sessionStorage) { item in
                            Text("\(item.key) = \(item.value)").font(.system(size: 11, design: .monospaced))
                        }
                        Text("cookies (\(viewModel.inspector.cookies.count))")
                            .font(.caption.bold()).foregroundStyle(DevDeckPalette.sky)
                        ForEach(viewModel.inspector.cookies) { item in
                            Text("\(item.key) = \(item.value)").font(.system(size: 11, design: .monospaced))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(10)
        .background(DevDeckPalette.surface)
    }
}
