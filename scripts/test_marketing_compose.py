#!/usr/bin/env python3
"""Unit tests for scripts/marketing_compose.py trim and filter helpers."""

import unittest

import marketing_compose


class MarketingComposeTests(unittest.TestCase):
    def test_compute_ui_trim_standard(self) -> None:
        trim_start, trim_end, available_ui, speed_factor = marketing_compose.compute_ui_trim(
            ui_raw_dur=14.0,
            requested_start=0.3,
            requested_end=1.4,
            ui_window=9.2,
        )
        self.assertAlmostEqual(trim_start, 0.3)
        self.assertAlmostEqual(trim_end, 1.4)
        self.assertAlmostEqual(available_ui, 12.3)
        self.assertAlmostEqual(speed_factor, 12.3 / 9.2)

    def test_compute_ui_trim_clamps_short_video(self) -> None:
        trim_start, trim_end, available_ui, speed_factor = marketing_compose.compute_ui_trim(
            ui_raw_dur=3.0,
            requested_start=5.0,
            requested_end=5.0,
            ui_window=9.0,
        )
        self.assertAlmostEqual(trim_start, 1.0)
        self.assertAlmostEqual(trim_end, 0.0)
        self.assertAlmostEqual(available_ui, 2.0)
        self.assertAlmostEqual(speed_factor, 0.85)

    def test_compute_ui_trim_clamps_negative_requests(self) -> None:
        trim_start, trim_end, available_ui, _speed_factor = marketing_compose.compute_ui_trim(
            ui_raw_dur=10.0,
            requested_start=-1.5,
            requested_end=-0.5,
            ui_window=8.0,
        )
        self.assertAlmostEqual(trim_start, 0.0)
        self.assertAlmostEqual(trim_end, 0.0)
        self.assertAlmostEqual(available_ui, 10.0)

    def test_build_ui_filter_complex_uses_frame_accurate_trim(self) -> None:
        fc = marketing_compose.build_ui_filter_complex(
            trim_start=0.3,
            available_ui=12.0,
            speed_factor=1.3043,
            ui_frame_h=980,
            ui_y_offset=445,
        )
        self.assertIn("[1:v]trim=start=0.300:duration=12.000,setpts=(PTS-STARTPTS)/1.3043", fc)
        self.assertIn("scale=-2:980:flags=lanczos[ui]", fc)
        self.assertIn("overlay=(W-w)/2:445:shortest=0", fc)


if __name__ == "__main__":
    unittest.main()
