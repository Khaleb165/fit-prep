# Durable state and device workflows

## Ownership and storage

Capture stable account ID when supplied by the server plus normalized API environment. If the target only has username, preserve exact case unless the backend explicitly defines case folding. Include a session revision so logout/login as the same account still invalidates old operations.

Bottling uses an account-specific SQLite filename derived from API + exact username. That is a useful ownership example, not encryption. Row-level ownership with enforced predicates can also work. Pending’s single draft resume slot checks username and selected IDs; do not mistake that for the stronger cross-environment isolation required in a new multi-account design.

Scope reads, inserts, updates and deletes by owner and business parent. A unique serial constraint belongs in its actual domain scope; a global uniqueness constraint may reject legitimate records in another account/load. Freeze the database/owner handle for started transactions so an account switch cannot redirect writes.

For a migration, preserve IDs, links, serials, photos and pending status. Keep versioned schema changes under one connection owner. Use the transaction provided by the database upgrade callback as appropriate; do not swallow failures and advance the schema version. Test fresh creation and upgrades from relevant supported old versions, including duplicate and partial/corrupt data according to the target’s policy.

Bottling deliberately retains its old shared database unchanged and excludes it from submission until ownership is confirmed. Do not automatically “recover” those rows into the next account. Pending’s migration files illustrate focused sales/exchange schemas and scoped uniqueness.

## Recoverable submission lifecycle

Model the actual workflow; a useful shape is draft → ready → submitting → confirmed, with failed/unknown outcomes retaining recovery data. Do not advertise offline sync if the implementation only caches reads or logs failed remote updates.

- Persist a local draft identity before attaching child scans/photos. Once creation returns a server ID, persist that link before navigation or other preference writes.
- Freeze the payload and owner/record identity at action entry. Guard duplicate submission in both view and action layer. Resolve pending scan writes before taking the final draft snapshot.
- Revalidate the saved snapshot, not just newly captured values. Refresh current server constraints where the workflow requires it.
- Do not clear local state merely because a request was sent. Retain an unknown-outcome reference on timeout; consult status or supported idempotency before repeating creation.
- For multiple server steps, persist enough progress to reconcile partial success. Cleanup must target the original draft, never a newer draft created while the request was in flight.
- After logout, clear active in-memory selections and protected routes. Retain account-owned drafts when that is the product policy; restore only for the same owner/environment.

Fit Prep’s inspected plan provider writes locally and attempts remote updates; some errors are logged without a durable outbox. If reliable offline mutation sync is requested, explicitly design pending operations, conflict handling and retry ownership rather than calling this existing behavior fully synchronized.

## Barcode/QR scanning

Keep capture, domain validation, persistence and user feedback distinct. Normalize only transformations allowed by the domain; preserve leading zeroes and exact serial semantics. Never weaken validation to accommodate a scanner plugin change.

Bottling-specific examples: empty cylinders match N/R plus the supported digit counts; deposit cylinders use GR plus supported digits; capacity/manufacturer/material parsing depends on serial format. Receipt reference, product membership and quantity limits are workflow rules. Read the actual `cylinder_serial.dart`, `receipt_reference.dart` and `submission_validator.dart`; do not transfer those rules to tickets or NFC cards.

Serialize valid captures so distinct fast scans are retained and duplicate callbacks cannot both validate against stale counts. Maintain an efficient in-memory set/count for feedback, backed by database constraints; final submission still reads and validates the complete snapshot.

When save/edit/preview/submit begins, mark busy and increment an operation revision. Drop queued callbacks with an older revision. Await already-started writes before deletion/submission. Reject callbacks when the route is covered, disposed or the account/record changed. Bottling’s `DraftOperationState` demonstrates this coordination; it is stronger than a timer debounce alone.

Only play success sound/vibration after accepting the scan at the intended stage. Feedback completion must not trigger a late persistence write. Handle plugin denial, pause/resume and camera-controller release explicitly. For performance tests, verify correctness under bursts and avoid flaky elapsed-time thresholds.

## Photos and uploads

Persist local file references tied to owner/draft; do not store transient camera buffers as a durable path. Treat compression as a separate step with failure handling and preserve readable quality for the workflow. Keep cloud upload auth/config on the appropriate backend path; do not transplant AWS keys or upload policies from another product.

Track uploaded result versus pending image so retry does not upload/create the same business entity blindly. Check the captured session/record before associating a returned URL. Redact signed URLs and image/customer data from logs. Clean up only files whose lifecycle ended; failed uploads and abandoned routes should not erase recoverable drafts accidentally.

## NFC

Power Card declares both `nfc_manager` and `flutter_nfc_kit`; identify which API the target flow actually uses before editing. Avoid adding another NFC package. Define tag parsing, supported types, session start/stop, timeout, cancellation and malformed-tag handling. A tag identifier is input, not sufficient authorization; preserve the server/PIN/allocation checks defined by the product. Mock tag reads for logic tests and use supported devices for native read-session tests. iOS entitlements and usage descriptions must match the feature.

## Reminders and notifications

Fit Prep coordinates plans, local reminder settings and a notification service. Keep timezone initialization and plugin setup in that service; request permissions contextually. Use stable per-plan notification IDs so edits cancel/reschedule the intended reminders and delete/logout applies the established retention policy.

Test time boundary calculations with an injectable clock and explicit timezone where feasible. Consider midnight, daylight-saving transitions for supported regions, app resume and permission denial. Do not copy the six-hour checklist-reset rule into another product without its domain requirement. Avoid scheduling twice from overlapping resume and refresh work.

## Focused verification examples

Choose cases matching the change: save then restart; switch A→B→A; same user on different API; legacy unowned data retained; migration rollback; same serial in valid separate scopes; double scan; scan paused behind a dialog; save while persistence is in flight; session switch after await; upload partial success; denied permission; notification edit/cancel.

Evidence: Bottling `ACCOUNT_DRAFTS.md`, account/draft/lifecycle/database tests; Pending `new_sale_draft_store.dart`, `sale_submission_context.dart`, upload and migration tests; Fit Prep plan/model/notification code. These are local source observations, not a claim that all reference apps pass every proposed case.
