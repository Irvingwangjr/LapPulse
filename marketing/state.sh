# Source only from the trusted application checkout. Never run code from growth-data.
set -euo pipefail
export GROWTH_STATE_DIR="${RUNNER_TEMP:?}/state"
export GIT_TERMINAL_PROMPT=0

# Pass auth to Git subprocesses, including publish.py's receipt pushes. Nothing
# secret is embedded in the remote URL, helper, checkout or Git config on disk.
export GIT_CONFIG_COUNT=2
export GIT_CONFIG_KEY_0=credential.helper GIT_CONFIG_VALUE_0=''
export GIT_CONFIG_KEY_1="credential.${GITHUB_SERVER_URL:?}.helper"
export GIT_CONFIG_VALUE_1='!f() { if test "$1" = get; then printf "%s\n" "username=x-access-token" "password=$GITHUB_TOKEN"; fi; }; f'

growth_git() {
  git -C "$GROWTH_STATE_DIR" "$@"
}

# Reject symlinks, submodules, .gitattributes, script files and unexpected
# paths *before* materializing any state into the temporary worktree.
growth_check_tree() {
  growth_git ls-tree -rz "$1" | python3 -c '
import re, sys
allowed = rb"(receipts/[0-9a-f]{64}\.json|marketing/(analytics/[-_a-zA-Z0-9]{11}\.json|LEARNINGS\.md))"
for entry in sys.stdin.buffer.read().split(b"\0"):
    if not entry:
        continue
    meta, name = entry.split(b"\t", 1)
    if not meta.startswith(b"100644 blob ") or not re.fullmatch(allowed, name):
        sys.exit("Unexpected path or file mode in growth-data. Refusing to use state.")
'
}

growth_open() {
  mkdir "$GROWTH_STATE_DIR"
  growth_git init --quiet --initial-branch=growth-data
  growth_git config core.hooksPath /dev/null
  growth_git config user.name 'github-actions[bot]'
  growth_git config user.email '41898282+github-actions[bot]@users.noreply.github.com'
  growth_git remote add origin "${GITHUB_SERVER_URL}/${GITHUB_REPOSITORY:?}.git"
  if growth_git ls-remote --quiet --exit-code --heads origin refs/heads/growth-data >/dev/null; then
    growth_git fetch --quiet --no-tags --depth=1 origin refs/heads/growth-data:refs/remotes/origin/growth-data
    growth_check_tree refs/remotes/origin/growth-data
    growth_git checkout --quiet -B growth-data refs/remotes/origin/growth-data
  else
    # Only an absent ref (exit 2) is a valid first run. Auth/service errors fail closed.
    local status=$?
    if [[ $status != 2 ]]; then return "$status"; fi
  fi
}

growth_save_analytics() {
  local outputs=() path
  for path in marketing/analytics marketing/LEARNINGS.md; do
    if [[ -e "$GROWTH_STATE_DIR/$path" ]]; then outputs+=("$path"); fi
  done
  if (( ${#outputs[@]} == 0 )); then return; fi
  growth_git add -- "${outputs[@]}"
  if growth_git diff --cached --quiet --exit-code; then return; fi
  growth_check_tree "$(growth_git write-tree)"
  growth_git commit --quiet -m 'Update public YouTube milestones'
  growth_git push origin HEAD:refs/heads/growth-data
}
