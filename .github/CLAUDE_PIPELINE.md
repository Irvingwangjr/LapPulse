# Claude 自动化流水线：Issue → PR → Review → Merge

1. **提需求**：新建 issue 写清需求，然后打上 `claude` 标签。只有 Owner / 协作者自己写的 issue 才会触发。
2. **实现**（`claude-implement.yml`）：Claude 按 CLAUDE.md / AGENTS.md 的 Spec-Driven 流程在 `issue-<N>` 分支实现，开一个带 `claude-auto` 标签、正文含 `Closes #N` 的 PR。需求不清时会在 issue 下留言并加 `needs-human`。
3. **Review**（`claude-review.yml`）：每次 PR 有新 commit，Claude 都会重新 review，留行内评论，并发一条「第 N 轮」总结。
4. **修改**：结论是 Request changes 时，Claude 自动修改并 push，触发下一轮 review。最多 3 轮，超过就加 `needs-human` 停下。
5. **合并**：结论是 Approve 时，对**被 review 的那个 commit** 开启 auto-merge。分支保护要求的 CI 全绿后，GitHub 自动 squash 合并并关闭 issue。

**随时叫停**：给 issue 或 PR 加 `needs-human` 标签。人工 push 新 commit 会自动取消已开启的 auto-merge，并重新 review。

## 一次性配置

**最快：** 在装了 GitHub CLI（已 `gh auth login`）的电脑上运行
`bash .github/setup-claude-pipeline.sh Irvingwangjr/LapPulse test-and-visual-qa`，
会自动完成下面除安装 App 以外的所有项（Secret 会提示你粘贴）。

手动配置（仓库 Settings）：
- **Secrets and variables → Actions**：添加 `CLAUDE_CODE_OAUTH_TOKEN`（本机运行 `claude setup-token` 生成，走订阅额度）或 `ANTHROPIC_API_KEY`（按 API 计费）。
- **General → Pull Requests**：勾选 *Allow auto-merge* 和 *Automatically delete head branches*。
- **Rules → Rulesets → New branch ruleset**：目标选默认分支，勾选 *Require a pull request before merging*（Required approvals 设为 0）和 *Require status checks to pass*，把 iOS CI 的 job 加为 required check（LapPulse：`test-and-visual-qa`；SubPulse：`build`）。**不加 required check 的话，auto-merge 不会等 CI。**
- **Issues → Labels**：新建 `claude` 标签。`claude-auto` 和 `needs-human` 会在第一次运行时自动创建。
- 仓库需要安装 Claude GitHub App（https://github.com/apps/claude）。
