# Copy Deck: Swim Review + Plan (en / zh-Hans drafts)

`ja`, `de`, `es` must be **transcreated** by the implementer using the glossary in design.md §9 and LOCALIZATION_PLAYBOOK (keep specifier parity; run `preflight_audit.py`). Lengths: tab label ≤ 8 chars, chips ≤ 10, verdict ≤ 2 lines at 390 pt.

| Key | en | zh-Hans |
|---|---|---|
| `tab.plan` | Plan | 计划 |
| `review.title` | Swim Review | 训练复盘 |
| `review.type.continuous` | Continuous | 连续游 |
| `review.type.interval` | Intervals | 间歇 |
| `review.type.technique` | Technique | 技术·混合 |
| `review.type.open_water` | Open Water | 公开水域 |
| `review.score.performance` | Result | 成绩 |
| `review.score.technique` | Technique | 技术 |
| `review.score.out_of` | /10 | /10 |
| `review.calibrating` | Calibrating · %d more similar swims | 校准中 · 再游 %d 次同类训练即可评分 |
| `review.compare.best_distance` | Best at %@ | %@ 最佳 |
| `review.compare.best_technique` | Best technique swim | 技术最好的一次 |
| `review.compare.recent_avg` | 4-week average | 近 4 周平均 |
| `review.quarters.title` | Splits by quarter | 分段表现 |
| `review.flag.accelerate` | Built ↑ | 加速 ↑ |
| `review.flag.fade` | Faded ↓ | 掉速 ↓ |
| `review.hr_cost` | HR at this pace %1$d bpm · %2$@ vs usual | 同配速心率 %1$d · 比平时 %2$@ |
| `review.why_title` | Why | 原因 |
| `review.no_strokes` | No stroke counts recorded — technique score uses the metrics available. | 本次没有划数数据，技术分仅按可用指标计算。 |
| `review.verdict.best_distance` | Your best real %1$@ so far — %2$@ | %1$@ 真实成绩目前最好，%2$@ |
| `review.verdict.clause_accelerate` | still built speed over the last %@ | 最后 %@ 还能明显加速 |
| `review.verdict.efficiency_cost` | Strong result, but it cost more effort than usual. | 成绩不错，但效率付出的代价偏大。 |
| `review.verdict.technique_day` | Technique & mixed work — good stroke economy, a reset day. | 技术/混合训练，省划不错，更像调整状态的一天。 |
| `review.verdict.fade` | Pace slipped %2$d%% from %1$@ on. | 从 %1$@ 开始掉速 %2$d%%。 |
| `review.verdict.steady` | Steady, controlled swim. | 节奏稳定、控制得当的一次。 |
| `review.explainer.title` | How this score works | 分数怎么算 |
| `review.explainer.basis` | Compared with %1$d similar swims (%2$@) | 对比 %1$d 次同类训练（%2$@） |
| `plan.bottleneck.title` | What's holding you back | 当前瓶颈 |
| `plan.bottleneck.continuity_gap` | You're efficient in intervals; holding that form over long continuous swims is the gap. | 间歇游得很高效，连续长游还保持不住高效泳姿。 |
| `plan.bottleneck.endurance` | Your longest unbroken swim is %@ — distance is the next step. | 最长连续只有 %@，下一步是把距离游下来。 |
| `plan.bottleneck.aerobic_cost` | Same pace is costing a higher heart rate lately — build the aerobic base. | 最近同样配速心率更高，先把有氧底子打稳。 |
| `plan.bottleneck.plateau` | SWOLF has been flat for 4 weeks — time for a new stimulus. | SWOLF 已经 4 周没变化，需要换个刺激。 |
| `plan.bottleneck.balanced` | Balanced and improving — keep the rhythm. | 各项均衡在进步，保持节奏。 |
| `plan.ingredient.efficiency` | Efficiency | 效率 |
| `plan.ingredient.stability` | Stability | 稳定 |
| `plan.ingredient.continuity` | Continuity | 连续 |
| `plan.ingredients.footer` | Combine all three and you're at the next level. | 把三件事合在一起，就是下一个档次。 |
| `plan.goals.title` | Block Goals | 阶段目标 |
| `plan.goals.last` | Last: %@ | 上次 %@ |
| `plan.goals.edit` | Edit goals | 编辑目标 |
| `plan.week.title` | Week %1$d of %2$d | 第 %1$d 周 / 共 %2$d 周 |
| `plan.week.this_week` | This Week | 本周计划 |
| `plan.recent.title` | Recent swims | 最近 5 次 |
| `plan.session.warmup` | Warm-up | 热身 |
| `plan.session.drill` | Drills | 技术 |
| `plan.session.main` | Main set | 主项 |
| `plan.session.cooldown` | Cool-down | 放松 |
| `plan.session.auto_checked` | Auto-checked · %@ | 已自动核对 · %@ |
| `plan.session.open_review` | Open this swim's review | 查看这次复盘 |
| `plan.session.mark_done` | Mark as done | 标记为已完成 |
| `plan.session.skip` | Skip | 跳过 |
| `plan.setup.title` | Build your 4-week plan | 生成你的 4 周计划 |
| `plan.setup.sessions` | Swims per week | 每周游几次 |
| `plan.setup.distance` | Target continuous distance | 目标连续距离 |
| `plan.setup.css` | Threshold pace (CSS) | 临界配速（CSS） |
| `plan.setup.css_estimate` | Estimate from my swims | 根据我的记录估算 |
| `plan.setup.css_tested` | I did a 400 + 200 test | 我做过 400+200 测试 |
| `plan.setup.cta` | Generate my plan | 生成我的 4 周计划 |
| `plan.empty` | Sync or log 3 swims and we'll find your bottleneck. | 先同步或记录 3 次游泳，我们来找你的瓶颈。 |
| `plan.phase.done` | Block complete · %1$d of %2$d goals hit | 本阶段完成 · 达成 %1$d / %2$d 个目标 |
| `plan.phase.repeat` | Repeat this block | 重复本阶段 |
| `plan.phase.next` | Build next block | 生成下一阶段 |
| `plan.today` | Today · %1$@ · %2$@ | 今天 · %1$@ · %2$@ |
| `plan.today_rest` | Rest day · next %@ | 今天休息 · 下次 %@ |
| `plan.locked_cta` | Unlock the full weekly plan | 解锁完整周计划 |
| `plan.demo_label` | Sample plan | 示例计划 |
| `paywall.bullet_plan` | Personal 4-week plans that auto-check every swim | 专属 4 周计划，每次游完自动核对 |
