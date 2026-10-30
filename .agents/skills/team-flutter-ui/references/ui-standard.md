# Theme and component contracts

## Observed visual profiles

| App | Source | Preserve |
| --- | --- | --- |
| Cawil | `lib/core/constants/colors.dart`, `lib/view/widgets/` | Lavender background `#EDE7F6`, purple accents, navy `#13294B`, green `#69F0AE`; rounded controls; no custom font declared in inspected pubspec |
| Fit Prep | `lib/core/theme/app_colors.dart`, `app_theme.dart` | Material 3; Poppins; blue `#1E6FD9` to teal `#2FB7A8`, green action `#34C759`, background `#F4F6F8`; cards radius 16, inputs 12, buttons 14 |
| Newgas Pending | `lib/core/constants/colors.dart`, `main.dart`, `core/widgets/app_safe_area.dart` | Material 2; PFBeauSansPro; red `#C11825`; centralized bottom inset treatment |
| Newgas Bottling | `lib/constants/constants.dart`, `app.dart` | Material 2; PFBeauSansPro; existing Newgas palette, app bars and operational card layout |
| Power Card | `lib/core/constants/colors.dart`, `core/widgets/` | Material 2; Manrope; warm `#FFFFFEFA`, charcoal `#242424`, red/yellow gradient edges; product colors are domain tokens |

For a new app, take the *organization* of Fit Prep’s theme, then supply the chosen product branding. Do not copy another app’s paid/proprietary font or images. Register assets and real font weights in pubspec; fallback/synthetic weights should not masquerade as bundled assets. Dark mode is optional product scope: implement and test it when requested, not by merely toggling brightness against light-only constants.

## Shared files

- `AppColors`: immutable semantic roles (`primary`, `background`, `surface`, `textPrimary`, `textSecondary`, `border`, `success`, `error`) and separately named brand gradients/product colors. Keep the existing names in an established app unless migration is part of the task.
- `buildAppTheme`: ColorScheme, text, scaffold, app bar, inputs, buttons, cards, dividers and feedback styles. New generic widgets should consume Theme rather than hardcoding a brand.
- Shared button: explicit text, nullable callback, busy flag; when busy, set the callback to null and show progress with a meaningful semantic label. Keep a usable target size and allow text growth.
- Shared form field: explicit label, keyboard/action, controller, validators, formatting, obscure state and enabled state. Use `TextFormField` when Form validation is needed. Do not infer business rules from the label text.
- Shared app bar/card/bottom sheet: reuse established spacing and title hierarchy. Keep feature-specific data fetching outside the component.
- Feedback helper: show short actionable messages, once. Do not display raw Dio exceptions, credentials or backend response bodies.

## Responsive sizing and insets

The legacy `ScreenSize` helpers use a 360×800 design reference. Call `ScreenSize().init(context)` beneath MaterialApp/MediaQuery before using `getProportionateScreenHeight/Width`. Refresh those values when constraints/orientation change. Widget tests that use these helpers need the same initialization. Avoid reading static sizes in global initializers or provider constructors.

For new layouts, prefer `LayoutBuilder`, local constraints, Flexible/Expanded and scrollable content. Keep typography responsive to the system text scale instead of scaling every font by screen height. Use a documented spacing rhythm matching adjacent screens; do not claim a fixed global 8-point grid exists in all references.

Inspect who owns safe-area padding. Pending’s `AppSafeArea` wraps MaterialApp’s child with `SafeArea(top: false)`; adding another bottom inset to every screen can double the gap. App bars generally handle the status bar. Test modal bottom sheets separately, since their keyboard and inset behavior differs from a route body. Make keyboard-covered actions reachable with scrolling and viewInsets-aware layout.

## Navigation and state

Follow the current Navigator/helper convention. Use a typed navigation result when a parent must refresh after an edit. Keep session-level navigation in an auth gate; session expiry must remove protected routes and dialogs, not just replace the visible home widget. Do not treat a cached login boolean as a completed server-auth check.

Use `context.read` for user actions and `Consumer`/`select` to rebuild the dependent area. Avoid issuing network calls in `build`, or recreating a FutureBuilder future on every rebuild without intentional reload semantics. Retain form input on retry, and ensure destructive confirmations refer to the selected record captured by the action.

## UI acceptance

For the changed screen, exercise narrow portrait layout, larger text, keyboard open, empty/long content, loading/error/retry and a fast repeated tap. Check focus, field labels, non-color error indicators and screen-reader meaning for icon-only controls. Test system navigation/gesture bottom clearance for fixed footers. If the flow uses camera, NFC or permissions, test denied/cancelled states as well as success. Use the target device/emulator when available; report any untested native cases.

Evidence: Fit Prep theme files; Cawil shared widgets and size helper; Pending `AppSafeArea`; Power Card button/text-field implementation and `test/refuel_request_sheet_test.dart`. These establish conventions, not proof that every existing component already meets the recommended contract.
