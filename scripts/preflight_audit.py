#!/usr/bin/env python3
"""LapPulse release preflight audit (stdlib only).

Usage:
    python3 scripts/preflight_audit.py --project LapPulse

Checks:
  1. Every <project>/Resources/*.lproj/Localizable.strings parses, has no duplicate keys,
     and has the same key set as en.lproj.
  2. Per key, printf-style format specifiers match en.lproj (`%d` == `%1$d`; `%%` ignored).
  3. Every App Store locale in fastlane/metadata.json has a bundled .lproj.
  4. fastlane/metadata.json field length limits (name/subtitle 30, keywords 100,
     promotionalText 170, description 4000).
  5. Banned copy (competitor bashing / defensive geek terms) in strings, metadata.json and
     app.yaml; third-party trademarks in keyword fields.
  6. app.yaml locales match metadata.json (only when PyYAML is installed).

Exits 1 if any check fails.
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

METADATA_LIMITS = {
    "name": 30,
    "subtitle": 30,
    "keywords": 100,
    "promotionalText": 170,
    "description": 4000,
}

# Store locale -> bundled .lproj folder name
STORE_TO_LPROJ = {
    "en-US": "en",
    "zh-Hans": "zh-Hans",
    "ja": "ja",
    "de-DE": "de",
    "es-MX": "es",
}

# Case-insensitive regexes. Competitor bashing, defensive "geek" copy and price shaming.
BANNED_COPY = [
    r"闪退",
    r"崩溃",
    r"零账号",
    r"无服务器",
    r"\$180",
    r"buggy",
    r"\bcrash(es|ed|ing)?\b",
    r"Abstürze",
    r"se cierren",
]

# Third-party trademarks must never be used as App Store keywords (Guideline 2.3.7).
BANNED_KEYWORD_TRADEMARKS = [
    r"garmin",
    r"佳明",
    r"ガーミン",
    r"coros",
    r"strava",
    r"fitbit",
    r"suunto",
    r"polar",
    r"myswimpro",
]

FORMAT_RE = re.compile(
    r"%(?:(?P<pos>\d+)\$)?[-+#0']*(?:\d+|\*)?(?:\.(?:\d+|\*))?(?:hh|h|ll|l|q|L|z|t|j)?(?P<conv>[@dDiuUxXoOfFeEgGaAcCsSp%])"
)

CONV_CLASS = {
    "d": "d", "D": "d", "i": "d",
    "u": "u", "U": "u",
    "x": "x", "X": "x",
    "o": "o", "O": "o",
    "f": "f", "F": "f", "e": "f", "E": "f", "g": "f", "G": "f", "a": "f", "A": "f",
    "@": "@",
    "c": "c", "C": "c",
    "s": "s", "S": "s",
    "p": "p",
}


class StringsParseError(Exception):
    pass


def parse_strings(text: str) -> list[tuple[str, str]]:
    """Parse an old-style .strings file into (key, value) pairs, preserving duplicates."""
    pairs: list[tuple[str, str]] = []
    i, n = 0, len(text)

    def skip_ws_and_comments(j: int) -> int:
        while j < n:
            if text[j].isspace() or text[j] == "﻿":
                j += 1
            elif text.startswith("/*", j):
                end = text.find("*/", j + 2)
                if end < 0:
                    raise StringsParseError(f"unterminated comment at offset {j}")
                j = end + 2
            elif text.startswith("//", j):
                end = text.find("\n", j)
                j = n if end < 0 else end + 1
            else:
                break
        return j

    def read_quoted(j: int) -> tuple[str, int]:
        if j >= n or text[j] != '"':
            line = text.count("\n", 0, j) + 1
            raise StringsParseError(f"expected '\"' at line {line}")
        j += 1
        out = []
        while j < n:
            ch = text[j]
            if ch == "\\":
                if j + 1 >= n:
                    break
                nxt = text[j + 1]
                mapping = {"n": "\n", "t": "\t", "r": "\r", '"': '"', "\\": "\\", "'": "'"}
                if nxt in mapping:
                    out.append(mapping[nxt])
                    j += 2
                elif nxt in "uU" and j + 5 < n:
                    out.append(chr(int(text[j + 2 : j + 6], 16)))
                    j += 6
                else:
                    out.append(nxt)
                    j += 2
            elif ch == '"':
                return "".join(out), j + 1
            else:
                out.append(ch)
                j += 1
        line = text.count("\n", 0, j) + 1
        raise StringsParseError(f"unterminated string near line {line}")

    while True:
        i = skip_ws_and_comments(i)
        if i >= n:
            break
        key, i = read_quoted(i)
        i = skip_ws_and_comments(i)
        if i >= n or text[i] != "=":
            line = text.count("\n", 0, i) + 1
            raise StringsParseError(f"expected '=' after key {key!r} at line {line}")
        i = skip_ws_and_comments(i + 1)
        value, i = read_quoted(i)
        i = skip_ws_and_comments(i)
        if i >= n or text[i] != ";":
            line = text.count("\n", 0, i) + 1
            raise StringsParseError(f"expected ';' after value for {key!r} at line {line}")
        i += 1
        pairs.append((key, value))
    return pairs


def format_signature(value: str) -> list[tuple[int, str]]:
    """Return sorted (argument position, conversion class) pairs; `%d` == `%1$d`."""
    sig: list[tuple[int, str]] = []
    next_pos = 1
    for m in FORMAT_RE.finditer(value):
        conv = m.group("conv")
        if conv == "%":
            continue
        if m.group("pos"):
            pos = int(m.group("pos"))
        else:
            pos = next_pos
            next_pos += 1
        sig.append((pos, CONV_CLASS[conv]))
    return sorted(set(sig))


def fmt_sig(sig: list[tuple[int, str]]) -> str:
    return " ".join(f"%{p}${c}" for p, c in sig) or "(none)"


def resolve_paths(project: str) -> tuple[Path, Path]:
    """Return (repo_root, app_source_dir)."""
    p = Path(project)
    if not p.is_absolute():
        cwd_candidate = Path.cwd() / p
        script_root = Path(__file__).resolve().parent.parent
        p = cwd_candidate if cwd_candidate.exists() else script_root / p
    p = p.resolve()
    if (p / "Resources").is_dir():
        return p.parent, p
    if (p / p.name / "Resources").is_dir():
        return p, p / p.name
    raise SystemExit(f"ERROR: cannot find Resources/ for project {project!r} (looked in {p})")


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--project", required=True, help="App source dir name or path (e.g. LapPulse)")
    args = ap.parse_args()

    root, app_dir = resolve_paths(args.project)
    failures: list[str] = []
    passes: list[str] = []

    def fail(msg: str) -> None:
        failures.append(msg)

    # 1–2. Localizable.strings parity -------------------------------------------------
    lproj_files = sorted((app_dir / "Resources").glob("*.lproj/Localizable.strings"))
    tables: dict[str, dict[str, str]] = {}
    for f in lproj_files:
        lang = f.parent.name[: -len(".lproj")]
        try:
            pairs = parse_strings(f.read_text(encoding="utf-8"))
        except (StringsParseError, UnicodeDecodeError) as e:
            fail(f"[strings] {f.relative_to(root)}: parse error: {e}")
            continue
        table: dict[str, str] = {}
        for k, v in pairs:
            if k in table:
                fail(f"[strings] {lang}: duplicate key {k!r}")
            table[k] = v
        tables[lang] = table

    if "en" not in tables:
        fail("[strings] en.lproj/Localizable.strings missing or unparsable (canonical schema)")
    else:
        base = tables["en"]
        for lang, table in sorted(tables.items()):
            if lang == "en":
                continue
            missing = sorted(set(base) - set(table))
            extra = sorted(set(table) - set(base))
            for k in missing:
                fail(f"[keys] {lang}: missing key {k!r}")
            for k in extra:
                fail(f"[keys] {lang}: extra key {k!r} not in en")
            for k in sorted(set(base) & set(table)):
                a, b = format_signature(base[k]), format_signature(table[k])
                if a != b:
                    fail(f"[format] {lang}: {k!r} specifiers {fmt_sig(b)} != en {fmt_sig(a)}")
        passes.append(f"strings: {len(tables)} locales x {len(base)} keys, format specifiers checked")

    def scan_banned(label: str, text: str) -> None:
        for pat in BANNED_COPY:
            for m in re.finditer(pat, text, flags=re.IGNORECASE):
                line = text.count("\n", 0, m.start()) + 1
                fail(f"[banned] {label}:{line}: banned copy {m.group(0)!r}")

    for f in lproj_files:
        scan_banned(str(f.relative_to(root)), f.read_text(encoding="utf-8", errors="replace"))

    # 3–5. fastlane/metadata.json ------------------------------------------------------
    meta_path = root / "fastlane" / "metadata.json"
    meta_locales: dict = {}
    if not meta_path.is_file():
        fail(f"[metadata] {meta_path.relative_to(root)} not found")
    else:
        raw = meta_path.read_text(encoding="utf-8")
        scan_banned("fastlane/metadata.json", raw)
        try:
            meta_locales = json.loads(raw).get("locales", {})
        except json.JSONDecodeError as e:
            fail(f"[metadata] invalid JSON: {e}")
        for loc, fields in sorted(meta_locales.items()):
            lproj = STORE_TO_LPROJ.get(loc, loc.split("-")[0])
            if lproj not in tables:
                fail(f"[parity] store locale {loc} has no bundled {lproj}.lproj/Localizable.strings")
            for field, limit in METADATA_LIMITS.items():
                val = fields.get(field)
                if val is None:
                    if field != "promotionalText":
                        fail(f"[metadata] {loc}.{field} missing")
                    continue
                if len(val) > limit:
                    fail(f"[metadata] {loc}.{field} is {len(val)} chars (> {limit})")
            kw = fields.get("keywords", "")
            for pat in BANNED_KEYWORD_TRADEMARKS:
                if re.search(pat, kw, flags=re.IGNORECASE):
                    fail(f"[trademark] {loc}.keywords contains third-party trademark matching {pat!r}")
            if ", " in kw:
                fail(f"[metadata] {loc}.keywords has spaces after commas (wastes characters)")
        passes.append(f"metadata.json: {len(meta_locales)} locales within Apple limits")

    # app.yaml ---------------------------------------------------------------------------
    app_yaml = root / "app.yaml"
    if app_yaml.is_file():
        raw = app_yaml.read_text(encoding="utf-8")
        scan_banned("app.yaml", raw)
        try:
            import yaml  # type: ignore
        except ImportError:
            passes.append("app.yaml: banned-copy scanned (PyYAML not installed, sync check skipped)")
        else:
            data = yaml.safe_load(raw) or {}
            key_map = {
                "name": "name",
                "subtitle": "subtitle",
                "keywords": "keywords",
                "promotional_text": "promotionalText",
                "description": "description",
            }
            for loc, fields in sorted((data.get("locales") or {}).items()):
                m = meta_locales.get(loc)
                if m is None:
                    fail(f"[app.yaml] locale {loc} not in metadata.json")
                    continue
                for yk, jk in key_map.items():
                    if (fields or {}).get(yk) != m.get(jk):
                        fail(f"[app.yaml] {loc}.{yk} out of sync with metadata.json {jk}")
            passes.append("app.yaml: banned-copy scanned and synced with metadata.json")

    # Report -----------------------------------------------------------------------------
    for p in passes:
        print(f"PASS  {p}")
    if failures:
        for f in failures:
            print(f"FAIL  {f}", file=sys.stderr)
        print(f"\npreflight_audit: {len(failures)} failure(s)", file=sys.stderr)
        return 1
    print("\npreflight_audit: all checks passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
