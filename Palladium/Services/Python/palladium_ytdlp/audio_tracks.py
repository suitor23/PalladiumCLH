"""Audio track helpers for the per-link audio picker.

This module intentionally avoids importing yt-dlp so the row building can be
unit tested without the iOS runtime.
"""

# Order used when a language offers the same track in several containers.
CONTAINER_PRIORITY = ("m4a", "mp4", "webm", "ogg", "opus", "mp3")


def _as_float(value):
    try:
        number = float(value)
    except (TypeError, ValueError):
        return 0.0
    return number if number > 0 else 0.0


def _audio_track_info(entry):
    track = entry.get("audio_track")
    return track if isinstance(track, dict) else {}


def audio_track_rows(info):
    """Flatten yt-dlp's audio-only formats into one row per selectable track.

    Rows keep the exact ``format_id`` so the download can force one track,
    including language dubs and each container/bitrate the site offers.
    """
    if not isinstance(info, dict):
        return []

    formats = info.get("formats")
    if not isinstance(formats, (list, tuple)):
        return []

    seen = set()
    rows = []
    for entry in formats:
        if not isinstance(entry, dict):
            continue
        if str(entry.get("vcodec") or "none").lower() != "none":
            continue
        if str(entry.get("acodec") or "none").lower() == "none":
            continue

        format_id = str(entry.get("format_id") or "").strip()
        if not format_id or format_id in seen:
            continue
        seen.add(format_id)

        track = _audio_track_info(entry)
        bitrate = _as_float(entry.get("abr") or entry.get("tbr"))
        filesize = entry.get("filesize") or entry.get("filesize_approx")
        rows.append({
            "id": format_id,
            "extension": str(entry.get("ext") or "").strip().lower(),
            "codec": str(entry.get("acodec") or "").strip(),
            "bitrate": bitrate or None,
            "language": str(entry.get("language") or track.get("id") or "").strip(),
            "track_name": str(track.get("display_name") or entry.get("format_note") or "").strip(),
            "is_default": bool(track.get("audio_is_default")),
            "channels": entry.get("audio_channels"),
            "filesize": filesize,
            "filesize_is_approximate": not entry.get("filesize") and bool(entry.get("filesize_approx")),
            "format_note": str(entry.get("format_note") or "").strip(),
        })

    rows.sort(key=lambda row: (
        not row["is_default"],
        str(row["language"]).lower(),
        str(row["track_name"]).lower(),
        -_as_float(row["bitrate"]),
        row["id"],
    ))
    return rows
