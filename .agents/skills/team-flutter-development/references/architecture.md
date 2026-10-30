# Structure and feature implementation

## Canonical layout for new apps

This is a synthesis of the references, not a claim that all five use identical folders. Create files only when their responsibility exists.

```text
lib/
  main.dart                         production/default entrypoint
  main_dev.dart                     only if a dev environment exists
  app.dart                          shared root, providers, theme, session gate
  core/
    config/                         AppConfig; flavor/environment selection
    constants/                      shared domain-neutral constants
    theme/                          AppColors, buildAppTheme, design tokens
    services/                       platform services, e.g. notifications
    utils/                          small named pure helpers
    widgets/                        shared button, form field, app bar, safe area
  data/
    remote/
      network/                      DioClient, DioExceptions, interceptors
      api_services/                 feature API adapters
    local/
      security/                     credential storage
      offline/                      preferences, Hive/drafts, SQLite repositories
        database_operations/
          core/                     connection, schema version, migrations
          <feature>/                schema and focused repositories
  model/<feature>/                  domain/request/response mapping
  view/
    features/<feature>/             screens and feature-only components
    shared/                         cross-feature flows too specific for core
  view_model/features/<feature>/    ChangeNotifier state and actions
test/                               mirrors the changed layer/feature
assets/                             declared assets; font licensing separate
```

Small apps may use flat `model/`, `view/` and `view_model/` directories. Do not add empty feature subdirectories or SQLite to an app that needs only preferences. Existing `models/`, `screens/`, `provider/`, `data/resources/` or `data/offline/` are valid compatibility layouts; use the mapping in project profiles.

## Dependency direction

`view → view_model → service/repository → client/storage` with typed models crossing the boundaries. `core` holds shared, low-level pieces. API clients and models should not import screens. Views may read Provider state and call actions; they should not encode endpoint payloads or SQL. Platform services expose device operations without owning a screen’s `BuildContext`.

Many reference providers still combine HTTP, state and UI feedback. Split only the touched responsibility when doing so improves the task; avoid a wholesale clean-architecture migration. Treat globals such as selected sale/customer IDs as legacy integration points. Capture identity before async work instead of reading mutable globals again halfway through submission.

## A feature slice

For a new list/detail feature:

1. Inspect an adjacent feature and its API contract. Identify entry route, auth requirement, pagination style, identity type and local storage needs.
2. Add request/response mapping. Required transaction IDs fail validation when missing; optional display fields may have documented defaults. Preserve numeric/string ID types expected by the backend. Separate `toApiJson` from local `toMap` where formats differ, as in Fit Prep.
3. Add a focused API adapter returning typed models. Make Dio/storage injectable through constructors. Do not leak `Response<dynamic>` into the screen.
4. Add feature state with private fields, getters and immutable collection views. Use independent busy flags for independent actions. Capture a request generation when newer reads should win; suppress old success and old failure results.
5. Compose the screen from existing shared controls. Register the provider at the narrowest scope that owns its lifetime; use app scope only for shared/session state. Use `create` for a new notifier and `.value` for an instance owned elsewhere.
6. Wire navigation and refresh-on-return explicitly. Initialize once from the appropriate lifecycle; do not issue a request on every `build`. Use `context.read` for commands, `watch`/`Consumer` for rendering, and `select` for smaller dependent rebuilds.
7. Verify the behavior most likely to break: mapping, stale response, duplicate action, error recovery and relevant layout.

## Async state contracts

- `try/finally` restores loading for the same operation; an older request’s `finally` must not reset a newer request’s busy state.
- Check both widget `mounted` and operation/session identity where needed. `mounted` alone cannot detect a switch to another user or record.
- Separate latest-read-wins behavior from mutation ordering. Do not use the read template to cancel or conceal a server write.
- After disposal, stop publishing and release controllers, observers and subscriptions. Choose cancellation when a plugin supports it; otherwise ignore stale completions.
- Keep one error ownership path: a provider exposes a user-safe failure, or an action throws a typed failure handled by the view. Avoid duplicate snackbars and swallowed failures that imply success.
- In pagination, deduplicate display items by stable ID but advance offset by server rows returned, not unique items displayed. On failure retain prior data and retry the same cursor/offset. A refresh invalidates in-flight old pages. Power Card tests demonstrate these cases.

For mutations, freeze the payload and selected account/record, serialize conflicting edits, preserve local recovery state on ambiguous network outcomes, and only signal success after the required server steps complete.
