import SwiftUI

struct WebInspectorPanel: View {
    @ObservedObject var viewModel: DevDeckViewModel
    @State private var selectedTab = 0
    @State private var cssProp = "background-color"
    @State private var cssVal = "#1e293b"
    @State private var replExpr = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Clean header
            HStack {
                Label("Inspector", systemImage: "wrench.and.screwdriver")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(DevDeckPalette.textPrimary)
                Spacer()
                Button {
                    viewModel.refreshInspectorData()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(DevDeckPalette.textSecondary)
                        .frame(width: 26, height: 26)
                        .background(DevDeckPalette.surfaceElevated)
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .help("Refresh Inspector")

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

            // Primary action bar
            HStack(spacing: 8) {
                Button {
                    viewModel.toggleElementPicker()
                } label: {
                    Label(viewModel.inspector.picking ? "Picking..." : "Pick Element", systemImage: "scope")
                        .font(.caption.weight(.medium))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                }
                .buttonStyle(.borderedProminent)

                Button {
                    viewModel.copyForAgent(openAiDrawer: true)
                } label: {
                    Label("Ask AI", systemImage: "sparkles")
                        .font(.caption.weight(.medium))
                        .padding(.vertical, 7)
                        .padding(.horizontal, 10)
                }
                .buttonStyle(.bordered)
            }

            Picker("Inspector", selection: $selectedTab) {
                Text("DOM").tag(0)
                Text("Styles").tag(1)
                Text("Console").tag(2)
                Text("Network").tag(3)
                Text("Storage").tag(4)
            }
            .pickerStyle(.segmented)

            Divider().overlay(DevDeckPalette.border)

            switch selectedTab {
            case 0: domTab
            case 1: stylesTab
            case 2: consoleTab
            case 3: networkTab
            default: storageTab
            }
        }
        .padding(14)
        .background(DevDeckPalette.surface)
    }

    // MARK: - Subviews

    private var domTab: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let sel = viewModel.inspector.selectedSelector {
                Text(sel)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(DevDeckPalette.accent)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(DevDeckPalette.accentSoft)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }

            ScrollView {
                Text(
                    viewModel.inspector.domSummary.isEmpty
                        ? "Tap Refresh to inspect the current page structure, or tap Pick Element to select anything on screen."
                        : viewModel.inspector.domSummary
                )
                .font(.system(size: 11, design: .monospaced))
                .lineSpacing(3)
                .foregroundStyle(viewModel.inspector.domSummary.isEmpty ? DevDeckPalette.textMuted : DevDeckPalette.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var stylesTab: some View {
        let target = viewModel.inspector.selectedSelector ?? "body"
        return VStack(alignment: .leading, spacing: 8) {
            Text("Target: \(target)")
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(DevDeckPalette.accent)

            HStack(spacing: 6) {
                TextField("Property", text: $cssProp)
                    .font(.system(size: 12, design: .monospaced))
                    .textFieldStyle(.roundedBorder)
                TextField("Value", text: $cssVal)
                    .font(.system(size: 12, design: .monospaced))
                    .textFieldStyle(.roundedBorder)
            }

            HStack(spacing: 8) {
                Button("Apply") {
                    viewModel.applyLiveStyle(selector: target, property: cssProp, value: cssVal)
                }
                .buttonStyle(.borderedProminent)
                .font(.caption.weight(.medium))

                Button("Revert All") {
                    viewModel.revertAllLiveStyles()
                }
                .buttonStyle(.bordered)
                .font(.caption.weight(.medium))
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(viewModel.inspector.computedStyles.sorted(by: { $0.key < $1.key }), id: \.key) { k, v in
                        HStack(alignment: .top, spacing: 4) {
                            Text("\(k):")
                                .foregroundStyle(DevDeckPalette.textSecondary)
                            Text(v)
                                .foregroundStyle(DevDeckPalette.textPrimary)
                        }
                        .font(.system(size: 11, design: .monospaced))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var consoleTab: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                TextField("Run JavaScript...", text: $replExpr)
                    .font(.system(size: 12, design: .monospaced))
                    .textFieldStyle(.roundedBorder)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .onSubmit { runRepl() }
                Button("Run") { runRepl() }
                    .buttonStyle(.borderedProminent)
                    .font(.caption.weight(.medium))
            }

            if let out = viewModel.inspector.lastReplOutput {
                Text("→ \(out)")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(DevDeckPalette.success)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(DevDeckPalette.bg)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            }

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 6) {
                    if viewModel.inspector.consoleLogs.isEmpty {
                        Text("No console output yet.")
                            .font(.caption)
                            .foregroundStyle(DevDeckPalette.textMuted)
                            .padding(.top, 8)
                    } else {
                        ForEach(viewModel.inspector.consoleLogs.reversed()) { log in
                            HStack(alignment: .top, spacing: 8) {
                                Circle()
                                    .fill(logColor(log.level))
                                    .frame(width: 6, height: 6)
                                    .padding(.top, 4)
                                Text(log.message)
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundStyle(DevDeckPalette.textPrimary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .padding(8)
                            .background(DevDeckPalette.bg)
                            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                        }
                    }
                }
            }
        }
    }

    private var networkTab: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 6) {
                if viewModel.inspector.networkLogs.isEmpty {
                    Text("No network requests recorded yet.")
                        .font(.caption)
                        .foregroundStyle(DevDeckPalette.textMuted)
                        .padding(.top, 8)
                } else {
                    ForEach(viewModel.inspector.networkLogs.reversed()) { req in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                Text("\(req.status)")
                                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(req.ok ? DevDeckPalette.success : DevDeckPalette.danger)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background((req.ok ? DevDeckPalette.success : DevDeckPalette.danger).opacity(0.14))
                                    .clipShape(Capsule())

                                Text(req.method)
                                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(DevDeckPalette.textPrimary)

                                Spacer()

                                Text("\(req.durationMs) ms")
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundStyle(DevDeckPalette.textMuted)
                            }
                            Text(req.url)
                                .font(.caption2)
                                .foregroundStyle(DevDeckPalette.textSecondary)
                                .lineLimit(2)
                        }
                        .padding(9)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(DevDeckPalette.bg)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                }
            }
        }
    }

    private var storageTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                storageSection(title: "Local Storage", items: viewModel.inspector.localStorage)
                storageSection(title: "Session Storage", items: viewModel.inspector.sessionStorage)
                storageSection(title: "Cookies", items: viewModel.inspector.cookies)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func storageSection(title: String, items: [StorageEntryItem]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(title) (\(items.count))")
                .font(.caption.weight(.semibold))
                .foregroundStyle(DevDeckPalette.textSecondary)
            if items.isEmpty {
                Text("Empty")
                    .font(.caption2)
                    .foregroundStyle(DevDeckPalette.textMuted)
            } else {
                ForEach(items) { item in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.key)
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundStyle(DevDeckPalette.textPrimary)
                        Text(item.value)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(DevDeckPalette.textSecondary)
                            .lineLimit(2)
                    }
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(DevDeckPalette.bg)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
            }
        }
    }

    private func runRepl() {
        let trimmed = replExpr.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        viewModel.evalConsole(trimmed)
        replExpr = ""
    }

    private func logColor(_ level: String) -> Color {
        switch level {
        case "error": return DevDeckPalette.danger
        case "warn": return DevDeckPalette.warning
        default: return DevDeckPalette.textSecondary
        }
    }
}
