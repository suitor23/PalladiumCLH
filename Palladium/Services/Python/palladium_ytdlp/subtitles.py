"""Subtitle metadata helpers for the per-link subtitle picker.

This module intentionally avoids importing yt-dlp so the row building can be
unit tested without the iOS runtime.
"""

# Ordered by how well each subtitle format survives embedding into a container.
SUBTITLE_FORMAT_PRIORITY = ("vtt", "srt", "ass", "ttml", "srv3", "srv2", "srv1", "json3")


def _format_entries(entries):
    if not isinstance(entries, (list, tuple)):
        return []
    return [entry for entry in entries if isinstance(entry, dict)]


def subtitle_formats(entries):
    """Return the distinct subtitle file extensions offered for one language."""
    extensions = []
    for entry in _format_entries(entries):
        extension = str(entry.get("ext") or "").strip().lower()
        if extension and extension not in extensions:
            extensions.append(extension)
    preferred = [extension for extension in SUBTITLE_FORMAT_PRIORITY if extension in extensions]
    return preferred + [extension for extension in extensions if extension not in preferred]


def subtitle_label(entries):
    """Return the first human readable track name, when yt-dlp supplies one."""
    for entry in _format_entries(entries):
        label = str(entry.get("name") or "").strip()
        if label:
            return label
    return ""


def build_subtitle_track_rows(info):
    """Flatten yt-dlp subtitle metadata into one row per language.

    Manual tracks come first. A language that exists as both a manual and an
    automatic track is listed once, as manual, with ``has_automatic`` set.
    """
    if not isinstance(info, dict):
        return []
    manual = info.get("subtitles")
    automatic = info.get("automatic_captions")
    manual = manual if isinstance(manual, dict) else {}
    automatic = automatic if isinstance(automatic, dict) else {}

    rows = []
    for code, entries in manual.items():
        code = str(code).strip()
        if not code:
            continue
        rows.append({
            "code": code,
            "is_automatic": False,
            "has_automatic": code in automatic,
            "formats": subtitle_formats(entries),
            "label": subtitle_label(entries),
        })
    for code, entries in automatic.items():
        code = str(code).strip()
        if not code or code in manual:
            continue
        rows.append({
            "code": code,
            "is_automatic": True,
            "has_automatic": True,
            "formats": subtitle_formats(entries),
            "label": subtitle_label(entries),
        })
    rows.sort(key=lambda row: (row["is_automatic"], row["code"].lower()))
    return rows
