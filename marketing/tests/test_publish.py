"""Offline publication tests. Real OAuth, Drive, YouTube and git are never used."""
import hashlib
import io
import json
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import publish
import youtube_api as api

RAW = b"test release"
DIGEST = hashlib.sha256(RAW).hexdigest()
VIDEO_ID = "testvideo01"
MANUAL = ["--campaign", "short"]
LIVE = MANUAL + ["--execute", "--confirm-channel", "@demo"]
DUE = ["--due", "--execute"]


def response(obj):
    return io.BytesIO(json.dumps(obj).encode())


class PublishTests(unittest.TestCase):
    def mock(self, obj, name, **kwargs):
        p = patch.object(obj, name, **kwargs)
        self.addCleanup(p.stop)
        return p.start()

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.state = self.root / "state"
        (self.state / ".git").mkdir(parents=True)
        self.receipt = self.state / "receipts" / (DIGEST + ".json")
        self.mock(publish, "ROOT", new=self.root)
        self.mock(publish.os, "environ", new={"GROWTH_STATE_DIR": str(self.state)})
        self.mock(publish.time, "sleep")
        self.git = self.mock(publish, "git")
        self.http = self.mock(api, "request", side_effect=AssertionError("Unexpected request"))
        self.cfg = {"enabled": True, "product": "Example", "drive": {"folder_id": "root"},
                    "youtube": {"handle": "@demo", "channel_id": "testChannel"}}
        (self.root / "accounts.yaml").write_text(json.dumps(self.cfg))
        self.pub = {"status": "ready", "channel": "@demo", "visibility": "public",
                    "title": "An example", "description": "Watch the page turn",
                    "declarations": {"selfDeclaredMadeForKids": False, "containsSyntheticMedia": True,
                                     "hasPaidProductPlacement": False}}
        self.doc = {"campaign_id": "short", "publication": self.pub, "language": "en",
                    "product": "Example", "format": "youtube_short", "duration_seconds": 20,
                    "dimensions": [1080, 1920], "archive": {"sha256": DIGEST,
                    "master_url": "https://drive.google.com/file/d/file_id/view"}}
        self.video = {"id": VIDEO_ID, "snippet": {"channelId": "testChannel", "publishedAt": "2026-01-01T00:00:00Z"},
                      "status": {"uploadStatus": "processed", "privacyStatus": "public"}}

    def run_plan(self, args=LIVE):
        path = self.root / "campaigns/short/manifest.json"
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(json.dumps(self.doc))
        publish.main(args)

    def simulate(self):
        self.probe = self.mock(publish.subprocess, "run")
        self.probe.return_value.stdout = json.dumps({"format": {"duration": "20.000"},
                                                     "streams": [{"width": 1080, "height": 1920}]})
        self.channel = self.mock(api, "verify_channel")
        self.download = self.mock(api, "download_master", return_value=len(RAW))
        self.upload = self.mock(api, "upload_video", return_value=self.video)
        self.read = self.mock(api, "youtube_get", return_value={"items": [self.video]})

    def test_offline_and_manual_confirmation(self):
        self.run_plan(MANUAL)
        for flags in [MANUAL + ["--execute"], MANUAL + ["--execute", "--confirm-channel", "@wrong"]]:
            with self.assertRaises(publish.Stop):
                self.run_plan(flags)
        self.http.assert_not_called()
        self.git.assert_not_called()

    def test_disabled_product_never_connects(self):
        (self.root / "accounts.yaml").write_text(json.dumps({"enabled": False}))
        self.run_plan(DUE)
        with self.assertRaises(publish.Stop):
            self.run_plan()
        self.http.assert_not_called()

    def test_manual_rejects_history_draft_schedule_and_wrong_account(self):
        for field, value in [("status", "published"), ("status", "draft"), ("status", "scheduled"),
                             ("url", "prior"), ("channel", "@wrong"), ("visibility", "private")]:
            with self.subTest(field=field, value=value), patch.dict(self.pub, {field: value}):
                with self.assertRaises(publish.Stop):
                    self.run_plan()
        self.pub["declarations"]["containsSyntheticMedia"] = "false"
        with self.assertRaises(publish.Stop):
            self.run_plan()
        self.http.assert_not_called()

    def test_duplicate_digest_or_identity(self):
        path = self.root / "campaigns/previous/manifest.json"
        path.parent.mkdir(parents=True)
        for cid in ("previous", "short"):
            path.write_text(json.dumps(dict(self.doc, campaign_id=cid, publication={"status": "published"})))
            with self.assertRaises(publish.Stop):
                self.run_plan()
        self.http.assert_not_called()

    def test_due_selection_and_idempotence(self):
        self.simulate()
        for status in ("published", "draft", "ready", "scheduled"):
            self.pub.update(status=status, publish_at="2999-02-03T04:00:00Z")
            self.run_plan(DUE)
        self.pub["publish_at"] = "2025-01-01T12:00:00"
        with self.assertRaises(publish.Stop):
            self.run_plan(DUE)
        self.channel.assert_not_called()
        self.pub["publish_at"] = "2025-01-01T12:00:00+08:00"
        self.run_plan(["--due"])
        self.upload.assert_not_called()
        self.run_plan(DUE)
        self.run_plan(DUE)
        self.upload.assert_called_once()
        body = self.upload.call_args.args[0]
        self.assertIs(body["status"]["containsSyntheticMedia"], True)
        self.assertEqual(body["status"]["privacyStatus"], "public")
        self.assertEqual(publish.load(self.receipt)["status"], "published")

    def test_due_preflight_skips_existing_receipt(self):
        self.pub.update(status="scheduled", publish_at="2025-01-01T00:00:00Z")
        self.receipt.parent.mkdir()
        self.receipt.write_text("{}")
        with patch("sys.stdout", new_callable=io.StringIO) as log:
            self.run_plan(["--due"])
        self.assertEqual(log.getvalue().strip(), "Selected: 0 offline only")
        self.http.assert_not_called()

    def test_scheduled_pending_receipt_blocks_same_master(self):
        self.simulate()
        self.pub.update(status="scheduled", publish_at="2025-01-01T00:00:00Z")
        self.upload.side_effect = TimeoutError()
        with self.assertRaises(publish.Stop):
            self.run_plan(DUE)
        self.run_plan(DUE)
        self.upload.assert_called_once()
        self.doc["archive"]["sha256"] = "f" * 64
        with self.assertRaises(publish.Stop):
            self.run_plan(DUE)
        self.upload.assert_called_once()

    def test_ffprobe_rejects_bad_size_duration_and_missing_binary_before_lock(self):
        self.simulate()
        for width, height, duration in [(1920, 1080, 20), (720, 1280, 20), (1080, 1920, 22)]:
            self.probe.return_value.stdout = json.dumps({"format": {"duration": duration},
                "streams": [{"width": width, "height": height}]})
            with self.assertRaises(publish.Stop):
                self.run_plan()
        self.probe.side_effect = FileNotFoundError()
        with self.assertRaises(publish.Stop):
            self.run_plan()
        self.upload.assert_not_called()
        self.git.assert_not_called()
        command = self.probe.call_args.args[0]
        self.assertEqual(command[command.index("-protocol_whitelist") + 1], "file")
        self.assertEqual(set(self.probe.call_args.kwargs["env"]), {"PATH"})

    def test_due_errors_isolated_but_duplicates_still_blocked(self):
        self.simulate()
        self.pub.update(status="scheduled", publish_at="2025-01-01T00:00:00Z")
        for n, name in enumerate(("bad", "download", "processing", "duplicate", "duplicate2")):
            path = self.root / "campaigns" / name / "manifest.json"
            path.parent.mkdir(parents=True)
            doc = dict(self.doc, campaign_id=name, archive=dict(self.doc["archive"], sha256=str(min(n, 3))*64))
            if name == "bad":
                doc["publication"] = dict(self.pub, title="")
            if name == "processing":
                rec = self.state / "receipts" / (doc["archive"]["sha256"] + ".json")
                rec.parent.mkdir()
                rec.write_text(json.dumps(dict(product="Example", channel_id="testChannel", campaign_id=name,
                    sha256=rec.stem, status="processing", video_id=VIDEO_ID)))
            path.write_text(json.dumps(doc))
        self.download.side_effect = [RuntimeError("sensitive"), len(RAW)]
        self.read.side_effect = [{"items": []}, {"items": [self.video]}]
        with self.assertRaisesRegex(publish.Stop, "bad, download, duplicate, duplicate2, processing"):
            self.run_plan(DUE)
        self.upload.assert_called_once()
        self.assertEqual(publish.load(self.receipt)["status"], "published")

    def test_push_is_mandatory(self):
        self.simulate()
        self.git.side_effect = [None, None, RuntimeError()]
        with self.assertRaises(RuntimeError):
            self.run_plan()
        self.assertEqual(self.git.call_args.args[1:], ("push", "origin", "HEAD:refs/heads/growth-data"))
        self.upload.assert_not_called()

    def test_unknown_upload_outcome_blocks_retry(self):
        self.simulate()
        self.upload.side_effect = TimeoutError()
        with self.assertRaises(TimeoutError):
            self.run_plan()
        self.assertEqual(publish.load(self.receipt)["status"], "pending")
        self.assertEqual(self.git.call_count, 3)
        for flags in (LIVE, LIVE + ["--reconcile"]):
            with self.assertRaises(publish.Stop):
                self.run_plan(flags)
        self.upload.assert_called_once()

    def test_processing_recovery_never_reuploads(self):
        self.simulate()
        self.video["status"]["uploadStatus"] = "uploaded"
        with self.assertRaises(publish.Stop):
            self.run_plan()
        self.assertEqual(publish.load(self.receipt)["status"], "processing")
        self.video["status"].update(uploadStatus="processed", privacyStatus="private")
        with self.assertRaises(publish.Stop):
            self.run_plan(LIVE + ["--reconcile"])
        self.video["status"]["privacyStatus"] = "public"
        self.run_plan(LIVE + ["--reconcile"])
        self.upload.assert_called_once()
        result = publish.load(self.receipt)
        self.assertEqual(result["video_id"], VIDEO_ID)
        self.assertEqual(result["status"], "published")
        self.assertEqual(result["campaign_id"], "short")

    def test_drive_ancestry_and_checksum(self):
        master = {"mimeType": "video/mp4", "parents": ["inner"]}
        folder = {"mimeType": "application/vnd.google-apps.folder", "parents": ["root"]}
        for data in (RAW, b"changed"):
            self.http.side_effect = [response(master), response(folder), io.BytesIO(data)]
            with io.BytesIO() as stream:
                if data == RAW:
                    self.assertEqual(api.download_master("file", "root", DIGEST, stream), len(RAW))
                    self.assertEqual(stream.read(), RAW)
                else:
                    with self.assertRaises(RuntimeError):
                        api.download_master("file", "root", DIGEST, stream)
        folder["parents"] = []
        self.http.side_effect = [response(master), response(folder)]
        with self.assertRaises(RuntimeError):
            api.download_master("file", "root", DIGEST, io.BytesIO())

    def test_verify_channel_and_upload_endpoint(self):
        self.http.side_effect = [response({"items": [{"id": "other", "snippet": {"customUrl": "@demo"}}]})]
        with self.assertRaises(RuntimeError):
            api.verify_channel(self.cfg)
        session = response({})
        session.status = 200
        session.headers = {"Location": "https://example.org/upload/youtube/v3/videos"}
        self.http.side_effect = [session]
        with self.assertRaises(RuntimeError):
            api.upload_video({}, io.BytesIO(RAW), len(RAW))

    def test_landscape_youtube_video_supported(self):
        self.doc.update(format="youtube_video", duration_seconds=36, dimensions=[1920, 1080])
        self.simulate()
        self.probe.return_value.stdout = json.dumps({"format": {"duration": "36.000"},
                                                     "streams": [{"width": 1920, "height": 1080}]})
        self.run_plan(LIVE)
        self.upload.assert_called_once()
        result = publish.load(self.receipt)
        self.assertEqual(result["status"], "published")
        self.assertEqual(result["url"], "https://www.youtube.com/watch?v=" + VIDEO_ID)

    def test_no_oauth_payload_in_errors(self):
        api.access_token.cache_clear()
        publish.os.environ["YOUTUBE_OAUTH_JSON"] = json.dumps(
            dict(client_id="fake", client_secret="sensitive", refresh_token="example"))
        self.http.side_effect = [response({"error": "sensitive"})]
        with self.assertRaisesRegex(RuntimeError, "^OAuth unavailable") as ctx:
            api.access_token("YOUTUBE")
        self.assertNotIn("sensitive", str(ctx.exception))
