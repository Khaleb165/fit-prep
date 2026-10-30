---
name: team-flutter-offline-device
description: Develop Flutter offline drafts, SQLite/Hive persistence, barcode or NFC flows, camera uploads and reminders using the team's Newgas and Fit Prep reliability conventions.
---

# Team Flutter offline and device workflows

Use this for durable or hardware-dependent features. Inspect the target storage schema, ownership rules, device service and related tests. A declared dependency does not prove the feature already uses it.

Read [storage and device contracts](references/offline-device-standard.md), focusing on the relevant storage or hardware section.

## Core invariants

- Bind every durable draft and async operation to the correct account, API environment and business record. Do not assign unowned legacy data to whoever logs in next.
- Preserve user work through failures and app restarts. Delete only the intended submitted/discarded data after the applicable completion condition succeeds.
- Make database changes incremental and transactional. Let migration failure roll back; do not reset the database to resolve a schema error.
- Serial scans, manual input and final submission must use the same domain validator. Device detection is only input capture, not proof of valid business data.
- Coordinate scan/save/edit/submit operations so late callbacks cannot recreate deleted rows or attach to a different record. Check lifecycle and session identity after awaits.
- Hardware permissions, cancellation and unavailable-device paths are first-class states. Stop/release listeners and controllers when the owning screen/session ends.

Choose the existing persistence technology unless the task needs a justified migration. Preferences handle small settings, Hive handles existing local objects, and SQLite handles relational transactional drafts. Do not add all three to a new app by default.

Verify restart/recovery, ownership and concurrency with fake devices and disposable storage first. Device tests remain necessary for camera/NFC permissions and native behavior; report what was actually exercised.
