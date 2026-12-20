import unittest

from scripts.python_tests import helpers  # noqa: F401
from palladium_ytdlp.subtitles import build_subtitle_track_rows, subtitle_formats


class SubtitleTrackRowsTests(unittest.TestCase):
    def test_missing_and_invalid_metadata_returns_no_rows(self):
        for info in (None, {}, {"subtitles": None}, {"subtitles": "unexpected"}, []):
            with self.subTest(info=info):
                self.assertEqual(build_subtitle_track_rows(info), [])

    def test_manual_tracks_are_listed_before_automatic_ones(self):
        rows = build_subtitle_track_rows({
            "automatic_captions": {"es": [{"ext": "vtt"}]},
            "subtitles": {"zh-Hans": [{"ext": "vtt", "name": "简体中文"}]},
        })
        self.assertEqual([row["code"] for row in rows], ["zh-Hans", "es"])
        self.assertEqual([row["is_automatic"] for row in rows], [False, True])

    def test_language_with_both_tracks_is_listed_once_as_manual(self):
        rows = build_subtitle_track_rows({
            "subtitles": {"en": [{"ext": "vtt"}]},
            "automatic_captions": {"en": [{"ext": "vtt"}], "ja": [{"ext": "vtt"}]},
        })
        english = [row for row in rows if row["code"] == "en"]
        self.assertEqual(len(english), 1)
        self.assertFalse(english[0]["is_automatic"])
        self.assertTrue(english[0]["has_automatic"])
        self.assertEqual([row["code"] for row in rows], ["en", "ja"])

    def test_formats_are_deduplicated_and_ordered(self):
        self.assertEqual(
            subtitle_formats([
                {"ext": "srt"},
                {"ext": "vtt"},
                {"ext": "srt"},
                {"ext": ""},
                {"ext": "  "},
                "not a dict",
            ]),
            ["vtt", "srt"],
        )

    def test_label_uses_first_name_available(self):
        rows = build_subtitle_track_rows({
            "subtitles": {
                "fr": [{"ext": "vtt"}, {"ext": "srt", "name": "Français"}],
                "de": [{"ext": "vtt"}],
            },
        })
        labels = {row["code"]: row["label"] for row in rows}
        self.assertEqual(labels["fr"], "Français")
        self.assertEqual(labels["de"], "")

    def test_rows_sort_by_automatic_flag_then_code(self):
        rows = build_subtitle_track_rows({
            "subtitles": {"zh-Hant": [{"ext": "vtt"}], "en": [{"ext": "vtt"}]},
            "automatic_captions": {"zh-Hans": [{"ext": "vtt"}], "ar": [{"ext": "vtt"}]},
        })
        self.assertEqual([row["code"] for row in rows], ["en", "zh-Hant", "ar", "zh-Hans"])


if __name__ == "__main__":
    unittest.main()
