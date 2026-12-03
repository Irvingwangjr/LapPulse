#!/usr/bin/env bash
# Publish a marketing cut for review.
#
#   scripts/marketing_publish.sh <platform> <slug> <video.mp4> [--local]
#
# 1. lints marketing/<platform>/<slug>/script.md
# 2. commits the script on branch marketing/<slug> and pushes it
# 3. uploads the video to the DRAFT GitHub Release mkt-<slug> (visible only to collaborators)
# 4. runs the review in CI (.github/workflows/marketing-review.yml) — or locally with --local
# 5. commits the review bundle (marketing/<platform>/<slug>/review/) and opens/updates the PR
#
# Requirements: git, gh (logged in), python3 + PyYAML. --local also needs ffmpeg.
# Video files are never committed (see .gitignore); delete your local copy after upload if you like.
set -euo pipefail

die() { echo "error: $*" >&2; exit 1; }

[ $# -ge 3 ] || die "usage: $0 <platform> <slug> <video.mp4> [--local]"
PLATFORM="$1"; SLUG="$2"; VIDEO="$3"; MODE="${4:-ci}"
echo "$SLUG" | grep -Eq '^[0-9]{4}-[0-9]{2}-[0-9]{2}-[a-z0-9-]+$' || die "slug must look like 2026-12-03-missed-laps"
echo "$PLATFORM" | grep -Eq '^(tiktok|reels|shorts|xiaohongshu)$' || die "platform must be tiktok | reels | shorts | xiaohongshu"
[ -f "$VIDEO" ] || die "video not found: $VIDEO"

ROOT="$(git rev-parse --show-toplevel)"
cd "$ROOT"
DIR="marketing/$PLATFORM/$SLUG"
SCRIPT="$DIR/script.md"
CURRENT_BRANCH="$(git rev-parse --abbrev-ref HEAD)"
if [[ "$CURRENT_BRANCH" == agent/* ]]; then
  BRANCH="$CURRENT_BRANCH"
else
  BRANCH="marketing/$SLUG"
fi
TAG="mkt-$SLUG"
[ -f "$SCRIPT" ] || die "$SCRIPT not found (copy marketing/_template/script.md)"
command -v gh >/dev/null || die "gh CLI not found (brew install gh && gh auth login)"
python3 -c 'import yaml' 2>/dev/null || die "PyYAML missing (python3 -m pip install --user pyyaml)"

echo "==> 1/5 lint"
python3 scripts/marketing_review.py lint "$SCRIPT" || die "fix lint failures first"

echo "==> 2/5 branch $BRANCH"
if [ "$(git rev-parse --abbrev-ref HEAD)" != "$BRANCH" ]; then
  git fetch -q origin main
  if git show-ref --verify --quiet "refs/heads/$BRANCH"; then
    git switch "$BRANCH"
  else
    git switch -c "$BRANCH" origin/main
  fi
fi
git add "$DIR"   # videos are .gitignored
git diff --cached --quiet || git commit -m "marketing($SLUG): script"
git push -u origin "$BRANCH"

echo "==> 3/5 upload video to draft release $TAG"
REPO="$(gh repo view --json nameWithOwner -q .nameWithOwner)"
if ! gh release view "$TAG" --repo "$REPO" >/dev/null 2>&1; then
  gh release create "$TAG" --repo "$REPO" --draft --target "$BRANCH" \
    --title "Marketing: $SLUG" \
    --notes "Draft archive for \`$SCRIPT\`. Stays a draft until the cut is posted."
fi
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
cp "$VIDEO" "$TMP/final.mp4"
gh release upload "$TAG" "$TMP/final.mp4" --repo "$REPO" --clobber

echo "==> 4/5 review ($MODE)"
rm -rf "$DIR/review"
REVIEW_OK=1
if [ "$MODE" = "--local" ]; then
  python3 scripts/marketing_review.py review --script "$SCRIPT" --video "$TMP/final.mp4" --out "$DIR/review" || REVIEW_OK=0
else
  # 60 s slack for local/GitHub clock skew
  STARTED="$(python3 -c 'import datetime as d; print((d.datetime.now(d.timezone.utc) - d.timedelta(seconds=60)).strftime("%Y-%m-%dT%H:%M:%SZ"))')"
  gh workflow run marketing-review.yml --repo "$REPO" --ref "$BRANCH" -f platform="$PLATFORM" -f slug="$SLUG"
  RUN=""
  for _ in $(seq 1 30); do
    sleep 3
    RUN="$(gh run list --repo "$REPO" --workflow marketing-review.yml --branch "$BRANCH" --event workflow_dispatch \
      --limit 5 --json databaseId,createdAt -q "[.[] | select(.createdAt >= \"$STARTED\")][0].databaseId // empty")"
    [ -n "$RUN" ] && break
  done
  [ -n "$RUN" ] || die "could not find the triggered workflow run"
  echo "    run: https://github.com/$REPO/actions/runs/$RUN"
  gh run watch "$RUN" --repo "$REPO" --exit-status >/dev/null || REVIEW_OK=0
  gh run download "$RUN" --repo "$REPO" -n "marketing-review-$SLUG" -D "$DIR/review" \
    || die "review bundle not available — see the run log"
fi

echo "==> 5/5 commit review bundle + PR"
git add -A "$DIR/review"
git diff --cached --quiet || git commit -m "marketing($SLUG): review bundle"
git push
RELEASE_URL="$(gh release view "$TAG" --repo "$REPO" --json url -q .url 2>/dev/null || echo "draft release $TAG")"
if ! gh pr view "$BRANCH" --repo "$REPO" >/dev/null 2>&1; then
  gh pr create --repo "$REPO" --base main --head "$BRANCH" \
    --label "marketing-video" \
    --title "marketing($PLATFORM): $SLUG" \
    --body "$(printf 'Script: `%s`\nReview: `%s/review/report.md`\nVideo (draft release): %s\n\nMerge = approved to post. Fill `results.md` 48 h after posting.\n' "$SCRIPT" "$DIR" "$RELEASE_URL")"
fi
gh pr view "$BRANCH" --repo "$REPO" --json url -q .url

[ "$REVIEW_OK" = 1 ] || die "review reported FAIL items — see $DIR/review/report.md"
echo "done: review passed"
