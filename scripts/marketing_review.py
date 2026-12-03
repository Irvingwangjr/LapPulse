#!/usr/bin/env python3
"""LapPulse marketing review gate.

Usage:
  python3 scripts/marketing_review.py lint [script.md ...]        # default: every marketing/**/script.md
  python3 scripts/marketing_review.py review --script S --video V --out DIR

`lint` needs only PyYAML. `review` also needs ffmpeg/ffprobe.
Rules are documented in MARKETING_PLAYBOOK.md and
specs/changes/2026-12-03-marketing-pipeline/design.md. Exit code 1 on any FAIL.
"""

from __future__ import annotations

import argparse
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

try:
    import yaml  # type: ignore
except ImportError:  # pragma: no cover
    sys.exit("ERROR: PyYAML is required (pip install pyyaml / apt-get install python3-yaml)")

ROOT = Path(__file__).resolve().parent.parent
MARKETING = ROOT / "marketing"
TEST_DIRS = [ROOT / "LapPulseTests", ROOT / "LapPulseUITests"]

SAFE_Y_MIN, SAFE_Y_MAX = 0.12, 0.72
SAFE_Y_BY_PLATFORM = {
    "tiktok": (0.12, 0.72),
    "reels": (0.12, 0.72),
    "shorts": (0.12, 0.72),
    "xiaohongshu": (0.12, 0.70),
}
# UI overlay zones as fractions of the frame: (x0, y0, x1, y1)
UNSAFE_ZONES = [(0.0, 0.0, 1.0, 0.085), (0.0, 0.75, 1.0, 1.0), (0.87, 0.35, 1.0, 0.85)]
UNSAFE_ZONES_BY_PLATFORM = {
    "tiktok": UNSAFE_ZONES,
    "reels": UNSAFE_ZONES,
    "shorts": UNSAFE_ZONES,
    "xiaohongshu": [(0.0, 0.0, 1.0, 0.10), (0.0, 0.73, 1.0, 1.0), (0.85, 0.42, 1.0, 0.85)],
}
FIRST_PERSON = re.compile(r"\b(I|I'm|I've|my|me|mine)\b|我")
VALID_SOURCES = {"self_filmed", "seedance", "simulator", "template", "stock"}


class Report:
    def __init__(self) -> None:
        self.rows: list[tuple[str, str]] = []

    def ok(self, msg: str) -> None:
        self.rows.append(("PASS", msg))

    def warn(self, msg: str) -> None:
        self.rows.append(("WARN", msg))

    def fail(self, msg: str) -> None:
        self.rows.append(("FAIL", msg))

    @property
    def failed(self) -> bool:
        return any(level == "FAIL" for level, _ in self.rows)

    def print(self, title: str) -> None:
        print(f"== {title}")
        for level, msg in self.rows:
            print(f"{level}  {msg}")

    def markdown(self) -> str:
        icon = {"PASS": "✅", "WARN": "⚠️", "FAIL": "❌"}
        return "\n".join(f"- {icon[l]} {m}" for l, m in self.rows)


# ---------------------------------------------------------------- loading


def load_yaml(path: Path) -> dict:
    with path.open(encoding="utf-8") as fh:
        return yaml.safe_load(fh) or {}


def split_front_matter(path: Path) -> tuple[dict, str]:
    text = path.read_text(encoding="utf-8")
    m = re.match(r"^---\n(.*?)\n---\n?(.*)$", text, flags=re.S)
    if not m:
        raise ValueError(f"{path}: missing YAML front matter (--- ... ---)")
    return (yaml.safe_load(m.group(1)) or {}), m.group(2)


# ---------------------------------------------------------------- evidence


def evidence_problems(claim_id: str, claim: dict) -> list[str]:
    problems: list[str] = []
    ev = claim.get("evidence") or {}
    if not ev.get("code") and not ev.get("tests"):
        problems.append(f"claim `{claim_id}` has no evidence")
    for ref in ev.get("code") or []:
        path_s, _, symbol = ref.partition("::")
        path = ROOT / path_s
        if not path.exists():
            problems.append(f"claim `{claim_id}`: evidence file missing: {path_s}")
            continue
        if symbol and symbol not in path.read_text(encoding="utf-8", errors="replace"):
            problems.append(f"claim `{claim_id}`: `{symbol}` not found in {path_s}")
    test_sources = "\n".join(
        p.read_text(encoding="utf-8", errors="replace") for d in TEST_DIRS if d.exists() for p in d.rglob("*.swift")
    )
    for test in ev.get("tests") or []:
        if not re.search(rf"func\s+{re.escape(test)}\s*\(", test_sources):
            problems.append(f"claim `{claim_id}`: test `{test}` not found")
    return problems


# ---------------------------------------------------------------- lint


def lint_script(path: Path, claims: dict, banned: list[dict]) -> Report:
    r = Report()
    try:
        fm, body = split_front_matter(path)
    except Exception as exc:  # noqa: BLE001
        r.fail(str(exc))
        return r

    for key in ("platform", "locale", "target_seconds", "claims", "captions", "shots", "cta"):
        if key not in fm:
            r.fail(f"front matter missing `{key}`")

    expected_tag = f"mkt-{path.parent.name}"
    if fm.get("release_tag") and fm["release_tag"] != expected_tag:
        r.fail(f"release_tag `{fm['release_tag']}` must be `{expected_tag}` (folder name) for marketing_publish.sh")

    # claims
    for cid in fm.get("claims") or []:
        if cid not in claims:
            r.fail(f"unknown claim `{cid}` (add it to marketing/claims.yml with evidence first)")
        else:
            probs = evidence_problems(cid, claims[cid])
            for p in probs:
                r.fail(p)
            if not probs:
                r.ok(f"claim `{cid}` backed by code/tests")
    if not fm.get("claims"):
        r.fail("no claims referenced — every product statement must map to marketing/claims.yml")

    # banned copy (body + captions + cta)
    captions = fm.get("captions") or []
    # The "Product truth check" section restates caveats (what we must NOT show), so it is exempt.
    scanned_body = re.sub(r"(?ms)^## Product truth check\b.*?(?=^## |\Z)", "", body)
    texts = [scanned_body,str(fm.get("cta", "")), str(fm.get("title", ""))] + [str(c.get("text", "")) for c in captions]
    haystack = "\n".join(texts)
    hit = False
    for rule in banned:
        for m in re.finditer(rule["pattern"], haystack, flags=re.I):
            line = haystack[max(0, m.start() - 30): m.end() + 30].replace("\n", " ")
            r.fail(f"banned copy `{m.group(0)}` — {rule['reason']} (…{line.strip()}…)")
            hit = True
    if not hit:
        r.ok("no banned copy")

    # captions: safe zone
    platform = str(fm.get("platform", "tiktok")).lower()
    safe_min, safe_max = SAFE_Y_BY_PLATFORM.get(platform, (SAFE_Y_MIN, SAFE_Y_MAX))
    bad_y = False
    for c in captions:
        y = c.get("y")
        if y is None:
            r.fail(f"caption `{c.get('text')}` has no `y` position")
            bad_y = True
        elif not (safe_min <= float(y) <= safe_max):
            r.fail(f"caption `{c.get('text')}` at y={y} is outside the {platform} safe zone [{safe_min}, {safe_max}]")
            bad_y = True
    if captions and not bad_y:
        r.ok(f"{len(captions)} captions inside safe zone")

    # length
    target = fm.get("target_seconds")
    if isinstance(target, (int, float)):
        if target > 60:
            r.fail(f"target_seconds={target} > 60")
        elif target > 30:
            r.warn(f"target_seconds={target} > 30 (recommended 12–20)")
        else:
            r.ok(f"target length {target}s")

    # CTA
    if not str(fm.get("cta", "")).strip():
        r.fail("empty `cta`")

    # shots / AI rules
    shots = fm.get("shots") or []
    uses_ai = bool(fm.get("ai_person")) or any(s.get("source") == "seedance" for s in shots)
    for s in shots:
        src = s.get("source")
        if src not in VALID_SOURCES:
            r.fail(f"shot `{s.get('id')}` has invalid source `{src}` (use one of {sorted(VALID_SOURCES)})")
        if s.get("shows_ui") and src != "simulator":
            r.fail(f"shot `{s.get('id')}` shows app UI but source is `{src}` — app UI must be a real simulator recording")
    if uses_ai and fm.get("tiktok_ai_label") is not True:
        r.fail("AI-generated footage requires `tiktok_ai_label: true`")
    if fm.get("ai_person"):
        fp = [c.get("text") for c in captions if FIRST_PERSON.search(str(c.get("text", "")))]
        if fp:
            r.fail(f"AI person with first-person captions (fake testimonial risk): {fp}")
        else:
            r.ok("AI person uses no first-person captions")
    return r


def find_scripts(args: list[str]) -> list[Path]:
    if args:
        return [Path(a).resolve() for a in args]
    return sorted(p for p in MARKETING.rglob("script.md") if "_template" not in p.parts)


def cmd_lint(paths: list[str]) -> int:
    claims = (load_yaml(MARKETING / "claims.yml").get("claims")) or {}
    banned = (load_yaml(MARKETING / "banned.yml").get("banned")) or []
    failed = False

    # Global: every claim's evidence must still exist (catches code renames).
    g = Report()
    for cid, claim in claims.items():
        for p in evidence_problems(cid, claim):
            g.fail(p)
    if not g.failed:
        g.ok(f"{len(claims)} claims in claims.yml all backed by existing code/tests")
    g.print("marketing/claims.yml")
    failed |= g.failed

    for script in find_scripts(paths):
        rep = lint_script(script, claims, banned)
        rep.print(str(script.relative_to(ROOT)) if script.is_relative_to(ROOT) else str(script))
        failed |= rep.failed
    print("\nmarketing lint:", "FAILED" if failed else "passed")
    return 1 if failed else 0


# ---------------------------------------------------------------- review (video)


def run(cmd: list[str]) -> subprocess.CompletedProcess:
    return subprocess.run(cmd, capture_output=True, text=True, check=False)


def probe(video: Path) -> dict:
    out = run(["ffprobe", "-v", "error", "-print_format", "json", "-show_format", "-show_streams", str(video)])
    if out.returncode != 0:
        raise RuntimeError(out.stderr)
    data = json.loads(out.stdout)
    vs = next(s for s in data["streams"] if s.get("codec_type") == "video")
    num, den = (vs.get("r_frame_rate") or "0/1").split("/")
    return {
        "duration": float(data["format"]["duration"]),
        "width": int(vs["width"]),
        "height": int(vs["height"]),
        "fps": round(float(num) / float(den or 1), 3),
        "has_audio": any(s.get("codec_type") == "audio" for s in data["streams"]),
    }


def scene_times(video: Path, threshold: float = 0.3) -> list[float]:
    out = run(["ffmpeg", "-nostdin", "-i", str(video), "-vf", f"select='gt(scene,{threshold})',showinfo", "-f", "null", "-"])
    return [round(float(t), 2) for t in re.findall(r"pts_time:([0-9.]+)", out.stderr)]


def volume(video: Path) -> dict:
    out = run(["ffmpeg", "-nostdin", "-i", str(video), "-af", "volumedetect", "-f", "null", "-"])
    mean = re.search(r"mean_volume: (-?[0-9.]+) dB", out.stderr)
    peak = re.search(r"max_volume: (-?[0-9.]+) dB", out.stderr)
    return {"mean_db": float(mean.group(1)) if mean else None, "max_db": float(peak.group(1)) if peak else None}


def extract(video: Path, out_dir: Path, meta: dict, cuts: list[float], platform: str = "tiktok") -> list[str]:
    files: list[str] = []
    dur = meta["duration"]
    cols = 5
    rows = max(1, -(-int(dur) // cols))
    ff = ["ffmpeg", "-nostdin", "-v", "error", "-y"]

    def save(name: str, cmd: list[str]) -> None:
        res = run(cmd)
        if res.returncode == 0 and (out_dir / name).exists():
            files.append(name)
        else:
            print(f"warn: could not render {name}: {res.stderr.strip()[:200]}", file=sys.stderr)

    save("contact.jpg", ff + ["-i", str(video), "-vf", f"fps=1,scale=216:-1,tile={cols}x{rows}", "-frames:v", "1", "-q:v", "4", str(out_dir / "contact.jpg")])
    save("hook.jpg", ff + ["-t", "3", "-i", str(video), "-vf", "fps=4,scale=216:-1,tile=6x2", "-frames:v", "1", "-q:v", "4", str(out_dir / "hook.jpg")])
    key_times = [0.5] + cuts
    if len(cuts) < 3:  # crossfades rarely register as cuts — fall back to every 3 s
        key_times = sorted(set(key_times + [float(t) for t in range(3, int(dur), 3)]))
    for i, t in enumerate(key_times[:10]):
        name = f"key_{i:02d}.jpg"
        save(name, ff + ["-ss", f"{t + 0.3:.2f}", "-i", str(video), "-frames:v", "1", "-vf", "scale=720:-1", "-q:v", "3", str(out_dir / name)])

    zones = UNSAFE_ZONES_BY_PLATFORM.get(platform.lower(), UNSAFE_ZONES)
    boxes = ",".join(
        f"drawbox=x=iw*{x0}:y=ih*{y0}:w=iw*{x1 - x0:.3f}:h=ih*{y1 - y0:.3f}:color=red@0.35:t=fill"
        for x0, y0, x1, y1 in zones
    )
    picks = [min(dur - 0.1, t) for t in (1.0, dur / 2, max(0.0, dur - 2.0))]
    tiles = []
    for j, t in enumerate(picks):
        tmp = out_dir / f".sz_{j}.jpg"
        run(ff + ["-ss", f"{t:.2f}", "-i", str(video), "-frames:v", "1", "-vf", f"scale=360:-1,{boxes}", str(tmp)])
        if tmp.exists():
            tiles.append(tmp)
    if tiles:
        inputs: list[str] = []
        for t in tiles:
            inputs += ["-i", str(t)]
        save("safezone.jpg", ff + inputs + ["-filter_complex", f"hstack=inputs={len(tiles)}" if len(tiles) > 1 else "null", "-q:v", "3", str(out_dir / "safezone.jpg")])
        for t in tiles:
            t.unlink(missing_ok=True)
    return files


def cmd_review(script: Path, video: Path, out_dir: Path) -> int:
    if not shutil.which("ffmpeg") or not shutil.which("ffprobe"):
        sys.exit("ERROR: ffmpeg/ffprobe not found")
    claims = (load_yaml(MARKETING / "claims.yml").get("claims")) or {}
    banned = (load_yaml(MARKETING / "banned.yml").get("banned")) or []
    rep = lint_script(script, claims, banned)
    fm, _ = split_front_matter(script)

    out_dir.mkdir(parents=True, exist_ok=True)
    meta = probe(video)
    cuts = scene_times(video)
    vol = volume(video) if meta["has_audio"] else {"mean_db": None, "max_db": None}
    meta.update({"scene_cuts": cuts, "volume": vol, "script": str(script.relative_to(ROOT)) if script.is_relative_to(ROOT) else str(script)})

    ratio = meta["width"] / meta["height"]
    (rep.ok if abs(ratio - 9 / 16) < 0.01 else rep.fail)(f"aspect {meta['width']}x{meta['height']} (needs 9:16)")
    (rep.ok if meta["height"] >= 1280 else rep.fail)(f"height {meta['height']}px (needs ≥1280)")
    dur = meta["duration"]
    target = float(fm.get("target_seconds") or 0)
    if dur > 60:
        rep.fail(f"duration {dur:.1f}s > 60s")
    elif target and abs(dur - target) > 2:
        rep.warn(f"duration {dur:.1f}s differs from target {target:.0f}s by more than 2s")
    else:
        rep.ok(f"duration {dur:.1f}s")
    if not meta["has_audio"]:
        rep.warn("no audio track")
    else:
        if vol["max_db"] is not None and vol["max_db"] > -0.1:
            rep.warn(f"audio clipping (max {vol['max_db']} dB)")
        if vol["mean_db"] is not None and vol["mean_db"] < -40:
            rep.warn(f"audio nearly silent (mean {vol['mean_db']} dB)")
    if cuts and cuts[0] > 3.0:
        rep.warn(f"first scene cut at {cuts[0]}s — hook may feel static")

    platform = str(fm.get("platform", "tiktok")).lower()
    files = extract(video, out_dir, meta, cuts, platform=platform)
    meta["files"] = files
    (out_dir / "meta.json").write_text(json.dumps(meta, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    report = [
        f"# Review: {fm.get('title', script.parent.name)}",
        "",
        f"- Script: `{meta['script']}`",
        f"- Release: `{fm.get('release_tag', '—')}`",
        f"- Video: {meta['width']}x{meta['height']} · {dur:.1f}s · {meta['fps']} fps · scene cuts {cuts}",
        "",
        "## Checks",
        rep.markdown(),
        "",
        "## Frames",
        *[f"![{f}]({f})" for f in files if not f.startswith("key_")],
        "",
        "Keyframes: " + ", ".join(f"[{f}]({f})" for f in files if f.startswith("key_")),
        "",
        "> Automated checks cover format and copy rules only. A human/LLM reviewer must still compare every",
        "> on-screen number and UI state against `marketing/claims.yml` caveats.",
    ]
    (out_dir / "report.md").write_text("\n".join(report) + "\n", encoding="utf-8")
    rep.print(f"review {script.name} + {video.name}")
    print(f"\nwrote {out_dir}")
    return 1 if rep.failed else 0


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    p_lint = sub.add_parser("lint")
    p_lint.add_argument("scripts", nargs="*")
    p_rev = sub.add_parser("review")
    p_rev.add_argument("--script", required=True)
    p_rev.add_argument("--video", required=True)
    p_rev.add_argument("--out", required=True)
    a = ap.parse_args()
    if a.cmd == "lint":
        return cmd_lint(a.scripts)
    return cmd_review(Path(a.script).resolve(), Path(a.video).resolve(), Path(a.out).resolve())


if __name__ == "__main__":
    sys.exit(main())
