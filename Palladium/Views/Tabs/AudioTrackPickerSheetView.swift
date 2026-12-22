//
//  AudioTrackPickerSheetView.swift
//  Palladium
//

import SwiftUI

private struct AudioTrackGroup: Identifiable {
    let id: String
    let title: String
    let tracks: [AudioTrackInfo]
}

/// Lists the audio tracks a link actually offers. Several tracks can be kept in
/// one file, which is how a player can switch between dubs during playback.
struct AudioTrackPickerSheetView: View {
    let url: String
    let cookieFilePath: String?
    let selectedIDs: Set<String>
    let onApply: ([String], String) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var tracks: [AudioTrackInfo] = []
    @State private var selection: Set<String> = []
    @State private var isLoading = true
    @State private var isPlaylist = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            List {
                if isLoading {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("audio.picker.loading")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                } else if let errorMessage {
                    Section {
                        Text(verbatim: errorMessage)
                            .font(.caption)
                            .foregroundStyle(.red)
                        Button("audio.picker.retry") {
                            Task { await load() }
                        }
                        .font(.footnote.weight(.semibold))
                    }
                } else {
                    if isPlaylist {
                        Text("audio.picker.playlist_note")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }

                    Section {
                        automaticRow
                    }

                    if tracks.isEmpty {
                        Text("audio.picker.empty")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(groups) { group in
                            Section {
                                ForEach(group.tracks) { track in
                                    row(for: track)
                                }
                            } header: {
                                Text(verbatim: group.title)
                            }
                        }
                    }

                    Section {
                        Text("audio.picker.multi_help")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if selection.count > 1 {
                            Text(
                                String(
                                    format: String(localized: "audio.picker.selected_count", bundle: .app),
                                    selection.count
                                )
                            )
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.orange)
                        }
                    }
                }
            }
            .navigationTitle("audio.picker.title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("common.cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("audio.picker.apply") {
                        onApply(orderedSelection, selectionHeading)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .task { await load() }
    }

    private var automaticRow: some View {
        let isSelected = selection.isEmpty
        return Button {
            selection = []
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(isSelected ? Color.blue : Color.gray.opacity(0.55))
                    .padding(.top, 1)
                VStack(alignment: .leading, spacing: 3) {
                    Text("audio.picker.automatic")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text("audio.picker.automatic_help")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func row(for track: AudioTrackInfo) -> some View {
        let isSelected = selection.contains(track.id)
        return Button {
            if isSelected {
                selection.remove(track.id)
            } else {
                selection.insert(track.id)
            }
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: isSelected ? "checkmark.square.fill" : "square")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(isSelected ? Color.blue : Color.gray.opacity(0.55))
                    .padding(.top, 1)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(verbatim: headingText(for: track))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)

                        if track.isDefault {
                            Text("audio.picker.default_badge")
                                .font(.caption2.weight(.semibold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.blue.opacity(0.14))
                                .foregroundStyle(.blue)
                                .clipShape(Capsule())
                        }

                        Spacer(minLength: 0)

                        Text(verbatim: track.codecLabel)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                    }

                    if !track.secondaryText.isEmpty {
                        Text(verbatim: track.secondaryText)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    if let sizeText = track.sizeText {
                        Text(verbatim: sizeText)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func headingText(for track: AudioTrackInfo) -> String {
        let heading = track.heading
        return heading.isEmpty ? track.id : heading
    }

    /// Keeps the order the site reports so the first pick stays the default track.
    private var orderedSelection: [String] {
        tracks.filter { selection.contains($0.id) }.map(\.id)
    }

    private var selectionHeading: String {
        guard orderedSelection.count == 1,
              let track = tracks.first(where: { $0.id == orderedSelection[0] }) else { return "" }
        return headingText(for: track)
    }

    private var groups: [AudioTrackGroup] {
        var order: [String] = []
        var buckets: [String: [AudioTrackInfo]] = [:]
        for track in tracks {
            let key = "\(track.language)|\(track.trackName)"
            if buckets[key] == nil {
                order.append(key)
            }
            buckets[key, default: []].append(track)
        }
        return order.map { key in
            let items = buckets[key] ?? []
            return AudioTrackGroup(id: key, title: items.first?.heading ?? key, tracks: items)
        }
    }

    private func load() async {
        isLoading = true
        errorMessage = nil
        let resolution = await PythonFlowRunner.resolveAudioTracks(
            url: url,
            cookieFilePath: cookieFilePath
        )
        isLoading = false

        guard resolution.success else {
            errorMessage = resolution.errorMessage
                ?? String(localized: "audio.picker.failed", bundle: .app)
            return
        }

        tracks = resolution.tracks
        isPlaylist = resolution.isPlaylist
        let available = Set(resolution.tracks.map(\.id))
        selection = selectedIDs.intersection(available)
    }
}
