#!/usr/bin/env python3
"""
Compose a 9:16 1080x1920 marketing MP4 from:
  - marketing/<platform>/<slug>/script.md (timing, captions, shots, CTA)
  - real simulator UI recording (--ui-video)
  - optional hook/B-roll clip (--hook-clip, e.g. self-filmed or personal Ark Seedance)
  - native macOS CoreGraphics caption pills & AppIcon end-card (scripts/marketing_render_overlays.swift)
"""

from __future__ import annotations

import argparse
import json
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

try:
    import yaml  # type: ignore
except ImportError:
    sys.exit("ERROR: PyYAML is required (python3 -m pip install --user pyyaml)")

ROOT = Path(__file__).resolve().parent.parent
APP_ICON = ROOT / "LapPulse" / "Assets.xcassets" / "AppIcon.appiconset" / "AppIcon.png"
OVERLAY_RENDERER = ROOT / "scripts" / "marketing_render_overlays.swift"

WIDTH = 1080
HEIGHT = 1920
FPS = 30


def split_front_matter(path: Path) -> tuple[dict, str]:
    text = path.read_text(encoding="utf-8")
    m = re.match(r"^---\n(.*?)\n---\n?(.*)$", text, flags=re.S)
    if not m:
        raise ValueError(f"{path}: missing YAML front matter")
    return (yaml.safe_load(m.group(1)) or {}), m.group(2)


def probe_duration(video: Path) -> float:
    out = subprocess.check_output(
        ["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "default=nw=1:nk=1", str(video)],
        text=True,
    ).strip()
    return float(out)


def find_segment_windows(shots: list[dict], target_seconds: float) -> tuple[float, float, float]:
    """Derives (hook_end, ui_end, total_end) from script shots cleanly."""
    ui_shots = [s for s in shots if s.get("shows_ui") or s.get("source") == "simulator"]
    cta_shots = [s for s in shots if s.get("source") == "template" or s.get("id") == "cta"]

    if ui_shots:
        ui_start = float(ui_shots[0]["t"][0])
        ui_end = float(ui_shots[-1]["t"][1])
    else:
        ui_start = min(3.5, target_seconds * 0.25)
        ui_end = max(ui_start + 4.0, target_seconds - 2.5)

    if cta_shots:
        total_end = float(cta_shots[-1]["t"][1])
    else:
        total_end = max(target_seconds, ui_end + 2.5)

    hook_end = max(0.0, ui_start)
    return hook_end, ui_end, total_end


def compute_ui_trim(
    ui_raw_dur: float,
    requested_start: float,
    requested_end: float,
    ui_window: float,
) -> tuple[float, float, float, float]:
    """Clamp start/end trims safely and compute playback speed to fit ui_window."""
    trim_start = min(max(0.0, requested_start), max(0.0, ui_raw_dur - 2.0))
    trim_end = min(max(0.0, requested_end), max(0.0, ui_raw_dur - trim_start - 2.0))
    available_ui = max(1.0, ui_raw_dur - trim_start - trim_end)
    speed_factor = min(2.4, max(0.85, available_ui / ui_window))
    return trim_start, trim_end, available_ui, speed_factor


def build_ui_filter_complex(
    trim_start: float,
    available_ui: float,
    speed_factor: float,
    ui_frame_h: int = 980,
    ui_y_offset: int = 445,
) -> str:
    """Frame-accurate trim + speed + overlay filter (avoids keyframe seek drift)."""
    return (
        f"[1:v]trim=start={trim_start:.3f}:duration={available_ui:.3f},"
        f"setpts=(PTS-STARTPTS)/{speed_factor:.4f},scale=-2:{ui_frame_h}:flags=lanczos[ui];"
        f"[0:v][ui]overlay=(W-w)/2:{ui_y_offset}:shortest=0,fps={FPS},format=yuv420p[v]"
    )


def render_overlays(tmp_dir: Path, captions: list[dict], cta: str) -> Path:
    overlay_dir = tmp_dir / "overlays"
    spec = {
        "width": WIDTH,
        "height": HEIGHT,
        "outDir": str(overlay_dir),
        "appIconPath": str(APP_ICON),
        "cta": cta,
        "captions": [
            {"index": idx, "text": str(c.get("text", "")), "y": float(c.get("y", 0.20))}
            for idx, c in enumerate(captions)
            if str(c.get("text", "")).strip()
        ],
    }
    spec_path = tmp_dir / "overlay_spec.json"
    spec_path.write_text(json.dumps(spec, ensure_ascii=False, indent=2), encoding="utf-8")
    subprocess.check_call(["swift", str(OVERLAY_RENDERER), str(spec_path)])
    return overlay_dir


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--script", required=True, help="Path to marketing/<platform>/<slug>/script.md")
    ap.add_argument("--ui-video", required=True, help="Path to real simulator/device UI recording MP4/MOV")
    ap.add_argument("--hook-clip", default=None, help="Optional self-filmed or personal Seedance opening clip")
    ap.add_argument("--audio", default=None, help="Optional audio track MP3/M4A/WAV")
    ap.add_argument("--ui-trim-start", type=float, default=1.2, help="Seconds to skip from UI recording startup")
    ap.add_argument("--ui-trim-end", type=float, default=1.4, help="Seconds to trim from UI recording teardown (avoids Home Screen flash)")
    ap.add_argument("--out", required=True, help="Output 1080x1920 final.mp4 path")
    args = ap.parse_args()

    if not shutil.which("ffmpeg") or not shutil.which("ffprobe"):
        sys.exit("ERROR: ffmpeg and ffprobe are required")

    script_path = Path(args.script).resolve()
    ui_video = Path(args.ui_video).resolve()
    out_path = Path(args.out).resolve()
    out_path.parent.mkdir(parents=True, exist_ok=True)

    fm, _ = split_front_matter(script_path)
    target_sec = float(fm.get("target_seconds") or 15.0)
    shots = fm.get("shots") or []
    captions = fm.get("captions") or []
    cta = str(fm.get("cta") or "Search LapPulse on the App Store")

    hook_end, ui_end, total_end = find_segment_windows(shots, target_sec)
    ui_window = max(2.0, ui_end - hook_end)
    cta_window = max(1.5, total_end - ui_end)

    ui_raw_dur = probe_duration(ui_video)
    trim_start, _trim_end, available_ui, speed_factor = compute_ui_trim(
        ui_raw_dur, args.ui_trim_start, args.ui_trim_end, ui_window
    )

    with tempfile.TemporaryDirectory(prefix="lappulse-compose-") as tmp:
        tmp_dir = Path(tmp)
        overlay_dir = render_overlays(tmp_dir, captions, cta)

        # Build Segment 1: Hook (0 .. hook_end)
        seg_files: list[Path] = []
        if hook_end > 0.1:
            seg_hook = tmp_dir / "seg_hook.mp4"
            if args.hook_clip and Path(args.hook_clip).is_file():
                subprocess.check_call(
                    [
                        "ffmpeg", "-nostdin", "-y", "-v", "error",
                        "-stream_loop", "-1", "-i", str(Path(args.hook_clip).resolve()),
                        "-t", f"{hook_end:.3f}",
                        "-vf", f"scale={WIDTH}:{HEIGHT}:force_original_aspect_ratio=increase,crop={WIDTH}:{HEIGHT},fps={FPS},format=yuv420p",
                        "-an", "-c:v", "libx264", "-preset", "fast", "-crf", "18", "-video_track_timescale", "30000",
                        str(seg_hook),
                    ]
                )
            else:
                subprocess.check_call(
                    [
                        "ffmpeg", "-nostdin", "-y", "-v", "error",
                        "-loop", "1", "-i", str(overlay_dir / "backdrop.png"),
                        "-t", f"{hook_end:.3f}",
                        "-vf", f"fps={FPS},format=yuv420p",
                        "-an", "-c:v", "libx264", "-preset", "fast", "-crf", "18", "-video_track_timescale", "30000",
                        str(seg_hook),
                    ]
                )
            seg_files.append(seg_hook)

        # Build Segment 2: Real Simulator UI framed neatly inside PoolPalette backdrop
        # Positioned 100% inside the safe zone (y = 445..1425px), leaving top caption band & bottom red zone completely clear!
        seg_ui = tmp_dir / "seg_ui.mp4"
        ui_frame_h = 980
        ui_y_offset = 445
        subprocess.check_call(
            [
                "ffmpeg", "-nostdin", "-y", "-v", "error",
                "-loop", "1", "-i", str(overlay_dir / "backdrop.png"),
                "-i", str(ui_video),
                "-filter_complex",
                build_ui_filter_complex(trim_start, available_ui, speed_factor, ui_frame_h, ui_y_offset),
                "-map", "[v]",
                "-t", f"{ui_window:.3f}",
                "-an", "-c:v", "libx264", "-preset", "fast", "-crf", "18", "-video_track_timescale", "30000",
                str(seg_ui),
            ]
        )
        seg_files.append(seg_ui)

        # Build Segment 3: AppIcon + Wordmark + CTA End-card
        seg_cta = tmp_dir / "seg_cta.mp4"
        subprocess.check_call(
            [
                "ffmpeg", "-nostdin", "-y", "-v", "error",
                "-loop", "1", "-i", str(overlay_dir / "endcard.png"),
                "-t", f"{cta_window:.3f}",
                "-vf", f"fps={FPS},format=yuv420p",
                "-an", "-c:v", "libx264", "-preset", "fast", "-crf", "18", "-video_track_timescale", "30000",
                str(seg_cta),
            ]
        )
        seg_files.append(seg_cta)

        # Concatenate segments with filter_complex so timestamps are guaranteed strictly continuous (0.0 .. total_end)
        base_video = tmp_dir / "base.mp4"
        concat_inputs: list[str] = []
        concat_labels: list[str] = []
        for idx, seg in enumerate(seg_files):
            concat_inputs += ["-i", str(seg)]
            concat_labels.append(f"[{idx}:v:0]")
        subprocess.check_call(
            ["ffmpeg", "-nostdin", "-y", "-v", "error"]
            + concat_inputs
            + [
                "-filter_complex",
                f"{''.join(concat_labels)}concat=n={len(seg_files)}:v=1:a=0,setpts=PTS-STARTPTS[v]",
                "-map", "[v]",
                "-c:v", "libx264", "-preset", "fast", "-crf", "18",
                "-pix_fmt", "yuv420p",
                str(base_video),
            ]
        )

        # Overlay timed caption PNGs
        ffmpeg_inputs = ["-i", str(base_video)]
        filter_parts: list[str] = []
        last_stream = "[0:v]"
        input_idx = 1

        for cap_idx, cap in enumerate(captions):
            png = overlay_dir / f"caption_{cap_idx:02d}.png"
            if not png.exists():
                continue
            t0, t1 = float(cap["t"][0]), float(cap["t"][1])
            # End-card (t >= ui_end) already renders the LapPulse wordmark + CTA cleanly
            if t0 >= ui_end:
                continue
            ffmpeg_inputs += ["-loop", "1", "-i", str(png)]
            out_stream = f"[v{input_idx}]"
            filter_parts.append(
                f"{last_stream}[{input_idx}:v]overlay=0:0:shortest=1:enable='between(t,{t0:.2f},{t1:.2f})'{out_stream}"
            )
            last_stream = out_stream
            input_idx += 1

        cmd = ["ffmpeg", "-nostdin", "-y", "-v", "error"] + ffmpeg_inputs
        if args.audio and Path(args.audio).is_file():
            cmd += ["-i", str(Path(args.audio).resolve())]
            audio_map = ["-map", f"{input_idx}:a", "-c:a", "aac", "-b:a", "128k", "-shortest"]
        else:
            audio_map = ["-an"]

        if filter_parts:
            cmd += ["-filter_complex", ";".join(filter_parts), "-map", last_stream]
        else:
            cmd += ["-map", "0:v"]

        cmd += audio_map + [
            "-t", f"{total_end:.3f}",
            "-c:v", "libx264", "-preset", "medium", "-crf", "19",
            "-pix_fmt", "yuv420p", "-movflags", "+faststart",
            str(out_path),
        ]
        subprocess.check_call(cmd)

    print(f"Composed {out_path} ({WIDTH}x{HEIGHT}, {total_end:.1f}s)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
