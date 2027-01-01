import SwiftUI

struct AtlasDrawerView: View {
    @ObservedObject var viewModel: DevDeckViewModel
    @State private var query = ""
    @State private var clipNote = ""
    @State private var showClipComposer = false

    private var isVaultConfigured: Bool {
        !viewModel.settings.atlasVaultRepo.isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack {
                Label("ATLAS", systemImage: "book.closed")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(DevDeckPalette.textPrimary)

                Spacer()

                if !viewModel.settings.atlasPwaUrl.isEmpty {
                    Button {
                        viewModel.openOrFocusAtlasPwa()
                    } label: {
                        Label("Open App", systemImage: "arrow.up.right.square")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(DevDeckPalette.textSecondary)
                    }
                    .buttonStyle(.plain)
                }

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

            if !isVaultConfigured {
                // Friendly, clear onboarding card
                VStack(alignment: .leading, spacing: 10) {
                    Text("Connect your ATLAS vault")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(DevDeckPalette.textPrimary)
                    Text("Search your notes and save web pages straight to your Markdown vault without overwriting existing notes.")
                        .font(.caption)
                        .foregroundStyle(DevDeckPalette.textSecondary)
                        .lineSpacing(3)
                    Button("Open Settings") {
                        viewModel.showSettings = true
                    }
                    .buttonStyle(.borderedProminent)
                    .font(.caption.weight(.medium))
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(DevDeckPalette.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(DevDeckPalette.border, lineWidth: 1)
                )
                Spacer()
            } else if let path = viewModel.atlasSelectedNotePath {
                // Calm ATLAS note reader
                noteReaderView(path: path)
            } else {
                // Vault status pill + Save Page action
                HStack(spacing: 6) {
                    Circle()
                        .fill(DevDeckPalette.success)
                        .frame(width: 7, height: 7)
                    Text(viewModel.settings.atlasVaultRepo)
                        .font(.caption2)
                        .foregroundStyle(DevDeckPalette.textSecondary)
                        .lineLimit(1)
                    Spacer()
                    Text("\(viewModel.settings.atlasClipFolder)/")
                        .font(.caption2.monospaced())
                        .foregroundStyle(DevDeckPalette.textMuted)
                }

                // Quick Save to ATLAS card
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Button {
                            viewModel.clipActivePageToAtlas(extraNotes: clipNote)
                            clipNote = ""
                            showClipComposer = false
                        } label: {
                            Label("Save Current Page", systemImage: "bookmark.fill")
                                .font(.caption.weight(.medium))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                        }
                        .buttonStyle(.borderedProminent)

                        Button {
                            withAnimation(.easeOut(duration: 0.15)) {
                                showClipComposer.toggle()
                            }
                        } label: {
                            Image(systemName: showClipComposer ? "chevron.up" : "note.text.badge.plus")
                                .font(.system(size: 13))
                                .foregroundStyle(DevDeckPalette.textPrimary)
                                .frame(width: 34, height: 34)
                                .background(DevDeckPalette.surfaceElevated)
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .stroke(DevDeckPalette.border, lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)
                        .help("Add a note before saving")
                    }

                    if showClipComposer {
                        TextField("Add a quick thought for this clip...", text: $clipNote)
                            .font(.caption)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(DevDeckPalette.bg)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .stroke(DevDeckPalette.border, lineWidth: 1)
                            )
                    }
                }

                // Clean search field
                HStack(spacing: 8) {
                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 12))
                            .foregroundStyle(DevDeckPalette.textMuted)
                        TextField("Search notes...", text: $query)
                            .font(.subheadline)
                            .submitLabel(.search)
                            .onSubmit { viewModel.searchAtlasNotes(query) }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(DevDeckPalette.bg)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .stroke(DevDeckPalette.border, lineWidth: 1)
                    )

                    Button {
                        viewModel.searchAtlasNotes(query)
                    } label: {
                        if viewModel.atlasLoading {
                            ProgressView().controlSize(.small)
                        } else {
                            Text("Find")
                                .font(.caption.weight(.medium))
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.atlasLoading)
                }

                Divider().overlay(DevDeckPalette.border)

                // Note results list
                if viewModel.atlasNotes.isEmpty {
                    VStack(spacing: 8) {
                        Spacer()
                        Image(systemName: "doc.text.magnifyingglass")
                            .font(.system(size: 24))
                            .foregroundStyle(DevDeckPalette.textMuted)
                        Text("Search your vault to browse notes.")
                            .font(.caption)
                            .foregroundStyle(DevDeckPalette.textSecondary)
                        Button("Browse Recent Notes") {
                            viewModel.searchAtlasNotes("")
                        }
                        .font(.caption.weight(.medium))
                        .buttonStyle(.bordered)
                        Spacer()
                    }
                    .frame(maxWidth: .infinity)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 6) {
                            ForEach(viewModel.atlasNotes) { note in
                                Button {
                                    viewModel.openAtlasNote(note.path)
                                } label: {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(note.title)
                                            .font(.subheadline.weight(.medium))
                                            .foregroundStyle(DevDeckPalette.textPrimary)
                                            .lineLimit(1)
                                        Text(folderBreadcrumb(for: note.path))
                                            .font(.caption2)
                                            .foregroundStyle(DevDeckPalette.textMuted)
                                            .lineLimit(1)
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 10)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(DevDeckPalette.surfaceElevated)
                                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
        }
        .padding(14)
        .background(DevDeckPalette.surface)
    }

    private func noteReaderView(path: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Button {
                    viewModel.atlasSelectedNotePath = nil
                } label: {
                    Label("Back", systemImage: "chevron.left")
                        .font(.caption.weight(.medium))
                }
                .buttonStyle(.plain)
                .foregroundStyle(DevDeckPalette.accent)

                Spacer()

                Text(folderBreadcrumb(for: path))
                    .font(.caption2)
                    .foregroundStyle(DevDeckPalette.textMuted)
                    .lineLimit(1)
            }

            Divider().overlay(DevDeckPalette.border)

            ScrollView {
                Text(viewModel.atlasSelectedNoteContent)
                    .font(.system(size: 13))
                    .lineSpacing(5)
                    .foregroundStyle(DevDeckPalette.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
        }
    }

    private func folderBreadcrumb(for path: String) -> String {
        let parts = path.split(separator: "/")
        if parts.count <= 1 { return "Vault Root" }
        return parts.dropLast().joined(separator: " / ")
    }
}
