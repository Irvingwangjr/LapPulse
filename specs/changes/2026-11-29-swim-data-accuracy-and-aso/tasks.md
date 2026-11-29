# Tasks: Swim Data Accuracy & ASO Hygiene

- [x] 1. Add `SwimLapParser` (pure) with `.lap`-only selection + `.segment` fallback
- [x] 2. Delegate `HealthKitSwimService.parseLaps` to `SwimLapParser`
- [x] 3. Unit tests: laps+segments mixed, laps only, segments-only fallback
- [x] 4. `computeRecords`: lap PRs scoped to most common pool length (`lapRecordsPoolLengthMeters`)
- [x] 5. Rename fastest-100 → best average pace (code + 5 locales) and add `pr.pool_scope` caption
- [x] 6. Unit tests: mixed 25 m / 50 m records, tie-break, open-water-only, renamed field
- [x] 7. Clean `fastlane/metadata.json` keywords (no `garmin`/`佳明`) & sync `app.yaml` locales
- [x] 8. Add `scripts/preflight_audit.py`; run locally until green
- [x] 9. Wire preflight + extended banned-copy grep into `ios-ci-qa.yml`
- [x] 10. Update `specs/baseline/app-core.md` and `TEST_PLAN.md`
