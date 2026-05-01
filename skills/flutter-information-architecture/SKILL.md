---
name: flutter-information-architecture
description: Define the navigation graph, screen inventory, modal-vs-route decisions, deep-link map, gesture map, and form-factor adaptation for a Flutter mobile feature. Mobile-native — replaces sitemap-and-URL web IA with shell architecture, navigation graph, and gesture vocabulary. Use when user wants to plan mobile IA, structure a Flutter app's navigation, define screen flows, or mentions "mobile IA", "navigation graph", "go_router structure", or "flutter screen flow".
---

Define the structural skeleton of a Flutter mobile feature. Run after the design brief, before tokens. The output is the source of truth that Phase 5 reads to scaffold `go_router` and the adaptive shell.

## Example prompts

- "Plan the IA for the journaling app"
- "Define navigation and screen flow for the messaging feature"
- "Map out the bottom-nav structure and modal sheets"
- "Information architecture for a pricing-watch mobile app"

## Process

1. **Read the brief.** Required: `.design/<feature-slug>/mobile/DESIGN_BRIEF.md`. If multiple features exist, ask which is current. If no brief, refuse and point to `flutter-design-brief`.

2. **Explore the existing codebase.** Scan for:
   - `lib/app/router.dart` — existing `GoRouter` config. If present, the IA extends; never overwrites without user consent.
   - `lib/features/*/` — existing feature folders. Each typically holds one or more screens and their providers.
   - `lib/main.dart` — to understand the root shell.
   - `pubspec.yaml` — for `go_router` version (required ≥ 14.0 for StatefulShellRoute) and any deep-link dependencies (`uni_links`, `app_links`).
   - `ios/Runner/Info.plist` and `android/app/src/main/AndroidManifest.xml` — existing deep-link / app-link config.

3. **Interview the user** to fill in every section of the IA template. Prioritize Mobile-native primitives:

   - **Shell architecture.** `bottom-nav` (3–5 destinations) | `drawer` (≥ 6 destinations) | `nav-rail` (medium+ form factor only) | `none` (linear stack — onboarding/wizard apps). Per form factor: how the shell adapts.
   - **Navigation graph.** Every route. For each: path (`go_router`-shaped), parent route or shell branch, params, redirects, guards. Modal vs full-page is a property of the route, not its parent.
   - **Screen inventory.** Each screen: name, path, purpose, frequency rank (the 80/20 split), entry points, exit points, expected data dependencies.
   - **User flows.** Critical paths from launch → outcome. Each step lists the screen, the user action, the system response, and the system-back semantics. Decision points: what conditions cause branching.
   - **Modal vs route decisions.** When does an interaction use `showModalBottomSheet`, `showDialog`, `showGeneralDialog`, `Navigator.push` (full page), or `MenuAnchor` (popover)? Document the heuristic; phase 5 enforces.
   - **Deep link map.** URL schemes, hosts, path templates, fallback behavior when the user is signed out, fallback when the deep link points to a deleted resource.
   - **Form-factor adaptation.** For each declared form factor: which screens change behavior (not just size). E.g., on `expanded`, list+detail might split into a two-pane.
   - **Gesture map.** Per-screen gestures: swipe-back enabled? swipe-to-dismiss for sheets? pull-to-refresh? long-press contextual menus? hero transitions on what?
   - **Onboarding stack.** Screens outside the main shell — appears once, never returns. Skip semantics. Trigger conditions (first launch, after sign-in, after a major update).
   - **Focus modes.** Full-bleed screens (camera, video, reader). What chrome hides. How the user exits.
   - **Naming conventions.** Glossary of in-UI terms. One word per concept; consistent across screens.
   - **Empty / loading / error catalog.** For every data-driven screen: what does it show when the data is empty / loading / errored? This is the input to Phase 5's mandatory state coverage.

4. **Validate the navigation graph** for sanity:
   - Bottom-nav has 3–5 destinations exactly. Push back if user wants 2 or 6+.
   - Every modal route declares a dismiss path. Every full-page route declares a back semantics.
   - Every deep link has a fallback for unauthenticated users.
   - Every form factor declared in the brief has at least one adaptation note in this IA.
   - Onboarding stack has a single termination event after which it never reappears (else it's not an onboarding stack).

5. **Produce the IA document** from `templates/INFORMATION_ARCHITECTURE.md.template`. Save to `.design/<feature-slug>/mobile/INFORMATION_ARCHITECTURE.md`.

6. **Read it back to the user** at the level of: shell type, total screens, primary flow length, modal count, deep-link count, gestures used. Get sign-off before exiting.

## Inputs

- `.design/<feature-slug>/mobile/DESIGN_BRIEF.md` (required).
- `pubspec.yaml`.
- `lib/app/router.dart` (if exists).
- `lib/features/` (if exists).
- iOS / Android deep-link config files (if exists).

## Outputs

- `.design/<feature-slug>/mobile/INFORMATION_ARCHITECTURE.md`.
- Returns: shell type, route count, screen count, declared deep-link patterns, declared modals.

## Acceptance criteria

- IA file exists at the expected path.
- Every section of the template is filled.
- Bottom-nav, if used, has 3–5 destinations.
- Every screen has an entry, exit, and one of {empty, loading, error} state strategy if data-driven.
- Every declared form factor has at least one adaptation entry.
- Every deep-link path has a fallback declared.
- The IA is consistent with the brief: declared form factors and locales match; data source choice is reflected in screen-level state strategies.

## Failure modes

- **Brief missing** → reject; point to `flutter-design-brief`.
- **Navigation graph internally inconsistent** (e.g., a screen referenced in a flow but missing from the inventory) → surface, ask user to resolve.
- **Bottom-nav with 1, 2, 6+ destinations** → reject; explain limit; ask whether to switch shell type or trim destinations.
- **Existing IA at path** → ask: overwrite / append / new slug.
- **`go_router` version < 14.0 in pubspec** → warn; the orchestrator can update at Phase 5, but flag it now so the user is not surprised.
