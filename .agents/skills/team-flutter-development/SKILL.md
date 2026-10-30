---
name: team-flutter-development
description: Build or extend team Flutter apps using the cawil, fit_prep, Newgas and Power Card conventions for folder structure, core files, Provider state and feature boundaries.
---

# Team Flutter development

Use the five reference apps as an architectural family. Preserve the target app’s contract and naming; do not reorganize an existing app solely to match a new-app diagram.

## Start with the target

Read applicable `AGENTS.md`, `pubspec.yaml`, analysis options, startup files, one neighboring feature and its tests. Check the working tree before edits. Determine the real Dart package name from pubspec, not the folder name: `newgas_pending_loads` imports `package:newgas_scan_app/...`.

Use [project profiles](references/project-profiles.md) when the target is one of the reference apps or when selecting an example. Run `python3 <this-skill>/scripts/inspect_project.py <project-root>` if a quick, read-only inventory helps. The script is informational, not a conformance gate.

Use [architecture](references/architecture.md) for file placement, state ownership and a vertical feature slice. Use [core files](references/core-files.md) for app startup, shared files and reusable Dart templates. Load only the references needed for the task.

## Implementation rules

- Retain Flutter + Provider/ChangeNotifier + Dio unless the user or target repository chooses otherwise. Do not introduce Bloc, Riverpod, a service locator, code generation or a routing framework merely to implement a feature.
- Put rendering, controller ownership and navigation in views; observable feature state in view models; transport and persistence in services/repositories; contract conversion in models. Existing deviations do not justify spreading them into new code.
- Prefer an injected API/storage boundary over a new global singleton. Preserve existing public APIs while adding test seams. Add a repository abstraction only when it owns meaningful persistence or coordination.
- Keep feature-specific helpers with their feature. Move a widget or utility to `core/` when it has genuinely shared use; avoid growing a catch-all `utils.dart` or `DataProvider`.
- Model loading, empty, error, populated and submitting states deliberately. Keep successful data visible during refresh when appropriate. Protect against double submission, stale async completion and notifications after disposal.
- Read the target backend’s existing models, requests and tests before shaping payloads. Do not invent endpoints, token contracts, ID types or sync guarantees.
- Use `snake_case.dart`, `UpperCamelCase` types and `lowerCamelCase` members for new Dart code. Keep wire-format names in explicit mapping. Do not rename old files or fields outside the requested change.

## Related work

If installed, use `$team-flutter-ui` for screen/theme work, `$team-flutter-networking` for API/auth changes, `$team-flutter-offline-device` for durable or hardware workflows, and `$team-flutter-quality` for verification/release work. These are focused companion skills, not instructions to delegate to agents. If a companion is absent, inspect the corresponding target code and tests directly and follow the responsibilities above.

Finish with the changed behavior, relevant files, checks actually run and any unresolved integration limit. A feature is complete when its UI, state, data mapping and failure behavior agree; file creation alone is not completion.
