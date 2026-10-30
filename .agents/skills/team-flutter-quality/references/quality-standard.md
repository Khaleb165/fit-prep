# Verification and delivery

## Select tests by behavior

| Change | Valuable checks | Reference examples |
| --- | --- | --- |
| Model/API payload | Required/optional fields, null versus omission, number/string IDs, malformed response, local/API conversion | Fit Prep model tests; Power Card `fuel_log_payload_test.dart` |
| Provider reads/pagination | Latest request wins, old failure ignored, busy restored, dispose, retry offset, dedupe | Power Card `sales_pagination_test.dart`; Pending sale-details tests |
| Auth/refresh | One refresh, one retry, public request, cancellation, logout race, malformed credentials, transient failure | Pending token/credential tests; Bottling auth/session-navigation tests |
| Draft/storage | Restart, owner/environment isolation, scoped deletion, migration preservation and rollback | Bottling account/database/draft tests; Pending migration/draft tests |
| Screen/form/action | Validation, busy disables action, useful error/retry, keyboard and text scale | Power Card refuel sheet tests; Pending submission/scan-save guards |
| Scanner/device | Burst uniqueness, queued operation invalidation, dispose/cancel, permission denial | Bottling async/scanner/submission tests |
| Build/platform | Correct app identity, flavor/entrypoint, permissions, assets, signing and installation upgrade | Bottling release-signing guide; target app CI |

Use `Completer` to control response order rather than sleeping. Test effects and invariants, not private implementation names. Database tests should use temporary databases/FFI where supported; widget tests use fakes for channels and initialize legacy size helpers under MediaQuery. Do not create tests solely to assert fixed copy or trivial styling when visual review is sufficient.

## Commands

Run from the actual target repository. These are templates; replace paths and choose applicable commands, not all commands indiscriminately:

```sh
flutter --version
dart format path/to/changed.dart
flutter analyze
flutter test test/path/to/relevant_test.dart
git diff --check
```

Use `--no-pub` only when the lockfile and generated package configuration are already valid. When dependencies change, use the repository’s dependency resolution workflow and review lockfile changes. Respect existing lint severity; do not add ignores simply to hide new warnings.

Shared state/auth/storage changes usually justify the broader suite. A pure documentation change does not require rebuilding mobile binaries. If tests fail before the change, record the baseline and isolate new failures. Never claim unrun tests passed.

## Environments and native identity

Newgas has `dev` and `prod` Android flavors with separate `main_dev.dart` and `main.dart`. Confirm actual productFlavors and applicationIdSuffix configuration before using:

```sh
flutter build apk --debug --flavor dev --target lib/main_dev.dart
flutter build appbundle --release --flavor prod --target lib/main.dart
```

For an app without configured flavors, omit `--flavor`; a Dart entrypoint alone does not create a native variant. Confirm selected environment key, package name, app ID/bundle ID and API environment agree. Some Pending files coexist in both Groovy and Kotlin Gradle forms; determine what the build uses before editing them.

Do not copy another app’s exact SDK/NDK/Gradle versions. Respect the supported target toolchain and plugin constraints; inspect installed versions when changing APIs. Cawil’s inspected SDK declaration and newer source APIs require a separate compatibility check. Check asset/font declarations and actual files. Android manifest permissions and iOS Info.plist/entitlements should reflect only the feature being shipped.

## Release preparation

- Preserve an existing distributed app’s native identity and signing continuity. Debug signing in some reference apps is a legacy observation, not a release standard.
- Use the existing release/upload key or managed signing arrangement. Missing key access is a blocker to a verified signed release, not permission to generate a replacement.
- Keep key files, properties and CI credentials out of the shareable skill pack and source control. Never print secret values or pass them through visible shell tracing.
- Inspect the project’s version/bump process before changing build numbers. Do not copy Power Card’s in-progress automation into all apps; check its current config, workflows and lane side effects first.
- A successful Android release build proves compilation/signing execution, not that it targets the intended store listing. Verify output application ID, version, flavor and certificate against the intended distribution configuration.
- Follow the target’s established certificate verification tools. Bottling documents `apksigner verify --verbose --print-certs` for APKs and `jarsigner -verify` plus `keytool -printcert -jarfile` for bundles. Compare with the known intended certificate; do not treat a random valid signature as correct.
- iOS archive/signing/device validation requires a supported macOS/Xcode environment. Linux analysis or Android builds do not validate iOS native behavior.
- Install/update on the intended test device when authorized and available. Check existing data migration, login/session, permissions and critical offline recovery after upgrade. Building is distinct from distributing.

## Handoff evidence

Summarize changed behavior, commands/results, artifact path when built, environment/flavor and any limitation. State if no device run, iOS archive, store upload or backend contract test occurred when that affects confidence. Do not attach a release-ready label to an unsigned or unverified artifact.
