# Network and authentication standard

## Transport and mapping

Keep `DioClient`, exceptions and interceptors under the current network directory. Cawil uses `data/remote/`; Fit Prep, Pending and Power Card use `data/remote/network/`; Bottling uses `network/`. Read actual signatures: some GET wrappers return `Response`, while mutation wrappers return `response.data`. New adapters normalize once and return typed models; do not spread `response is Response` checks through screens.

Initialize configuration before constructing clients. Validate the selected URL; use explicit timeouts and content types appropriate to the endpoint. Keep flavor selection, request options, authorization and API keys centralized. Do not copy environment values from another app. Preserve query parameters, response type, headers, cancellation, encoders, timeout and progress behavior when wrapping or retrying.

Model required identifiers, required nested data and transaction amounts explicitly. Validate finite values and business bounds; do not substitute zero or empty IDs to make a financial payload parse. Keep display defaults separate from transaction validity. Preserve optional-field omission versus JSON null according to the API. Map dates/timezones and currency units deliberately; do not infer pesewas/cents from a display string.

Examples: Cawil’s `PaymentMethods` maps initiation/verification and uses byte response type for PDFs. Fit Prep separates `WorkoutPlan.toMap` from `toApiJson`. Power Card’s fuel-log tests require selected resource precedence and omission of absent `resource_id`. These are individual contracts, not shared endpoint names.

## Authentication contracts differ

| Family | Observed contract | Implementation implication |
| --- | --- | --- |
| Cawil | `/auth/refresh`, refresh-token body, access and refresh tokens; `requiresAuth: false` public requests | Keep refresh outside protected interception; persist complete valid token pairs |
| Fit Prep | Dedicated refresh flow and skip-auth/skip-refresh extras | Inspect its exact service and response fields; do not assume Cawil names |
| Newgas Pending | Form-encoded `token` login/reauthentication with stored username/password; API-specific credential error | Preserve only where this backend requires it; use secure storage and session checks |
| Newgas Bottling | Session-bound request/refresh logic, auth teardown and account-owned drafts | Inspect current interceptor; distinguish transient refresh failure from rejected credentials |
| Power Card | Its own auth provider, token interceptor and initialization gate | Read current code/tests; source worktree was in progress when the pack was authored |

For a new backend prefer a supported refresh-token flow over password persistence. Do not invent a refresh endpoint or change a server protocol unilaterally.

## Refresh invariants

Apply these to the backend-supported refresh mechanism:

1. Mark public/token requests explicitly; remove stale authorization headers case-insensitively. Never recursively refresh a refresh request.
2. Capture account, environment and session revision on the original protected request. Reject stale work before attaching a later user’s token and before publishing responses.
3. Share one in-flight refresh per active session. A delayed 401 for an older token may use an already refreshed token, but only after confirming the same session.
4. Validate the refresh response before persistence. Recheck the captured session before committing new credentials; an old refresh cannot revive a logged-out user.
5. Permit at most one auth retry per request. Clone replayable bodies where required and preserve all request options. Do not retry a consumed stream. Recheck cancellation and identity while waiting and before dispatch.
6. Complete each request handler once with its own result/error. A failed shared refresh must not leave waiters hanging. Test a second 401 after retry to prove termination.
7. Rejected refresh credentials or terminal invalid auth trigger the app’s session-expiry path. A network timeout/5xx does not by itself prove credentials are invalid; preserve recoverability. An ordinary 403 resource denial should not log the user out.

Newgas Pending’s `lib/data/remote/network/interceptor/token_interceptor.dart` and tests show shared refresh, request copying and cancellation. Bottling’s `ACCOUNT_DRAFTS.md` specifies session-expiry and transient-failure semantics. Do not copy Cawil/Fit Prep’s older verbose token logging or unbounded queue patterns.

## Credentials, environment and logs

- For new credentials, use the platform secure-store wrapper. Preferences/Hive are for non-secret settings and explicitly designed local data, not a new plaintext password store.
- A secure migration reads old values, writes the complete new record, verifies it, and only then removes the old copy. On failure report initialization failure rather than silently logging in without durable credentials. Logout must not reimport a stale preference backup.
- Increment session revision on relevant identity transitions. Clear protected in-memory data and route stacks. Preserve or remove drafts according to their explicit ownership/retention policy; logout is not blanket permission to erase work.
- Bundled `.env` files are readable client assets. New server secrets, AWS credentials, signing keys or privileged API keys belong in a server/CI secret system. Existing client-key use needs contract review, not a fabricated secure-storage fix that leaves the key extractable from the bundle.
- Debug builds also handle real data. Log method allowlist, status and error category; omit tokens, passwords, bodies, raw URLs/query strings, user identifiers, presigned links and raw exception strings. `kDebugMode` alone does not redact anything.
- Keep original causes for controlled diagnostics where useful, without interpolating them into user messages or unrestricted logs. Use typed failures with actionable public text.

## Mutation completion

Capture immutable submission data and record/account identity. Guard action entry, not just button rendering. Once a server write is sent, local cancellation cannot undo it. For unknown outcomes, retain the draft/reference and reconcile server status before repeating a creation/payment operation. Use an idempotency key only if supported by the backend.

Cawil payment success must come from verification, not browser return alone. A multi-step Newgas sale plus photo update can partially succeed; record progress and retry the remaining supported step without creating another sale. Avoid presenting “complete” before all required steps succeed.

Minimum relevant tests: public request has no stale header; concurrent 401s cause one refresh; terminal retry stops; logout during refresh does not restore tokens; cancelled work does not replay; malformed token response fails; transport failure preserves a recoverable session; payload fields/types and byte downloads remain correct. Select the cases touched by the task rather than running a universal security audit.
