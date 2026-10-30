# Plans: local reads, durable edits, daily completion

The Plans tab opens from its Hive snapshot immediately. Refresh does not block
navigation. A single sync runs per session; tab/resume refreshes use a two-minute
freshness window. Pull-to-refresh forces a sync. While the app is active, retries
back off from 30 seconds to five minutes after failures. There is no promise of
OS background execution while the app is closed.

Edits and deletion tombstones are saved together with the visible plans in one
Hive value before syncing. Edits to the same plan coalesce. Pending payloads keep
their original completion date and server revision. Successful acknowledgements
remove only the version sent; edits made during a request remain pending.
Refreshing never replaces pending work. A 409 keeps the local version and offers
Review → Use server version / Keep my changes. Deletion retries are idempotent.

New plan creation still requires the backend and is not automatically retried.
Offline creation needs a separate client-ID/idempotency contract before it can
be queued safely.

Cache keys include API environment and server user ID. Logout hides the cache
and invalidates pending requests, but retains that account's unsynced changes
for its next login. Unowned legacy `workout_plans` data is preserved on disk and
is not assigned to a signed-in account. The first successful refresh populates
the new account-scoped cache.

## Calendar-day completion

The checklist contents remain; only checkmarks reset at midnight in the account's
saved timezone. Startup, resume, tab entry, editing and a foreground midnight
timer all enforce this rule. The backend applies the same rule on reads and
writes, independently of packing/reminder time. Timezone is saved from the auth
profile; existing sessions fetch `/auth/me` if needed. New registrations send the
device timezone. Unknown zones fall back to UTC on both ends.

`completion_date` is the calendar date of the submitted checks. An old-day update
can change plan details but cannot overwrite today's checkmarks. On the server,
the existing `last_checklist_reset_key` column stores that date; the old response
field remains a compatibility alias. Read-time projection requires no database
write or cron job. Every accepted edit increments `revision`; PATCH supplies
`expected_revision`, atomically checked before replacing any items.

## Deployment and verification

Deploy the backend before the updated app. Apply the additive migration in
`fit_prep_backend/database/schema.sql` (or use the existing
`DATABASE_AUTO_MIGRATE=true` deployment setting) to add `plans.revision` before
serving requests. Existing clients can omit the new date/revision fields for
compatibility, but do not gain offline conflict protection until upgraded.

Run `flutter analyze` and `flutter test` here, and `dart analyze` / `dart test`
in the backend. Its PostgreSQL regression test is opt-in using
`PLAN_TEST_DATABASE_URL` pointed at a disposable database. The test applies the
schema and inserts/removes its own user/plan fixture; never point it at production.

The regression coverage includes slow/offline fetches, storage reopen, account
switches, late reads/writes, conflicts, lost responses, midnight/timezone/DST
boundaries, token refresh contention and immediate Plans tab navigation.
