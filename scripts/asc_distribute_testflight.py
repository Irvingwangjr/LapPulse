#!/usr/bin/env python3
"""
Zero-dependency App Store Connect TestFlight auto-distribution helper.

Waits for an uploaded iOS build to finish processing (`VALID`), sets localized
What's New notes, attaches the build ONLY to the requested Beta Group
(optionally creating a dedicated single-tester / VIP external group with a
public TestFlight join link), and submits Beta App Review so same-version
builds auto-approve straight to `IN_BETA_TESTING`.
"""

from __future__ import annotations

import argparse
import base64
import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request


def b64url(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode("ascii")


def der_to_raw_rs(der: bytes) -> bytes:
    if len(der) < 8 or der[0] != 0x30:
        raise ValueError("Invalid DER ECDSA signature")
    idx = 2 if der[1] < 0x80 else 2 + (der[1] & 0x7F)
    if der[idx] != 0x02:
        raise ValueError("Invalid DER integer tag for R")
    r_len = der[idx + 1]
    r = der[idx + 2 : idx + 2 + r_len].lstrip(b"\x00").rjust(32, b"\x00")
    idx = idx + 2 + r_len
    if der[idx] != 0x02:
        raise ValueError("Invalid DER integer tag for S")
    s_len = der[idx + 1]
    s = der[idx + 2 : idx + 2 + s_len].lstrip(b"\x00").rjust(32, b"\x00")
    return r + s


class ASCClient:
    def __init__(self, key_id: str, issuer_id: str, key_path: str) -> None:
        self.key_id = key_id
        self.issuer_id = issuer_id
        self.key_path = key_path

    def make_jwt(self) -> str:
        now = int(time.time())
        header = b64url(
            json.dumps({"alg": "ES256", "kid": self.key_id, "typ": "JWT"}, separators=(",", ":")).encode()
        )
        payload = b64url(
            json.dumps(
                {"iss": self.issuer_id, "iat": now, "exp": now + 600, "aud": "appstoreconnect-v1"},
                separators=(",", ":"),
            ).encode()
        )
        signing_input = f"{header}.{payload}".encode("ascii")
        der_sig = subprocess.check_output(
            ["openssl", "dgst", "-sha256", "-sign", self.key_path],
            input=signing_input,
        )
        return f"{header}.{payload}.{b64url(der_to_raw_rs(der_sig))}"

    def request(self, method: str, path: str, body: dict | None = None) -> dict:
        data = json.dumps(body).encode("utf-8") if body is not None else None
        url = f"https://api.appstoreconnect.apple.com{path}"
        for attempt in range(4):
            headers = {
                "Authorization": f"Bearer {self.make_jwt()}",
                "Content-Type": "application/json",
            }
            req = urllib.request.Request(url, data=data, headers=headers, method=method)
            try:
                raw = urllib.request.urlopen(req, timeout=25).read().decode("utf-8")
                return json.loads(raw) if raw else {}
            except urllib.error.HTTPError as exc:
                err_body = exc.read().decode("utf-8", errors="replace")[:600]
                if exc.code >= 500 and attempt < 3:
                    time.sleep(2 * (attempt + 1))
                    continue
                return {"_error": exc.code, "_body": err_body}
            except Exception as exc:
                if attempt < 3:
                    time.sleep(2 * (attempt + 1))
                    continue
                raise RuntimeError(f"ASC request failed for {method} {path}: {exc}") from exc
        return {}


def sanitize_asc_text(text: str) -> str:
    """Strip emoji / symbol pictographs that App Store Connect rejects in whatsNew (409 INVALID_TEXT)."""
    cleaned = "".join(
        ch for ch in (text or "")
        if ord(ch) < 0x2600 or (0x2E80 <= ord(ch) <= 0xD7FF) or (0xF900 <= ord(ch) <= 0xFFEF)
    )
    return " ".join(cleaned.split())


def format_whats_new(raw_whats_new: str, build_version: str) -> tuple[str, str]:
    cleaned = sanitize_asc_text(raw_whats_new)
    if cleaned:
        return cleaned[:4000], cleaned[:4000]
    en = f"LapPulse Public Beta (Build #{build_version}): Latest co-creation improvements, stability fixes, and swim analytics polish."
    zh = f"LapPulse 内测版 (Build #{build_version})：最新泳友共创改进、稳定性修复与游泳数据分析体验优化。"
    return en, zh


def resolve_or_create_beta_group(
    client: ASCClient, app_id: str, group_name: str, create_if_missing: bool
) -> dict:
    groups = client.request("GET", f"/v1/apps/{app_id}/betaGroups?limit=200").get("data", [])
    for grp in groups:
        if grp.get("attributes", {}).get("name") == group_name:
            return grp

    if not create_if_missing:
        available = [g.get("attributes", {}).get("name") for g in groups]
        raise SystemExit(
            f"Beta Group '{group_name}' not found (create_group_if_missing=false). Available: {available}"
        )

    created = client.request(
        "POST",
        "/v1/betaGroups",
        {
            "data": {
                "type": "betaGroups",
                "attributes": {
                    "name": group_name,
                    "isInternalGroup": False,
                    "publicLinkEnabled": True,
                    "publicLinkLimitEnabled": False,
                    "feedbackEnabled": True,
                },
                "relationships": {
                    "app": {"data": {"type": "apps", "id": app_id}},
                },
            }
        },
    )
    if "_error" in created:
        raise SystemExit(f"Failed to create Beta Group '{group_name}': {created}")
    print(f"Created new external Beta Group '{group_name}' ({created['data']['id']})", flush=True)
    return created["data"]


def wait_for_valid_build(client: ASCClient, app_id: str, build_version: str, timeout_sec: int) -> str:
    deadline = time.time() + timeout_sec
    attempt = 0
    while time.time() < deadline:
        attempt += 1
        bus = client.request("GET", f"/v1/apps/{app_id}/buildUploads?limit=10").get("data", [])
        target_bu = next(
            (x for x in bus if str(x.get("attributes", {}).get("cfBundleVersion")) == str(build_version)),
            None,
        )
        if target_bu:
            build_id = target_bu["id"]
            st = target_bu["attributes"].get("state", {})
            print(
                f"[{attempt}] buildUpload #{build_version} ({build_id}) state={st.get('state')} "
                f"errors={st.get('errors')} warnings={st.get('warnings')}",
                flush=True,
            )
            if st.get("state") == "FAILED":
                raise SystemExit(f"ASC rejected buildUpload #{build_version}: {st}")
            b = client.request("GET", f"/v1/builds/{build_id}")
            if "_error" not in b and b.get("data"):
                pstate = b["data"]["attributes"].get("processingState")
                print(f"    build #{build_version} processingState={pstate}", flush=True)
                if pstate == "VALID":
                    return build_id
                if pstate in ("FAILED", "INVALID"):
                    raise SystemExit(f"Build #{build_version} failed processing: {pstate}")
        else:
            # Fallback direct lookup in /v1/builds
            q = urllib.parse.urlencode({"filter[app]": app_id, "filter[version]": build_version, "limit": 5})
            bs = client.request("GET", f"/v1/builds?{q}").get("data", [])
            if bs:
                build_id = bs[0]["id"]
                pstate = bs[0]["attributes"].get("processingState")
                print(f"[{attempt}] direct build #{build_version} ({build_id}) processingState={pstate}", flush=True)
                if pstate == "VALID":
                    return build_id
            else:
                print(f"[{attempt}] waiting for Build #{build_version} to appear in ASC...", flush=True)
        time.sleep(20)
    raise SystemExit(f"Timed out after {timeout_sec}s waiting for Build #{build_version} to become VALID")


def upsert_beta_localizations(client: ASCClient, build_id: str, en_notes: str, zh_notes: str) -> None:
    existing = client.request("GET", f"/v1/builds/{build_id}/betaBuildLocalizations").get("data", [])
    by_locale = {item["attributes"]["locale"]: item["id"] for item in existing}
    for locale, text in [("en-US", en_notes), ("zh-Hans", zh_notes)]:
        if locale in by_locale:
            res = client.request(
                "PATCH",
                f"/v1/betaBuildLocalizations/{by_locale[locale]}",
                {"data": {"type": "betaBuildLocalizations", "id": by_locale[locale], "attributes": {"whatsNew": text}}},
            )
        else:
            res = client.request(
                "POST",
                "/v1/betaBuildLocalizations",
                {
                    "data": {
                        "type": "betaBuildLocalizations",
                        "attributes": {"locale": locale, "whatsNew": text},
                        "relationships": {"build": {"data": {"type": "builds", "id": build_id}}},
                    }
                },
            )
        if "_error" in res:
            print(f"Warning: betaBuildLocalizations ({locale}) returned {res}", flush=True)


def write_step_summary(lines: list[str]) -> None:
    summary_path = os.environ.get("GITHUB_STEP_SUMMARY")
    if not summary_path:
        return
    with open(summary_path, "a", encoding="utf-8") as fh:
        fh.write("\n".join(lines) + "\n")


def main() -> int:
    parser = argparse.ArgumentParser(description="Auto-distribute an uploaded iOS build to TestFlight.")
    parser.add_argument("--app-id", required=True)
    parser.add_argument("--build-version", required=True)
    parser.add_argument("--key-id", required=True)
    parser.add_argument("--issuer-id", required=True)
    parser.add_argument("--key-path", required=True)
    parser.add_argument("--beta-group", default="LapPulse Swim Friends")
    parser.add_argument("--create-group-if-missing", action="store_true")
    parser.add_argument("--whats-new", default="")
    parser.add_argument("--timeout-sec", type=int, default=900)
    args = parser.parse_args()

    client = ASCClient(args.key_id, args.issuer_id, args.key_path)
    group = resolve_or_create_beta_group(client, args.app_id, args.beta_group, args.create_group_if_missing)
    group_id = group["id"]
    group_attrs = group.get("attributes", {})

    build_id = wait_for_valid_build(client, args.app_id, args.build_version, args.timeout_sec)

    en_notes, zh_notes = format_whats_new(args.whats_new, args.build_version)
    upsert_beta_localizations(client, build_id, en_notes, zh_notes)

    attach_res: dict = {}
    for attempt in range(6):
        attach_res = client.request(
            "POST",
            f"/v1/betaGroups/{group_id}/relationships/builds",
            {"data": [{"type": "builds", "id": build_id}]},
        )
        if "_error" not in attach_res or attach_res["_error"] == 409:
            break
        if attach_res["_error"] == 404 and attempt < 5:
            print(f"Build #{args.build_version} still propagating to /v1/builds (attempt {attempt + 1}/6); retrying in 10s...", flush=True)
            time.sleep(10)
            continue
        break
    if "_error" in attach_res and attach_res["_error"] != 409:
        raise SystemExit(f"Failed to attach Build #{args.build_version} to '{args.beta_group}': {attach_res}")
    print(f"Attached Build #{args.build_version} to Beta Group '{args.beta_group}' ({group_id})", flush=True)

    sub_res = client.request(
        "POST",
        "/v1/betaAppReviewSubmissions",
        {"data": {"type": "betaAppReviewSubmissions", "relationships": {"build": {"data": {"type": "builds", "id": build_id}}}}},
    )
    if "_error" in sub_res and sub_res["_error"] != 409:
        print(f"Note: betaAppReviewSubmissions returned {sub_res}", flush=True)

    time.sleep(6)
    bbd = client.request("GET", f"/v1/builds/{build_id}/buildBetaDetail").get("data", {}).get("attributes", {})
    sub = client.request("GET", f"/v1/builds/{build_id}/betaAppReviewSubmission").get("data")
    review_state = sub["attributes"].get("betaReviewState") if sub else None
    refreshed_grp = client.request("GET", f"/v1/betaGroups/{group_id}").get("data", {}).get("attributes", group_attrs)
    public_link = refreshed_grp.get("publicLink") or "(internal / invite-only group)"

    summary = [
        f"### TestFlight Build #{args.build_version} Distributed",
        f"- **Beta Group**: `{args.beta_group}`",
        f"- **Public Link**: {public_link}",
        f"- **Internal / External State**: `{bbd.get('internalBuildState')}` / `{bbd.get('externalBuildState')}`",
        f"- **Beta App Review**: `{review_state}`",
        f"- **What's New**: {en_notes}",
    ]
    print("\n".join(summary), flush=True)
    write_step_summary(summary)
    return 0


if __name__ == "__main__":
    sys.exit(main())
