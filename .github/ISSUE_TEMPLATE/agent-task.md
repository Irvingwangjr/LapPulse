---
name: Agent Task (agent-ci)
about: Trigger automated AGY Dev -> PR -> AGY Read-Only Review -> Merge pipeline
title: "feat(scope): concise task summary"
labels: ["agent:auto-merge"]
---

## Goal
Describe the desired behavior or bug fix clearly.

## Acceptance Criteria
- [ ] Implementation matches repository `AGENTS.md` / `specs/` conventions
- [ ] Automated unit / verification tests added and passing
- [ ] Minimal, focused diff

> **Trigger Labels (owner `Irvingwangjr` only)**:
> - `agent:auto-merge`: Auto-develop, review, and squash-merge when CI + `agy/code-review` pass (low-risk files only).
> - `agent:ready`: Auto-develop and review, then wait for manual merge.
> - Add `needs-human` at any time to pause automation.
