---
name: team-flutter-quality
description: Verify Flutter changes and prepare builds using team conventions for focused tests, analyzer checks, environments, signing and release evidence. Use for regressions, build checks and release readiness.
---

# Team Flutter quality and delivery

Inspect the target SDK constraint, lockfile, lint configuration, tests, platform configuration and existing CI before choosing commands. Preserve unrelated working-tree changes. Do not infer that a source app builds because its files were used as examples.

Use [verification and release matrix](references/quality-standard.md) to select checks appropriate to the changed behavior.

## Verification workflow

1. Identify the invariant at risk: payload shape, provider ordering, draft ownership, UI action, migration or native configuration. Reproduce the defect or encode the meaningful behavior in a focused test when warranted.
2. Inject services/clients and use controlled futures for async races. Use disposable local storage and fake device/network adapters. Tests should not require production credentials or live mutations.
3. Format changed Dart files, run analysis and relevant tests using the existing repository commands. Run the full suite when changes cross shared behavior or repository policy requires it. Distinguish existing failures from introduced ones without suppressing them.
4. Build the relevant entrypoint/flavor only when build verification is relevant or requested. Native permissions, NFC/camera, signing and application identity require their own checks.
5. Inspect the final diff for accidental environment values, generated artifacts, unrelated formatting or version changes. Report exact checks and blockers, including device/platform cases not exercised.

No blanket dependency upgrade, version bump, signing-key replacement or release upload follows from a normal feature request. A release request authorizes preparation within its stated scope; distribution must match the user’s explicit destination and authorization. Inspect automation triggers before pushing tags or running a publish lane.
