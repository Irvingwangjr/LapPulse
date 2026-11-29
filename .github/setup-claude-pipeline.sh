#!/usr/bin/env bash
# 一次性配置 Claude 自动化流水线所需的仓库设置（需要仓库管理员权限）。
#
# 用法（在装了 GitHub CLI 并已 `gh auth login` 的电脑上）：
#   bash setup-claude-pipeline.sh <owner/repo> <required-check-name>
# 例：
#   bash setup-claude-pipeline.sh Irvingwangjr/LapPulse test-and-visual-qa
#   bash setup-claude-pipeline.sh Irvingwangjr/SubPulse build
#
# 做的事（可重复运行）：
#   1. 开启 Allow auto-merge、合并后自动删除分支
#   2. 创建 / 更新保护默认分支的 ruleset：必须走 PR（0 个 approval）、必须通过指定 CI 检查；仓库管理员可绕过
#   3. 创建 claude / claude-auto / needs-human 标签
#   4. 如果还没有，提示你粘贴 CLAUDE_CODE_OAUTH_TOKEN（输入不会回显，也不会出现在命令历史里）
set -euo pipefail

REPO="${1:?用法: $0 <owner/repo> <required-check-name>}"
CHECK="${2:?用法: $0 <owner/repo> <required-check-name>}"
RULESET_NAME="Claude pipeline: protect default branch"

command -v gh >/dev/null || { echo "需要先安装 GitHub CLI：https://cli.github.com" >&2; exit 1; }
gh auth status >/dev/null 2>&1 || { echo "请先运行 gh auth login" >&2; exit 1; }

echo "==> [$REPO] 开启 auto-merge 与自动删除分支"
gh api -X PATCH "repos/$REPO" -F allow_auto_merge=true -F delete_branch_on_merge=true >/dev/null

echo "==> [$REPO] 配置默认分支 ruleset（required check: $CHECK）"
payload=$(cat <<JSON
{
  "name": "$RULESET_NAME",
  "target": "branch",
  "enforcement": "active",
  "conditions": { "ref_name": { "include": ["~DEFAULT_BRANCH"], "exclude": [] } },
  "bypass_actors": [ { "actor_id": 5, "actor_type": "RepositoryRole", "bypass_mode": "always" } ],
  "rules": [
    { "type": "deletion" },
    { "type": "non_fast_forward" },
    { "type": "pull_request", "parameters": {
        "required_approving_review_count": 0,
        "dismiss_stale_reviews_on_push": false,
        "require_code_owner_review": false,
        "require_last_push_approval": false,
        "required_review_thread_resolution": false } },
    { "type": "required_status_checks", "parameters": {
        "strict_required_status_checks_policy": false,
        "required_status_checks": [ { "context": "$CHECK" } ] } }
  ]
}
JSON
)
existing=$(gh api "repos/$REPO/rulesets" --jq ".[] | select(.name == \"$RULESET_NAME\") | .id" | head -n1)
if [ -n "$existing" ]; then
  printf '%s' "$payload" | gh api -X PUT "repos/$REPO/rulesets/$existing" --input - >/dev/null
  echo "    已更新 ruleset #$existing"
else
  printf '%s' "$payload" | gh api -X POST "repos/$REPO/rulesets" --input - >/dev/null
  echo "    已创建 ruleset"
fi

echo "==> [$REPO] 创建标签"
gh label create claude      -R "$REPO" --color 0E8A16 --description "交给 Claude 实现这个 issue" --force
gh label create claude-auto -R "$REPO" --color 7C3AED --description "Claude 自动化流水线管理的 PR" --force
gh label create needs-human -R "$REPO" --color D93F0B --description "Claude 流水线已停下，需要人工处理" --force

echo "==> [$REPO] 检查 Secret"
secrets=$(gh secret list -R "$REPO" --json name --jq '.[].name')
if printf '%s\n' "$secrets" | grep -qxE 'CLAUDE_CODE_OAUTH_TOKEN|ANTHROPIC_API_KEY'; then
  echo "    已存在 Claude 凭据 Secret，跳过"
else
  echo "    请粘贴 CLAUDE_CODE_OAUTH_TOKEN（先在本机运行 \`claude setup-token\` 生成），回车结束："
  gh secret set CLAUDE_CODE_OAUTH_TOKEN -R "$REPO"
fi

echo "✅ $REPO 配置完成"
