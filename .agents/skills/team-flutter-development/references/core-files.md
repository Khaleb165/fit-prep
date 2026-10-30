# Common core files and starter contracts

Use these responsibilities when starting an app or filling a missing capability. They are not a requirement to create every file for every task.

| File/responsibility | Contract |
| --- | --- |
| `main.dart`, optional `main_dev.dart` | Choose environment, initialize Flutter binding and required services, then run the shared app |
| `app.dart` | Compose Provider, MaterialApp, theme and auth/feature gate; share this root between flavor entrypoints |
| `core/config/app_config.dart` | Immutable non-secret environment settings; reject a missing/invalid base URL before making requests |
| `core/theme/app_colors.dart`, `app_theme.dart` | Semantic colors and component styles; use the target app palette/font/Material version |
| `core/constants/size_config.dart` | Existing `ScreenSize` compatibility helper; initialize under MediaQuery before proportional helpers |
| `core/widgets/custom_button.dart` | Consistent action styling, true disabled state and progress feedback |
| `core/widgets/custom_textfield.dart` | Label, controller, keyboard, formatter and validation supplied explicitly; view owns controller disposal |
| `core/widgets/app_safe_area.dart` | Optional single app-level bottom inset policy, matching the target navigation shell |
| `core/utils/keyboard.dart`, alert helper | Small UI helpers; a snackbar helper does not belong in the HTTP client |
| `core/services/notification_service.dart` | Only for notifications: initialize plugin/timezone, request contextual permission, schedule/cancel by stable identity |
| `data/remote/network/dio_client.dart` | One configured transport per intended API/environment, with test injection and a consistent return shape |
| `dio_exceptions.dart` or `api_failure.dart` | Translate transport/contract failures into safe typed errors; preserve diagnosability without exposing payloads |
| `interceptor/token_interceptor.dart` | Contract-specific auth attach/refresh/retry; explicit public-request handling and session checks |
| `interceptor/safe_logging_interceptor.dart` | Debug metadata only; no token, body, raw URL or sensitive error text |
| `data/local/security/credential_store.dart` | Platform-backed secure credentials; migration verifies durable storage before deleting old copies |
| `data/local/offline/prefs_manager.dart` | Small non-sensitive preferences; do not use a boolean login flag as proof of server authorization |
| Hive storage wrapper | Local objects/settings with explicit initialization and format versioning |
| SQLite database/migrations/repositories | Relational scans/drafts, transactions, ownership, schema upgrades and query isolation |
| session gate / `AuthProvider` | Restoring, authenticated and signed-out states; clear protected navigation/memory when session changes |

## Bootstrap ordering

Start with `WidgetsFlutterBinding.ensureInitialized()`. Load and validate environment configuration before constructing clients that capture it. Open storage and initialize credential/session state before protected requests. Initialize required platform services before their use. Apply orientation only if the product requires it, then run the shared app root. Ask for optional device permissions in the relevant user flow rather than repeating them in every entrypoint.

Both Newgas apps have dev/prod entrypoints. Bottling shares `app.dart`; Pending duplicates its root and calls device-info initialization twice. Prefer the shared root and one initialization for new code. Do not copy duplicate boot work. A public `.env` config bundled as a Flutter asset is extractable; it is not a secret store. Supply only non-secret client configuration there.

## Reusable source assets

The [core-template directory](../assets/core-template/) contains six independently reusable Dart files:

- `app_config.dart`: typed environment configuration with fail-fast URL validation. Development HTTP requires explicit local-development opt-in.
- `app_failure.dart`: a small, user-safe failure type.
- `session_identity.dart`: immutable owner + environment + revision identity. A session manager must increment revision at login/logout/account changes.
- `load_controller.dart`: injectable latest-read-wins ChangeNotifier. Preserves data on refresh failure; handles reset/dispose and stale errors. For reads only.
- `app_button.dart`: themed primary action that is disabled while busy and retains a useful semantics label.
- `app_theme.dart`: configurable semantic Material theme. Supply the actual app’s colors, font and Material version; the example does not prescribe a brand.

The assets use Flutter only, with no package-name placeholders, secret values or fixed dependency versions. Copy only needed files into the target’s equivalent directories and adapt names/imports to existing types. They do not wire an application, implement Dio refresh or supply persistent storage. Use existing target implementations where they satisfy the contract.

They are checked with Flutter 3.41.9 / Dart 3.11.5 in an isolated harness. Recheck against the target SDK. Cawil’s declared SDK constraint is older than several current source APIs; do not copy that constraint into a new app or silently upgrade it in a small feature task.
