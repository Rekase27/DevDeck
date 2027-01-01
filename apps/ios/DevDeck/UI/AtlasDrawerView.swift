import SwiftUI

struct AtlasDrawerView: View {
    @ObservedObject var viewModel: DevDeckViewModel
    @State private var query = ""
    @State private var clipNote = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("ATLAS Second Brain")
                    .font(.headline)
                    .foregroundStyle(DevDeckPalette.teal)
                Spacer()
                Button("Close") { viewModel.sideDrawer = .none }
                    .font(.caption)
            }

            Text(
                viewModel.settings.atlasVaultRepo.isEmpty
                    ? "Configure Vault Repo in Settings"
                    : "Repo: \(viewModel.settings.atlasVaultRepo) · Folder: \(viewModel.settings.atlasClipFolder)/"
            )
            .font(.caption2)
            .foregroundStyle(DevDeckPalette.textMuted)

            HStack(spacing: 6) {
                Button("Clip Page to ATLAS") {
                    viewModel.clipActivePageToAtlas(extraNotes: clipNote)
                    clipNote = ""
                }
                .buttonStyle(.borderedProminent)
                .tint(DevDeckPalette.teal)
                .font(.caption2)

                Button("Open ATLAS PWA") {
                    viewModel.openOrFocusAtlasPwa()
                }
                .buttonStyle(.bordered)
                .font(.caption2)
            }

            TextField("Optional note for clip", text: $clipNote)
                .textFieldStyle(.roundedBorder)

            HStack {
                TextField("Search vault notes", text: $query)
                    .textFieldStyle(.roundedBorder)
                Button("Search") { viewModel.searchAtlasNotes(query) }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.atlasLoading)
            }

            Divider().overlay(DevDeckPalette.border)

            if let path = viewModel.atlasSelectedNotePath {
                HStack {
                    Text(path).font(.caption.bold()).foregroundStyle(DevDeckPalette.teal).lineLimit(1)
                    Spacer()
                    Button("Back") { viewModel.atlasSelectedNotePath = nil }.font(.caption2)
                }
                ScrollView {
                    Text(viewModel.atlasSelectedNoteContent)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(DevDeckPalette.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                List(viewModel.atlasNotes) { note in
                    Button {
                        viewModel.openAtlasNote(note.path)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(note.title).font(.subheadline).foregroundStyle(DevDeckPalette.textPrimary)
                            Text(note.path).font(.caption2).foregroundStyle(DevDeckPalette.textMuted)
                        }
                    }
                    .listRowBackground(DevDeckPalette.surface)
                }
                .listStyle(.plain)
            }
        }
        .padding(10)
        .background(DevDeckPalette.surface)
    }
}
