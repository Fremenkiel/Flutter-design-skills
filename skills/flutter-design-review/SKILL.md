---
name: flutter-design-review
description: Run a structured design critique of the built Flutter slice against the brief, IA, and philosophy. Hybrid widget-preview catalogue + integration_test screen pass at every form factor, light/dark, 100/130/200% text scales. Plus static audits (dart analyze + audit_theme_contrast + audit_touch_targets + widget-tree semantic-label inspection). Invoked as a subagent by flutter-design-flow's Phase 7. Use when user wants to review the build, run a design critique, QA the slice, or mentions "review the slice", "design review", or "/flutter-design-review".
---

Run a structured design review of the built slice. Invoked by `flutter-design-flow` as a subagent or directly via `/flutter-design-review`. The output is a prioritized must-fix / should-fix / could-improve list, traceable to specific screenshots and file:line locations.

## Example prompts

- "Review what I just built"
- "Run the design review on the journaling feature"
- "QA pass before I ship"
- "Critique this slice against the brief"

## Process

1. **Verify inputs.**
   - `.design/<slug>/mobile/DESIGN_BRIEF.md` — required.
   - `.design/<slug>/mobile/INFORMATION_ARCHITECTURE.md` — required.
   - `lib/design/{design_tokens,color_schemes,typography,theme,context_extensions}.dart` — required.
   - `lib/main.dart`, `lib/app/router.dart`, feature folders — at least minimally present.
   - `integration_test/` — must contain a passing IA-walking test (Phase 6 ensures this).

   If any missing, STOP and report back. Do not run partial reviews.

2. **Run static audits first.** These are deterministic and cheap; they short-circuit the entire review when something obvious is broken.
   - `dart analyze --fatal-infos`. Any error → must-fix; halt the review until resolved.
   - MCP `audit_theme_contrast` against `lib/design/theme.dart`, level from brief. Any failure → must-fix; surface the recommendation.
   - MCP `audit_touch_targets` against `lib/`, minimum from brief, waivers from brief. Any `fail` → must-fix.
   - Grep `lib/` for: raw `Duration(milliseconds:` outside `lib/design/`, raw `Color(0x` in widget code, hardcoded user-facing English strings. Each → should-fix or must-fix per severity.

3. **Capture component-level evidence via widget previews.**
   - If `flutter-add-widget-preview` was used (Phase 5 should have stamped `@Preview()` on reusable widgets), launch the preview environment via `flutter run -t lib/preview_main.dart` (or the project's preview entry).
   - For each preview, capture screenshots in light + dark, at default text scale, default size.
   - Save as `.design/<slug>/mobile/screenshots/component-<widget-name>-<brightness>.png`.

4. **Capture screen-level evidence via integration_test.**
   - Run `flutter test integration_test/screen_walkthrough_test.dart` (or whatever the integration test was named in Phase 6).
   - The test walks every IA route. For each route, the test:
     - Captures one screenshot per declared form factor (compact / medium / expanded / large) — sized via `binding.window` overrides.
     - Captures light + dark variants.
     - Captures 100% / 130% / 200% text-scale variants.
     - Captures with `disableAnimations` on once (verifies all animated states have a static fallback).
     - Captures with `highContrast` on once per brightness.
   - Save as `.design/<slug>/mobile/screenshots/<screen>-<form-factor>-<brightness>-<text-scale>[-rm|-hc].png`.

5. **Inspect the widget tree for semantics.**
   - For a representative subset (one screen per IA section), use the dart MCP `set_widget_selection_mode` + `get_widget_tree` to read the rendered tree.
   - Verify: every tappable widget has a Semantics label or wraps an `Icon` with a `tooltip`. Every form field has a label. Headings are in order. Every page has at least one `Semantics(header: true)` for the screen title.
   - Flag any missing label, mis-ordered heading, or unlabelled form field.

6. **Analyze each screenshot.** This is the human-judgment heavy step. For each screenshot, score against:
   - **Visual hierarchy** — is the most important element the most prominent? Trace the eye order.
   - **Token adherence** — every spacing value looks like a member of `AppSpacing.standard`. Every radius looks like `AppRadius.standard`. Every color is a `ColorScheme` role.
   - **Philosophy fidelity** — does this look like the philosophy declared in the brief? Would someone immediately recognize the direction?
   - **Component quality** — are M3 components used as-is or reimplemented? Custom widgets follow the same API patterns as existing ones?
   - **State coverage** — is the loading state rendered (when applicable)? Is the empty state thoughtful (not just "no data")? Is the error state actionable (not just "something went wrong")?
   - **Responsive behavior** — does the medium layout actually reorganize, or does it just stretch?
   - **Accessibility** — visible focus indicators, readable type at 200%, no color-only signaling.
   - **Dark mode** — does dark feel intentional, or just inverted?
   - **Mobile-specific** — safe-area respected, gestures behave (verified via the integration_test recording), animations crisp at 60fps (verify with `--profile` build if any animation looked janky).

   Reference each finding by screenshot filename + file:line.

7. **Cross-check the brief's "Out of scope" list** to confirm nothing out-of-scope was built. Surface as a should-fix if something was.

8. **Cross-check the brief's "Reference apps"** — does this slice feel closer to the references than the anti-references? Note any unintended drift toward the anti-references.

9. **Compose `DESIGN_REVIEW.md`** from `templates/DESIGN_REVIEW.md.template`. Sections:
   - **Summary** — 2–3 sentences on overall quality and the biggest finding.
   - **Screenshots Captured** — table of every screenshot with its breakpoint / brightness / scale.
   - **Static audit results** — `dart analyze`, `audit_theme_contrast`, `audit_touch_targets` summaries.
   - **Must Fix** — broken functionality, accessibility failures, brief violations. Each: issue, screenshot ref, file:line, fix suggestion.
   - **Should Fix** — inconsistencies, missing states, responsive issues, philosophy drift.
   - **Could Improve** — polish, animation refinement, typography fine-tuning.
   - **What Works Well** — note the strongest aspects. Not padding; the team needs to know what to keep doing.
   - **Brief & IA cross-references** — bullet list confirming each brief section is honored, with screenshot references.

10. **Report to the orchestrator** in the contract format:
    - **Must-fix** count + top three issues (file:line + screenshot).
    - **Should-fix** count.
    - **Could-improve** count.
    - **What works well** — top three strongest aspects.
    - Path to `DESIGN_REVIEW.md`.
    - Total screenshots captured.

    Under 300 words.

## Inputs

- `DESIGN_BRIEF.md`, `INFORMATION_ARCHITECTURE.md` from `.design/<slug>/mobile/`.
- `lib/design/*.dart`.
- Built `lib/`, `test/`, `integration_test/`.
- Brief's accessibility level + waivers (passed to MCP audits).

## Outputs

- `.design/<slug>/mobile/DESIGN_REVIEW.md`.
- `.design/<slug>/mobile/screenshots/*.png` — one per (screen, form-factor, brightness, text-scale, modifier) combination.
- Subagent report (≤300 words) returned to the orchestrator.

## Acceptance criteria

- DESIGN_REVIEW.md exists at the expected path.
- Every screen in IA's screen inventory has at least one screenshot per declared form factor in light + dark.
- Every reusable widget with `@Preview()` annotation has at least two screenshots (light + dark).
- All three MCP audits ran. Their summary is in the review.
- Every must-fix item references either a file:line or a screenshot filename.
- The review's "What Works Well" section is non-empty.

## Failure modes

- **Inputs missing** → STOP; report.
- **Integration test does not exist or does not pass** → STOP; report. The orchestrator should re-dispatch Phase 5 to fix.
- **`dart analyze` not clean** → STOP after the audit step; report findings as must-fix; do not proceed with screenshot capture (waste of effort if there are compile errors).
- **Screenshot capture fails partway** → save what's captured, log the failure, surface as a must-fix in the review with the failing route name. Do not abandon the review.
- **Brief specifies dynamic color but the test environment is iOS-only / web-only** → run with the brand-seed-derived scheme; warn that dynamic-color review requires an Android device / emulator.
