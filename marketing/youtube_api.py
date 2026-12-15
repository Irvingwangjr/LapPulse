"""Small Google API client. No SDK, token files, interactive login or retries."""

import functools
import hashlib
import json
import os
import re
from urllib.parse import urlencode, urlsplit
from urllib.request import HTTPRedirectHandler, Request, build_opener

API = "https://www.googleapis.com/"
UPLOAD = "/upload/youtube/v3/videos"


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


def request(url, *, service=None, method="GET", data=None, headers=None):
    headers = dict(headers or {})
    if service:
        headers["Authorization"] = "Bearer " + access_token(service)
    try:
        req = Request(url, method=method, headers=headers, data=data)
        return build_opener(NoRedirect()).open(req, timeout=300)
    except Exception:
        raise RuntimeError("Google request failed. Check permissions and receipts.") from None


def decode(response):
    try:
        value = json.load(response)
        if isinstance(value, dict) and "error" not in value:
            return value
    except Exception:
        pass
    raise RuntimeError("Invalid Google response.")


@functools.lru_cache(maxsize=2)
def access_token(service):
    try:
        credentials = json.loads(os.environ[service + "_OAUTH_JSON"])
        form = {key: credentials[key] for key in ("client_id", "client_secret", "refresh_token")}
        form["grant_type"] = "refresh_token"
        with request("https://oauth2.googleapis.com/token", method="POST",
                     data=urlencode(form).encode()) as response:
            token = decode(response)["access_token"]
            if isinstance(token, str) and token:
                return token
    except Exception:
        pass
    raise RuntimeError("OAuth unavailable. Check the configured credentials.")


def youtube_get(resource, **params):
    if not re.fullmatch(r"[a-zA-Z]+", resource):
        raise RuntimeError("Unexpected YouTube resource.")
    url = API + "youtube/v3/" + resource + "?" + urlencode(params)
    with request(url, service="YOUTUBE") as response:
        return decode(response)


def verify_channel(config):
    expected = config["youtube"]
    items = youtube_get("channels", part="snippet", mine="true").get("items", [])
    if (len(items) != 1 or items[0]["id"] != expected["channel_id"]
            or items[0]["snippet"].get("customUrl", "").casefold() != expected["handle"].casefold()):
        raise RuntimeError("YouTube account does not match the product.")
    return items[0]


def download_master(file_id, folder_id, digest, output):
    """Reject aliases, moved assets and files outside this product's Drive tree."""
    current = file_id
    seen = set()
    while current != folder_id:
        if current in seen or not re.fullmatch(r"[\w-]+", current, re.ASCII):
            raise RuntimeError("Invalid Drive ancestry.")
        seen.add(current)
        url = API + "drive/v3/files/" + current + "?fields=mimeType,parents,trashed&supportsAllDrives=true"
        with request(url, service="DRIVE") as response:
            meta = decode(response)
        expected = "video/mp4" if current == file_id else "application/vnd.google-apps.folder"
        parents = meta.get("parents", [])
        if meta.get("trashed") or meta.get("mimeType") != expected or len(parents) != 1:
            raise RuntimeError("Drive asset outside approved folder or wrong type.")
        current = parents[0]
    if not seen:
        raise RuntimeError("Expected a Drive file inside the approved folder.")
    h = hashlib.sha256()
    url = API + "drive/v3/files/" + file_id + "?alt=media&supportsAllDrives=true"
    with request(url, service="DRIVE") as response:
        while block := response.read(1024 * 1024):
            output.write(block)
            h.update(block)
    size = output.tell()
    if not size or h.hexdigest() != digest:
        raise RuntimeError("Drive master does not match archive.sha256.")
    output.seek(0)
    return size


def upload_video(body, stream, size):
    params = urlencode({"part": ",".join(body), "uploadType": "resumable", "notifySubscribers": "false"})
    headers = {"Content-Type": "application/json", "X-Upload-Content-Length": str(size),
               "X-Upload-Content-Type": "video/mp4"}
    with request(API.rstrip("/") + UPLOAD + "?" + params, service="YOUTUBE", method="POST",
                 data=json.dumps(body).encode(), headers=headers) as response:
        url = response.headers.get("Location", "")
        loc = urlsplit(url)
        if (response.status != 200 or loc.scheme != "https" or loc.path != UPLOAD
                or loc.netloc not in {"www.googleapis.com", "youtube.googleapis.com", "upload.youtube.googleapis.com"}):
            raise RuntimeError("Unexpected YouTube upload session.")
    with request(url, service="YOUTUBE", method="PUT", data=stream,
                 headers={"Content-Type": "video/mp4", "Content-Length": str(size)}) as response:
        return decode(response)
