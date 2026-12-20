//
//  SubtitlePickerSheetView.swift
//  Palladium
//

import SwiftUI

/// Lists the subtitle languages a link actually offers so the user can pick
/// exact tracks instead of a preset language pattern.
struct SubtitlePickerSheetView: View {
    let url: String
    let cookieFilePath: String?
    let selectedCodes: Set<String>
    let embedsSubtitles: Bool
    let supportsEmbeddedSubtitles: Bool
    let onApply: (String, Bool) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var tracks: [SubtitleTrack] = []
    @State private var selection: Set<String> = []
    @State private var embedSelection = false
    @State private var isLoading = true
    @State private var isPlaylist = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            List {
                if isLoading {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("subtitle.picker.loading")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                } else if let errorMessage {
                    Section {
                        Text(verbatim: errorMessage)
                            .font(.caption)
                            .foregroundStyle(.red)
                        Button("subtitle.picker.retry") {
                            Task { await load() }
                        }
                        .font(.footnote.weight(.semibold))
                    }
                } else if tracks.isEmpty {
                    Text("subtitle.picker.empty")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    if isPlaylist {
                        Text("subtitle.picker.playlist_note")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }

                    if !manualTracks.isEmpty {
                        Section("subtitle.picker.manual_section") {
                            ForEach(manualTracks) { track in
                                row(for: track)
                            }
                        }
                    }

                    if !automaticTracks.isEmpty {
                        Section("subtitle.picker.auto_section") {
                            ForEach(automaticTracks) { track in
                                row(for: track)
                            }
                        }
                    }

                    Section {
                        Button("subtitle.picker.select_all") {
                            selection = Set(tracks.map(\.code))
                        }
                        .font(.footnote.weight(.semibold))

                        if !selection.isEmpty {
                            Button("subtitle.picker.clear") {
                                selection = []
                            }
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        }
                    }
                }

                if supportsEmbeddedSubtitles, !isLoading {
                    Section {
                        Toggle("subtitle.picker.embed", isOn: $embedSelection)
                            .font(.footnote)
                    }
                }
            }
            .navigationTitle("subtitle.picker.title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("common.cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("subtitle.picker.apply") {
                        let picked = tracks.filter { selection.contains($0.code) }
                        onApply(SubtitleSelectionPolicy.languagePattern(for: picked), embedSelection)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled(selection.isEmpty)
                }
            }
        }
        .task { await load() }
    }

    private var manualTracks: [SubtitleTrack] {
        tracks.filter { !$0.isAutomatic }
    }

    private var automaticTracks: [SubtitleTrack] {
        tracks.filter(\.isAutomatic)
    }

    private func row(for track: SubtitleTrack) -> some View {
        let isSelected = selection.contains(track.code)
        return Button {
            if isSelected {
                selection.remove(track.code)
            } else {
                selection.insert(track.code)
            }
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(isSelected ? Color.blue : Color.gray.opacity(0.55))
                    .padding(.top, 1)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(verbatim: track.displayName)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)

                        if track.isAutomatic {
                            Text("subtitle.picker.auto_badge")
                                .font(.caption2.weight(.semibold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.orange.opacity(0.16))
                                .foregroundStyle(.orange)
                                .clipShape(Capsule())
                        } else if track.hasAutomaticVersion {
                            Text("subtitle.picker.auto_available_badge")
                                .font(.caption2)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.gray.opacity(0.14))
                                .foregroundStyle(.secondary)
                                .clipShape(Capsule())
                        }

                        Spacer(minLength: 0)

                        Text(verbatim: track.code)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                    }

                    if !track.formatsText.isEmpty {
                        Text(verbatim: track.formatsText)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func load() async {
        isLoading = true
        errorMessage = nil
        let resolution = await PythonFlowRunner.resolveSubtitles(
            url: url,
            cookieFilePath: cookieFilePath
        )
        isLoading = false

        guard resolution.success else {
            errorMessage = resolution.errorMessage
                ?? String(localized: "subtitle.picker.failed", bundle: .app)
            return
        }

        tracks = resolution.tracks
        isPlaylist = resolution.isPlaylist
        let available = Set(resolution.tracks.map(\.code))
        selection = selectedCodes.intersection(available)
        if !supportsEmbeddedSubtitles {
            embedSelection = false
        } else {
            embedSelection = embedsSubtitles
        }
    }
}
