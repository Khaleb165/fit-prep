---
name: team-flutter-ui
description: Build Flutter screens, shared widgets and themes matching the team's Cawil, Fit Prep, Newgas or Power Card visual conventions. Use for forms, layout, navigation and UI state work.
---

# Team Flutter UI

Read the target theme/colors, registered fonts, size helper, app shell and a neighboring screen before editing. Match that app’s visual identity. The references do not define one universal color palette or Material version.

Use [theme and component contracts](references/ui-standard.md) for palettes, shared files, layout and UI acceptance checks.

## Screen workflow

1. Identify the screen’s owning provider, navigation entry, states and primary action. Reuse existing core controls and feature components before creating new ones.
2. Render loading, error, empty, populated and submitting states with an appropriate recovery action. A first load can use shimmer/spinner; a refresh should usually retain useful content.
3. Keep form controllers, focus nodes and navigation in the view. Dispose owned resources. Send validated values to a provider/service action, then check `mounted` and relevant session/record identity before UI side effects after awaits.
4. Disable the actual action callback during submission. A spinner alone does not prevent duplicate requests. Prevent duplicate invocation in the action layer too.
5. Use theme tokens and actual registered font weights. Keep brand gradients/product colors distinct from generic semantic colors. Do not change Material 2 to Material 3 as a side effect of adding a screen.
6. Check keyboard, large text, narrow layouts, bottom controls and modal behavior in the target shell. Use focused widget tests or visual checks appropriate to the change.

For new apps, prefer `core/theme/`, `core/widgets/`, `view/features/<feature>/` and Provider-driven state. In existing apps, retain `view/widgets/`, `screens/components/` or the established equivalent. Do not create a second generic button, text field or app bar with slightly different styling.

Keep networking out of widget builders. Avoid fixed-height content containers that clip enlarged text. Do not add screenshots, biometric/NFC permission prompts or animations without a product need. When reporting a UI change, state what was rendered or tested; do not imply device verification from analyzer success.
