import importlib.util
import json
import tempfile
import unittest
from datetime import datetime, timedelta, timezone
from pathlib import Path
from unittest.mock import Mock

SPEC = importlib.util.spec_from_file_location("growth_analytics", Path(__file__).parents[1] / "analytics.py")
analytics = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(analytics)

START = datetime(2026, 2, 1, tzinfo=timezone.utc)
CHANNEL = "sample-channel"
VIDEO = "abc123_-qwe"


def put(path, obj):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(obj))


def public(vid):
    return {"id": vid, "snippet": {"channelId": CHANNEL, "publishedAt": "2026-02-01T02:00:00+02:00"},
            "status": {"privacyStatus": "public"}, "statistics": {"viewCount": "10", "likeCount": "0"}}


class AnalyticsTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        root = Path(temp.name)
        self.source, self.state = root / "src" / "marketing", root / "growth"
        self.config = {"enabled": True, "product": "Demo", "youtube": {"channel_id": CHANNEL, "handle": "@test"}}
        put(self.source / "accounts.yaml", self.config)
        self.verify = Mock(return_value={"id": CHANNEL})
        self.get = Mock(return_value={"items": [public(VIDEO)]})
        self.report = self.state / "marketing" / "LEARNINGS.md"
        self.result = self.state / "marketing" / "analytics" / f"{VIDEO}.json"

    def register(self, vid=VIDEO, **fields):
        item = {"product": "Demo", "campaign_id": vid, "hook": "Why | now?",
                "publication": {"status": "published", "url": f"https://youtube.com/shorts/{vid}",
                                "published_date": "1999-01-01"}, **fields}
        put(self.source / "campaigns" / vid / "manifest.json", item)

    def sample(self, hours):
        return analytics.collect(self.source, self.state, self.get, self.verify, START + timedelta(hours=hours))

    def test_real_age_and_idempotent_snapshots(self):
        self.register()
        self.sample(1)
        self.verify.assert_called_with(self.config)
        self.get.return_value["items"][0]["statistics"]["viewCount"] = "55"
        self.sample(24.5)
        first = self.result.read_bytes(), self.report.read_bytes()
        self.get.return_value["items"][0]["statistics"]["viewCount"] = "400"
        self.sample(25)
        self.assertEqual(first, (self.result.read_bytes(), self.report.read_bytes()))
        self.sample(72)
        self.sample(169.75)
        self.sample(210)
        data = analytics.read(self.result)
        self.assertEqual(data["published_at"], "2026-02-01T00:00:00Z")
        samples = data["snapshots"]
        self.assertEqual(set(samples), {"baseline", "24h", "72h", "7d"})
        self.assertEqual(samples["baseline"]["views"], 10)
        self.assertEqual(samples["24h"], {"observed_at": "2026-02-02T00:30:00Z", "age_hours": 24.5,
                                           "views": 55, "likes": 0, "comments": None})
        self.assertIn("Why &#124; now?", self.report.read_text())
        self.assertIn("Collect more matched observations", self.report.read_text())
        self.assertNotIn("Median views", self.report.read_text())

    def test_missed_windows_do_not_backfill(self):
        self.register()
        self.sample(-1)
        self.assertFalse(self.result.exists())
        for hours in (26, 75, 170):
            self.sample(hours)
        samples = analytics.read(self.result)["snapshots"]
        self.assertEqual(list(samples), ["baseline"])
        self.assertEqual(samples["baseline"]["age_hours"], 26)

    def test_only_public_owned_and_requested_videos(self):
        self.register()
        video = self.get.return_value["items"][0]
        self.get.return_value["items"].append(public("unexpected1"))
        for status in ("unlisted", "private"):
            video["status"]["privacyStatus"] = status
            self.assertEqual(self.sample(24), 0)
        video["status"]["privacyStatus"] = "public"
        video["snippet"]["channelId"] = "other"
        self.assertEqual(self.sample(24), 0)
        self.assertFalse(self.result.exists())
        self.assertNotIn(VIDEO, self.report.read_text())

    def test_receipts_require_a_matching_publication(self):
        sha = "a" * 64
        self.register(archive={"sha256": sha}, publication={"status": "pending"})
        receipt = self.state / "receipts" / f"{sha}.json"
        record = {"campaign_id": VIDEO, "video_id": VIDEO, "sha256": sha, "status": "published"}
        for change in ({"status": "processing"}, {"sha256": "b" * 64},
                       {"campaign_id": "other"}, {"product": "other"}, {"channel_id": "other"}):
            put(receipt, {**record, **change})
            self.assertEqual(self.sample(24), 0)
        self.get.assert_not_called()
        put(receipt, record)
        self.assertEqual(self.sample(24), 1)
        self.assertIn("24h", analytics.read(self.result)["snapshots"])

    def test_dedup_and_fifty_per_request(self):
        for n in range(53):
            self.register(f"{n:011}")
        self.register("duplicate", publication={"status": "published", "video_id": "00000000001"})
        self.get.side_effect = lambda resource, **params: {"items": [public(v) for v in params["id"].split(",")]}
        self.assertEqual(self.sample(24), 53)
        self.assertEqual([len(call.kwargs["id"].split(",")) for call in self.get.call_args_list], [50, 3])
        self.assertIn("Median views at 24h across 53 videos", self.report.read_text())

    def test_disabled_or_wrong_channel_and_protected_output(self):
        self.register()
        put(self.source / "accounts.yaml", {**self.config, "enabled": False})
        self.assertEqual(self.sample(1), 0)
        self.verify.assert_not_called()
        put(self.source / "accounts.yaml", self.config)
        self.verify.return_value = {"id": "other"}
        with self.assertRaises(ValueError):
            self.sample(1)
        self.verify.return_value = {"id": CHANNEL}
        self.report.parent.mkdir(parents=True)
        self.report.write_text("manual")
        with self.assertRaises(ValueError):
            self.sample(1)
        self.assertEqual(self.report.read_text(), "manual")
        self.state = self.source.parent
        with self.assertRaises(ValueError):
            self.sample(1)
        self.get.assert_not_called()

    def test_reject_state_symlink(self):
        self.register()
        self.state.mkdir()
        (self.state / "marketing").symlink_to(self.source, target_is_directory=True)
        with self.assertRaises(ValueError):
            self.sample(1)
        self.assertFalse((self.source / "LEARNINGS.md").exists())


if __name__ == "__main__":
    unittest.main()
