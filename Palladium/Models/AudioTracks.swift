import Foundation

/// One selectable audio track reported by yt-dlp for a link.
struct AudioTrackInfo: Identifiable, Hashable, Sendable {
    let id: String
    let fileExtension: String
    let codec: String
    let bitrate: Double?
    let language: String
    let trackName: String
    let isDefault: Bool
    let fileSize: Int64?
    let fileSizeIsApproximate: Bool

    var codecLabel: String {
        let lowered = codec.lowercased()
        if lowered.hasPrefix("mp4a") || lowered.hasPrefix("aac") { return "AAC" }
        if lowered.hasPrefix("opus") { return "Opus" }
        if lowered.hasPrefix("vorbis") { return "Vorbis" }
        if lowered.hasPrefix("mp3") { return "MP3" }
        if lowered.hasPrefix("ec-3") || lowered.hasPrefix("ac-3") { return "Dolby" }
        if lowered.hasPrefix("flac") { return "FLAC" }
        return codec.isEmpty ? fileExtension.uppercased() : codec
    }

    var containerLabel: String {
        fileExtension.isEmpty ? "" : fileExtension.uppercased()
    }

    var languageLabel: String {
        let identifier = language.replacingOccurrences(of: "_", with: "-")
        guard !identifier.isEmpty,
              let localized = Locale.current.localizedString(forIdentifier: identifier),
              !localized.isEmpty else {
            return trackName
        }
        return localized
    }

    var heading: String {
        let language = languageLabel
        if !language.isEmpty { return language }
        return trackName.isEmpty ? id : trackName
    }

    var secondaryText: String {
        var parts: [String] = []
        if !trackName.isEmpty, trackName != heading {
            parts.append(trackName)
        }
        if let bitrate, bitrate > 0 {
            parts.append("\(Int(bitrate.rounded())) kbps")
        }
        if !containerLabel.isEmpty {
            parts.append(containerLabel)
        }
        return parts.joined(separator: " · ")
    }

    var sizeText: String? {
        guard let fileSize, fileSize > 0 else { return nil }
        let size = ByteCountFormatter.string(fromByteCount: fileSize, countStyle: .binary)
        return fileSizeIsApproximate ? "≈\(size)" : size
    }
}

/// The audio tracks a link really offers, plus what yt-dlp printed.
struct AudioTrackResolution: Sendable {
    let title: String
    let isPlaylist: Bool
    let tracks: [AudioTrackInfo]
    let outputText: String
    let success: Bool
    let errorMessage: String?
}

enum AudioTrackSelectionPolicy {
    /// Parses a comma separated selection, keeping order and dropping duplicates.
    static func formatIDs(from value: String) -> [String] {
        var ids: [String] = []
        for part in value.split(separator: ",") {
            let trimmed = part.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty, !ids.contains(trimmed) {
                ids.append(trimmed)
            }
        }
        return ids
    }

    /// `-f` values mean these tracks are forced; empty keeps preset logic.
    static func normalizedFormatID(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Label used in the download options summary.
    static func summaryText(for tracks: [AudioTrackInfo], selectedIDs: [String]) -> String? {
        guard !selectedIDs.isEmpty else { return nil }
        if selectedIDs.count > 1 {
            return String(
                format: String(localized: "audio.picker.summary.multi", bundle: .app),
                selectedIDs.count
            )
        }
        guard let track = tracks.first(where: { $0.id == selectedIDs[0] }) else { return selectedIDs[0] }
        return track.heading
    }
}
