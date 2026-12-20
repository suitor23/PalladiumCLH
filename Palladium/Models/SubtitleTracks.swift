import Foundation

/// One subtitle language offered by a link, as reported by yt-dlp.
struct SubtitleTrack: Identifiable, Hashable, Sendable {
    let code: String
    let isAutomatic: Bool
    let hasAutomaticVersion: Bool
    let formats: [String]
    let label: String

    var id: String { "\(code)#\(isAutomatic ? "auto" : "manual")" }

    /// `en-orig` and `en-default` are the same language to a reader.
    var languageCode: String {
        var trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines)
        for suffix in ["-orig", "-default"] where trimmed.lowercased().hasSuffix(suffix) {
            trimmed = String(trimmed.dropLast(suffix.count))
        }
        return trimmed
    }

    var displayName: String {
        let identifier = languageCode.replacingOccurrences(of: "_", with: "-")
        if let localized = Locale.current.localizedString(forIdentifier: identifier),
           !localized.isEmpty {
            return localized
        }
        if !label.isEmpty { return label }
        return code
    }

    var formatsText: String {
        formats.map { $0.uppercased() }.joined(separator: " · ")
    }
}

/// The subtitle languages a link really offers, plus what yt-dlp printed.
struct SubtitleTrackResolution: Sendable {
    let title: String
    let isPlaylist: Bool
    let tracks: [SubtitleTrack]
    let outputText: String
    let success: Bool
    let errorMessage: String?
}

enum SubtitleSelectionPolicy {
    /// Splits a `--sub-langs` value into the exact language codes it lists.
    /// Regex patterns such as `zh.*` match nothing specific, so they are dropped.
    static func exactCodes(from pattern: String) -> Set<String> {
        let codes = pattern
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && !$0.contains("*") && !$0.contains("?") }
        return Set(codes)
    }

    /// Builds the `--sub-langs` value for a selection. Manual tracks win when a
    /// language is offered both ways, and yt-dlp keeps the first match.
    static func languagePattern(for tracks: [SubtitleTrack]) -> String {
        let ordered = tracks
            .sorted { lhs, rhs in
                if lhs.isAutomatic != rhs.isAutomatic { return !lhs.isAutomatic }
                return lhs.code.localizedCaseInsensitiveCompare(rhs.code) == .orderedAscending
            }
            .map(\.code)
        var seen = Set<String>()
        return ordered.filter { seen.insert($0.lowercased()).inserted }.joined(separator: ",")
    }
}
