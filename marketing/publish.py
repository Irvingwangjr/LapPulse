#!/usr/bin/env python3
"""Publish a reviewed YouTube Short or Video once, using growth-data as a durable outbox."""

import argparse
from collections import Counter
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import time
import uuid

import youtube_api as api

ROOT = Path(__file__).resolve().parent
SHA = r"[0-9a-f]{64}"
VIDEO = r"[A-Za-z0-9_-]{11}"
DRIVE_URL = r"https://drive\.google\.com/file/d/([\w-]+)(?:/view)?(?:\?[^#]*)?"


class Stop(Exception):
    """Static text safe to print to a public runner log."""


def require(ok, message):
    if not ok:
        raise Stop(message)


def timestamp(value):
    t = datetime.fromisoformat(value.replace("Z", "+00:00"))
    require(t.utcoffset() is not None, "Timestamp requires a timezone.")
    return t.astimezone(timezone.utc)


def load(path):
    return json.loads(path.read_text(encoding="utf-8"))


def validate(doc, cfg):
    pub, archive = doc["publication"], doc["archive"]
    fmt = doc.get("format")
    require(doc["product"] == cfg["product"] and fmt in ("youtube_short", "youtube_video"),
            "Incorrect product or format.")
    require(pub.get("channel") == cfg["youtube"]["handle"] and pub.get("visibility") == "public",
            "Expected the configured channel and explicit public visibility.")
    require(not any(pub.get(k) for k in ("url", "video_id", "id", "published_at", "published_date")),
            "Campaign already has a publication record.")
    w, h = doc["dimensions"]
    if fmt == "youtube_short":
        require(0 < doc["duration_seconds"] <= 180 and 0 < w <= h,
                "Expected a vertical or square Short up to three minutes.")
    else:
        require(0 < doc["duration_seconds"] <= 43200 and 0 < h < w,
                "Expected a landscape YouTube video.")
    require(re.fullmatch(SHA, archive["sha256"]), "Invalid SHA-256.")
    match = re.fullmatch(DRIVE_URL, archive["master_url"], re.ASCII)
    require(match, "Expected a Drive master URL.")
    title, description = pub["title"], pub["description"]
    require(title.strip() and len(title) <= 100 and len(description.encode()) <= 5000
            and not re.search("[<>]", title + description), "Invalid video metadata.")
    d = pub.get("declarations", {})
    require(all(type(d.get(k)) is bool for k in
                ("selfDeclaredMadeForKids", "containsSyntheticMedia", "hasPaidProductPlacement")),
            "Set all three publication declarations explicitly.")
    body = {
        "snippet": {"title": title, "description": description, "categoryId": "22",
                    "defaultLanguage": doc["language"]},
        "status": {"privacyStatus": "public", "selfDeclaredMadeForKids": d["selfDeclaredMadeForKids"],
                   "containsSyntheticMedia": d["containsSyntheticMedia"]},
        "paidProductPlacementDetails": {"hasPaidProductPlacement": d["hasPaidProductPlacement"]},
    }
    return match[1], body


def verify_master(path, doc):
    # Only the local MOV/MP4 demuxer is allowed. Disable external data references.
    try:
        probe = subprocess.run(
            ["ffprobe", "-v", "error", "-protocol_whitelist", "file", "-f", "mov",
             "-enable_drefs", "0", "-use_absolute_path", "0", "-select_streams", "v:0",
             "-show_entries", "stream=width,height:stream_side_data=rotation:format=duration",
             "-of", "json", "-i", str(path)],
            check=True, timeout=30, stdin=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
            stdout=subprocess.PIPE, env={"PATH": "/usr/local/bin:/usr/bin:/bin:/opt/homebrew/bin"})
        info = json.loads(probe.stdout)
        stream = info["streams"][0]
        seconds = float(info["format"]["duration"])
        rotation = next((s["rotation"] for s in stream.get("side_data_list", []) if "rotation" in s), 0)
        size = [stream["width"], stream["height"]]
        if rotation % 180:
            size.reverse()
    except Exception:
        raise Stop("Unable to probe local MP4. Check ffprobe and the release.") from None
    is_short = doc["format"] == "youtube_short"
    valid_shape = (0 < size[0] <= size[1] and 0 < seconds <= 180) if is_short else (0 < size[1] < size[0] and 0 < seconds <= 43200)
    require(rotation % 90 == 0 and size == doc["dimensions"] and valid_shape
            and abs(seconds - doc["duration_seconds"]) <= 0.05,
            "Master duration or displayed dimensions differ from the manifest.")


def git(state, *args):
    env = {k: v for k, v in os.environ.items() if k not in ("YOUTUBE_OAUTH_JSON", "DRIVE_OAUTH_JSON")}
    subprocess.run(["git", "-C", str(state), *args], check=True, env=env, timeout=90,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def persist(state, record, *, first=False):
    name = "receipts/" + record["sha256"] + ".json"
    path = state / name
    require(not path.parent.is_symlink() and not path.is_symlink(), "Invalid receipt location.")
    path.parent.mkdir(exist_ok=True)
    with path.open("x" if first else "w", encoding="utf-8") as f:
        json.dump(record, f, indent=2)
        f.write("\n")
        f.flush()
        os.fsync(f.fileno())
    git(state, "add", "--", name)
    git(state, "commit", "--only", "-m", "Record YouTube " + record["status"], "--", name)
    git(state, "push", "origin", "HEAD:refs/heads/growth-data")


def reconcile(state, record, channel_id, attempts=1, video_format="youtube_short"):
    """Only read YouTube after a durable video ID. Never call videos.insert here."""
    vid = record["video_id"]
    require(re.fullmatch(VIDEO, vid), "Invalid receipt video ID.")
    for attempt in range(attempts):
        if attempt:
            time.sleep(10)
        items = api.youtube_get("videos", part="snippet,status", id=vid).get("items", [])
        if not items:
            continue
        item = items[0]
        require(item["id"] == vid and item["snippet"]["channelId"] == channel_id,
                "Video does not belong to the configured channel.")
        status = item["status"]
        require(status["uploadStatus"] in ("uploaded", "processed"), "Processing failed. Check Studio.")
        if status["uploadStatus"] == "processed" and status["privacyStatus"] == "public":
            published = timestamp(item["snippet"]["publishedAt"]).isoformat().replace("+00:00", "Z")
            url = ("https://www.youtube.com/shorts/" + vid) if video_format == "youtube_short" else ("https://www.youtube.com/watch?v=" + vid)
            record.update(status="published", published_at=published, url=url)
            persist(state, record)
            print("Verified public YouTube release:", record["url"])
            return
    raise Stop("Not yet verified public and processed. Use --reconcile after checking Studio.")


def execute(doc, cfg, args, file_id, body):
    state = Path(os.environ["GROWTH_STATE_DIR"]).resolve()
    require((state / ".git").exists() and state != ROOT.parent, "Use a separate growth-data checkout.")
    digest, cid = doc["archive"]["sha256"], doc["campaign_id"]
    channel_id = cfg["youtube"]["channel_id"]
    receipts = state / "receipts"
    require(not receipts.is_symlink(), "Invalid receipt directory.")
    for path in receipts.glob("*.json"):
        require(not path.is_symlink(), "Invalid receipt location.")
        old = load(path)
        if old.get("campaign_id") != cid and old.get("sha256") != digest and path.stem != digest:
            continue
        require(old.get("campaign_id") == cid and old.get("sha256") == digest == path.stem
                and old["product"] == cfg["product"] and old["channel_id"] == channel_id,
                "Conflicting publication receipt.")
        if args.due and old["status"] in ("published", "pending"):
            if old["status"] == "pending":
                print("Skipped previous pending attempt. Check Studio and the receipt.")
            return
        require((args.reconcile or args.due) and old["status"] == "processing",
                "Existing upload attempt. Check Studio and the receipt, never retry blindly.")
        api.verify_channel(cfg)
        return reconcile(state, old, channel_id, video_format=doc["format"])
    require(not args.reconcile, "No processing receipt to reconcile.")
    api.verify_channel(cfg)
    record = {"product": cfg["product"], "campaign_id": cid, "sha256": digest,
              "channel_id": channel_id, "status": "pending", "attempt_id": uuid.uuid4().hex}
    with tempfile.NamedTemporaryFile(suffix=".mp4") as master:
        size = api.download_master(file_id, cfg["drive"]["folder_id"], digest, master)
        master.flush()
        verify_master(master.name, doc)
        # A unique commit makes competing reservations diverge even in the same second.
        persist(state, record, first=True)
        result = api.upload_video(body, master, size)
    require(result["snippet"]["channelId"] == channel_id and re.fullmatch(VIDEO, result["id"]),
            "Unexpected upload response. Check Studio.")
    record.update(status="processing", video_id=result["id"])
    persist(state, record)
    reconcile(state, record, channel_id, attempts=7, video_format=doc["format"])


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--campaign")
    mode.add_argument("--due", action="store_true")
    parser.add_argument("--execute", action="store_true")
    parser.add_argument("--confirm-channel")
    parser.add_argument("--reconcile", action="store_true", help="Verify a processing receipt without uploading")
    args = parser.parse_args(argv)
    cfg = load(ROOT / "accounts.yaml")
    if args.due and cfg.get("enabled") is False:
        print("Publication disabled.")
        return
    require(cfg["enabled"] is True and cfg["product"] and cfg["youtube"]["handle"].startswith("@")
            and cfg["youtube"]["channel_id"] and cfg["drive"]["folder_id"], "Missing or disabled account.")
    require(not args.reconcile or (args.campaign and args.execute), "Reconciliation needs --campaign and --execute.")
    if args.execute and args.campaign:
        require(args.confirm_channel == cfg["youtube"]["handle"], "Explicit --confirm-channel required.")
    docs = {}
    for path in sorted((ROOT / "campaigns").glob("*/manifest.json")):
        doc = load(path)
        cid = doc["campaign_id"]
        require(path.parent.name == cid and re.fullmatch("[A-Za-z0-9_-]+", cid) and cid not in docs,
                "Duplicate or mismatched campaign ID.")
        docs[cid] = doc
    require(args.due or args.campaign in docs, "Unknown campaign.")
    now = datetime.now(timezone.utc)
    # Build the global digest index before any write. A broken release cannot
    # make an otherwise duplicate master eligible for publication.
    counts = Counter(str(d["archive"].get("sha256", "")).lower()
                     for d in docs.values() if isinstance(d.get("archive"), dict))
    preflight_state = os.environ.get("GROWTH_STATE_DIR") if args.due and not args.execute else None
    failed = []
    selected = 0
    for cid, doc in docs.items():
        if args.campaign and cid != args.campaign:
            continue
        try:
            pub = doc["publication"]
            if args.due:
                if pub["status"] != "scheduled" or timestamp(pub["publish_at"]) > now:
                    continue
            else:
                allowed = ("ready", "scheduled") if args.reconcile else ("ready",)
                require(pub["status"] in allowed, "Manual publication requires a ready campaign.")
            file_id, body = validate(doc, cfg)
            digest = doc["archive"]["sha256"]
            require(counts[digest] == 1, "Duplicate master across campaigns.")
            # The detached state checkout makes this offline count a useful
            # ffprobe installation hint. Live mode still reconciles processing.
            if preflight_state and (Path(preflight_state) / "receipts" / (digest + ".json")).exists():
                continue
            selected += 1
            if args.execute:
                execute(doc, cfg, args, file_id, body)
        except subprocess.SubprocessError:
            # A failed git operation invalidates the shared checkout. Never push
            # a later receipt on top of a commit that may not be on origin.
            raise Stop("Receipt persistence failed. Check growth-data before continuing.") from None
        except Exception as error:
            if not args.due:
                raise
            failed.append(cid)
            print(cid, str(error) if isinstance(error, Stop) else "Check manifest, services and receipt.")
    print("Selected:", selected, "execution" if args.execute else "offline only")
    if failed:
        raise Stop("Failed campaigns: " + ", ".join(failed))


if __name__ == "__main__":
    try:
        main()
    except Stop as error:
        sys.exit(str(error))
    except Exception:
        sys.exit("Publication stopped. Check configuration, permissions, Studio and receipts before retrying.")
