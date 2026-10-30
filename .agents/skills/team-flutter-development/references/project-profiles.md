# Reference project profiles

Snapshot: 2026-10-22, local working trees. Paths below are relative to the named project; the pack does not rely on an author's home directory. Only the relevant files and tests were inspected, not a full audit or full test run of these apps.

## Mapping

| Project | Model | UI | State | API/storage | Theme |
| --- | --- | --- | --- | --- | --- |
| cawil | `lib/model/` | `lib/view/screens/`, `view/widgets/` | `lib/view_model/` | `data/resources/`, `data/remote/`, `data/offline/hive_storage.dart` | `core/constants/colors.dart`; widget-level styling |
| fit_prep | `lib/model/` | `lib/view/`, `core/widgets/` | `lib/view_model/` | `core/services/remote_*`, `data/remote/network/`, `data/offline/hive.dart` | `core/theme/`; Poppins, Material 3 |
| newgas_pending_loads | `lib/model/` | `lib/view/features/`, `view/shared/` | `view_model/`, `view_model/features/sales/` | `data/remote/api_services/`, `data/local/offline/`, `data/local/security/` | `core/constants/colors.dart`; PFBeauSansPro, Material 2 |
| newgas_bottling_loads | `lib/models/` | `lib/screens/` | `lib/provider/` | `cylinder_api/`, `network/`, `database_operations/`, `utils/prefs_manager.dart` | `constants/constants.dart`; PFBeauSansPro, Material 2 |
| power_card_app | `lib/models/` | `lib/view/home_screen/`, `core/widgets/` | `lib/view_model/` | `data/remote/network/`, `data/offline/prefs_manager.dart` | `core/constants/colors.dart`; Manrope, Material 2 |

All five declare Provider and Dio. Hive is present in Cawil and Fit Prep; SQLite and preferences are used by Newgas; Power Card declares SQLite but its inspected preference/auth flow does not establish a full offline workflow. Do not infer feature usage from a dependency alone.

## Evidence and how to apply it

### Cawil — HEAD `91fabb0`, clean at inspection

- `lib/main.dart`: binding → dotenv → Hive → Dio → MultiProvider; async saved-session gate.
- `lib/data/resources/payment_methods.dart`: typed payment initiation and verification results plus authenticated ticket PDF bytes.
- `lib/view_model/payment_data.dart`: payment state is distinct from bus selection.
- `lib/core/constants/colors.dart`: lavender `#EDE7F6`, purple shades, navy `#13294B`, green accent `#69F0AE`; no custom font declared in inspected pubspec.
- `lib/core/constants/size_config.dart`: proportional helpers use 360×800 reference dimensions and require `ScreenSize().init(context)`.
- Cautions: legacy SDK `>=2.18.4 <3.0.0`, token/body debug prints, Hive credentials, inconsistent Dart naming and release debug signing are observations, not recommended defaults.

### Fit Prep — HEAD `c3869d2`, clean at inspection

- `lib/core/theme/app_theme.dart`, `app_colors.dart`: centralized semantic Material 3 theme; blue/teal gradients, green actions, neutral surfaces.
- `lib/core/services/auth_service.dart`, `lib/view_model/auth_provider.dart`, `test/view_model/auth_provider_test.dart`: injectable auth boundary.
- `lib/model/workout_plan.dart`: local and API formats differ; reminders and checklist reset metadata require careful mapping.
- `lib/view_model/plan_provider.dart`: local persistence, remote sync and notification coordination. Failed remote updates are sometimes logged without durable retry; this is not a guaranteed outbox design.
- `test/model/workout_plan_test.dart`, `test/model/preset_data_test.dart`: model-conversion examples.
- Cautions: credential logging and simplistic refresh/storage behavior require adaptation; local fallback must not silently replace an explicitly empty server collection.

### Newgas Pending — HEAD `c949219`, clean at inspection

- Dart package: `newgas_scan_app`; do not derive imports from the directory name.
- `lib/data/remote/network/interceptor/token_interceptor.dart`: shared refresh future, one retry, session guards, multipart cloning, cancellation and request-option preservation.
- `lib/data/remote/network/interceptor/safe_logging_interceptor.dart`: HTTP metadata without payload/URL leakage.
- `lib/data/local/security/credential_store.dart`: secure migration verifies the saved record before removing preference credentials.
- `lib/data/remote/api_services/sale_submission_context.dart`: captures selected sale plus account/session identity.
- `lib/data/local/offline/new_sale_draft_store.dart`: durable local ID links draft, scans and photos; stores returned server ID before proceeding.
- `lib/data/local/offline/database_operations/`: core migration owner plus sales/exchange repositories.
- `lib/core/widgets/app_safe_area.dart`: central bottom system-navigation inset handling.
- Tests in `test/data/remote/`, `test/data/local/`, `test/view_model/` and `test/view/` exercise refresh, migration, draft and submission races.
- Cautions: password-based reauthentication reflects this API; it is not a reason to persist passwords in new apps. Inspect which of the coexisting Gradle/Groovy/Kotlin files the build actually uses. Debug release signing and duplicated startup remain legacy observations.

### Newgas Bottling — HEAD `77b5c19`, working tree modified

- Inspected worktree includes pending changes to manifest, Dio client, pubspec, auth tests and Android XML resources. The profile describes local files, not only HEAD.
- `lib/app.dart`: shared app root and auth-driven navigator/provider teardown.
- `lib/utils/account_session.dart`, `ACCOUNT_DRAFTS.md`: drafts isolated by normalized API + exact username with a session revision. Legacy unowned DB is retained without assigning it to the next user.
- `lib/utils/draft_operation_state.dart`: serialized scan callbacks; operation revision invalidates stale callbacks; save/submit waits for started scan persistence.
- `lib/utils/cylinder_serial.dart`, `submission_validator.dart`, `receipt_reference.dart`: shared validation for scanner and final payload, scoped to cylinder workflows.
- `test/account_drafts_test.dart`, `test/async_lifecycle_test.dart`, `test/draft_operations_test.dart`, `test/submission_validator_test.dart`: recovery and concurrency examples.
- `RELEASE_SIGNING.md`: production flavor and dedicated signing. Do not copy app ID or keys to another product.

### Power Card — HEAD `bdf709a`, working tree modified

- API, auth, gate, model, pubspec, native signing and release automation work was uncommitted at inspection. Treat its current release pipeline as app-specific work in progress.
- `lib/core/widgets/custom_button.dart`, `custom_textfield.dart`: branded shared components; charcoal action, warm background, multicolor border and Manrope typography.
- `lib/core/utils/app_gate.dart`: session initialization gate and per-session resource fetch.
- `test/sales_pagination_test.dart`: deterministic completers, deduplication, retry offset, stale page rejection and footer loading behavior.
- `test/fuel_log_payload_test.dart`: selected-resource versus allocation fallback; omit absent optional payload fields.
- `release.config.json`, `ci/`, `.github/workflows/`, `fastlane/`: configuration-driven release work. Inspect actual triggers before executing automation.
- Cautions: the inspected button displays loading without disabling the action; the team template fixes this contract. A debug-only logger still needs redaction. Four-digit PIN/ten-digit phone behavior is a domain rule, not a universal text-field default.

## Synthesis decisions

Adopt the layered family, centralized shared controls, Provider test seams and focused repositories. Prefer Fit Prep’s explicit theme organization for new apps, Newgas’s tested session/async invariants for transactional work, and Power Card’s pagination tests for list behavior. Keep product palettes and domain validation separate. The canonical directory layout, generic templates and default secure-credential guidance are deliberate improvements, not claims of unanimous current implementation.
