import unittest

from scripts.python_tests import helpers  # noqa: F401
from palladium_ytdlp.args import apply_audio_track_selection
from palladium_ytdlp.audio_tracks import audio_track_rows


class AudioTrackRowsTests(unittest.TestCase):
    def test_invalid_metadata_returns_no_rows(self):
        for info in (None, {}, {"formats": None}, {"formats": "unexpected"}, []):
            with self.subTest(info=info):
                self.assertEqual(audio_track_rows(info), [])

    def test_only_standalone_audio_formats_are_listed(self):
        rows = audio_track_rows({
            "formats": [
                {"format_id": "137", "vcodec": "avc1.640028", "acodec": "none", "ext": "mp4"},
                {"format_id": "18", "vcodec": "avc1.42001E", "acodec": "mp4a.40.2", "ext": "mp4"},
                {"format_id": "251", "vcodec": "none", "acodec": "opus", "ext": "webm", "abr": 136},
                {"format_id": "251", "vcodec": "none", "acodec": "opus", "ext": "webm", "abr": 136},
                {"format_id": "", "vcodec": "none", "acodec": "opus"},
                "not a dict",
            ],
        })
        self.assertEqual([row["id"] for row in rows], ["251"])

    def test_language_dub_fields_and_sizes_are_reported(self):
        rows = audio_track_rows({
            "formats": [
                {
                    "format_id": "140-drc",
                    "vcodec": "none",
                    "acodec": "mp4a.40.2",
                    "ext": "m4a",
                    "abr": 128,
                    "language": "zh-Hans",
                    "format_note": "Chinese (Simplified) (dubbed)",
                    "audio_track": {"display_name": "Chinese (Simplified)", "audio_is_default": False},
                    "filesize_approx": 5_000_000,
                },
                {
                    "format_id": "140",
                    "vcodec": "none",
                    "acodec": "mp4a.40.2",
                    "ext": "m4a",
                    "abr": 128,
                    "language": "en",
                    "audio_track": {"display_name": "English (original)", "audio_is_default": True},
                    "filesize": 6_000_000,
                },
            ],
        })
        self.assertEqual([row["id"] for row in rows], ["140", "140-drc"])
        self.assertTrue(rows[0]["is_default"])
        self.assertEqual(rows[0]["language"], "en")
        self.assertEqual(rows[0]["track_name"], "English (original)")
        self.assertFalse(rows[0]["filesize_is_approximate"])
        self.assertEqual(rows[1]["track_name"], "Chinese (Simplified)")
        self.assertTrue(rows[1]["filesize_is_approximate"])

    def test_rows_sort_by_default_then_language_then_bitrate(self):
        rows = audio_track_rows({
            "formats": [
                {"format_id": "a", "vcodec": "none", "acodec": "opus", "language": "ja", "abr": 64},
                {"format_id": "b", "vcodec": "none", "acodec": "opus", "language": "ja", "abr": 160},
                {"format_id": "c", "vcodec": "none", "acodec": "mp4a", "language": "en", "abr": 48},
                {
                    "format_id": "d",
                    "vcodec": "none",
                    "acodec": "mp4a",
                    "language": "ja",
                    "abr": 128,
                    "audio_track": {"audio_is_default": True},
                },
            ],
        })
        self.assertEqual([row["id"] for row in rows], ["d", "c", "b", "a"])


class ApplyAudioTrackSelectionTests(unittest.TestCase):
    def test_empty_selection_leaves_arguments_untouched(self):
        preset = ["--merge-output-format", "mp4"]
        extra = ["-f", "137+bestaudio"]
        self.assertEqual(apply_audio_track_selection(preset, extra, "", "auto_video"), (preset, extra))

    def test_mute_preset_keeps_its_format_selection(self):
        preset = ["-f", "bv/bestvideo"]
        self.assertEqual(
            apply_audio_track_selection(preset, [], "251", "mute"),
            (preset, []),
        )

    def test_video_preset_without_format_gets_a_forced_audio_track(self):
        preset_args, extra_args = apply_audio_track_selection(["--merge-output-format", "mp4"], [], "251", "auto_video")
        self.assertEqual(preset_args, ["--merge-output-format", "mp4", "-f", "bv*+251/b"])
        self.assertEqual(extra_args, [])

    def test_user_format_option_wins_and_is_rewritten(self):
        preset_args, extra_args = apply_audio_track_selection([], ["--format", "137+bestaudio"], "251", "auto_video")
        self.assertEqual(extra_args, ["--format", "137+251"])

    def test_unrelated_format_option_keeps_a_fallback_chain(self):
        preset_args, extra_args = apply_audio_track_selection([], ["-f", "bv*+ba/b"], "251", "custom")
        self.assertEqual(extra_args, ["-f", "bv*+251/bv*+ba/b"])

    def test_audio_preset_replaces_its_extraction_selector(self):
        preset_args, extra_args = apply_audio_track_selection(
            ["-f", "ba[acodec^=mp3]/ba/b", "-x", "--audio-format", "mp3"],
            [],
            "251",
            "audio",
        )
        self.assertEqual(preset_args, ["-f", "251", "-x", "--audio-format", "mp3"])

    def test_comma_selection_is_split_and_deduplicated(self):
        preset_args, extra_args = apply_audio_track_selection([], [], " 140 , 251 ,140,", "auto_video")
        self.assertEqual(
            preset_args,
            [
                "-f", "bv*+140+251/bv*+140/b",
                "--audio-multistreams",
                "--merge-output-format", "mkv",
            ],
        )
        self.assertEqual(extra_args, [])

    def test_multiple_tracks_switch_the_container_to_mkv(self):
        preset_args, extra_args = apply_audio_track_selection(
            ["--merge-output-format", "mp4", "--remux-video", "mp4", "-S", "vcodec:h264"],
            [],
            "140,251",
            "auto_video",
        )
        self.assertEqual(
            preset_args,
            [
                "-S", "vcodec:h264",
                "-f", "bv*+140+251/bv*+140/b",
                "--audio-multistreams",
                "--merge-output-format", "mkv",
            ],
        )
        self.assertEqual(extra_args, [])

    def test_multiple_tracks_respect_a_user_format_option(self):
        preset_args, extra_args = apply_audio_track_selection(
            [],
            ["--format", "137+bestaudio"],
            "140,251",
            "auto_video",
        )
        self.assertEqual(
            extra_args,
            [
                "--format", "bv*+140+251/bv*+140/b",
                "--audio-multistreams",
                "--merge-output-format", "mkv",
            ],
        )

    def test_audio_preset_keeps_only_the_first_track_when_several_are_chosen(self):
        preset_args, extra_args = apply_audio_track_selection(
            ["-f", "ba[acodec^=mp3]/ba/b", "-x", "--audio-format", "mp3"],
            [],
            "140,251",
            "audio",
        )
        self.assertEqual(preset_args, ["-f", "140", "-x", "--audio-format", "mp3"])


if __name__ == "__main__":
    unittest.main()
