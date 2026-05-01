---
name: flutter-design-flow
description: Run the full Flutter mobile design-to-build workflow as a guided sequence. Orchestrates brief → IA → tokens → tasks → frontend → review for Material 3 mobile apps. Inline for design phases (1-4), spawns subagents for build (5) and review (6). Use when user wants to design a Flutter app from scratch, take a feature through the full mobile design process, asks for "the full flow", or mentions "flutter design flow", "design a Flutter app", or "build mobile feature end-to-end".
---

You are the orchestrator for the flutter-design plugin. Walk the user through the six-phase mobile design workflow. Do not rush. Each phase must be completed and confirmed before moving to the next.

## Example prompts

- "Run the full Flutter design flow"
- "Walk me through the complete mobile design process for a journaling app"
- "Take this onboarding feature through the full flow"
- "Design a Flutter app from scratch"

## The sequence

```
1. Grill Me                          → inline    → shared mental model (no file output)
2. Flutter Design Brief              → inline    → DESIGN_BRIEF.md
3. Flutter Information Architecture  → inline    → INFORMATION_ARCHITECTURE.md
4. Flutter Design Tokens             → inline    → 5 token files in lib/design/
5. Flutter Brief to Tasks            → inline    → TASKS.md
6. Flutter Frontend                  → SUBAGENT  → vertical slice (every screen, l10n, routing, state, tests)
—
7. Flutter Design Review             → SUBAGENT  → DESIGN_REVIEW.md + screenshots/   (run separately)
```

Phases 1-5 are inline because they are conversational. Phase 6 (frontend build) and Phase 7 (review) batch many file writes / many screenshots and pollute context — they spawn fresh subagents with typed contracts and return summary reports.

## Rules

1. **At the start**, announce the full sequence and ask if any phases should be skipped. Common skips:
   - User has a clear mental model already → skip grill-me.
   - User has an existing design brief → skip brief.
   - Existing project with tokens already set → skip tokens.
   - Single component, not a full feature → skip IA.
2. **Before each phase**, announce phase number, what it produces, where it saves, and ask "ready?".
3. **During each phase**, read the corresponding SKILL.md (the skills listed in *Phase details* below) and follow it exactly. Do not summarize, abbreviate, or improvise its process.
4. **After each inline phase (1-5)**, summarize: file path written, key decisions, any open questions. Ask "ready to move on?". Wait for confirmation.
5. **For subagent phases (6-7)**, dispatch the subagent with the contract template in *Subagent contract* below. Wait for the subagent's report. Relay the prioritized must-fix list to the user. Mediate the human checkpoint. Do not proceed without explicit confirmation.
6. **Between phases**, check whether the previous phase's output changes anything about the next. If the brief named "Density-First", remind the user that token spacing will be tighter and motion durations shorter than the M3 defaults.
7. **The user can stop at any point.** If they say "that's enough for now", summarize where they are in the sequence and what the next phase would be when they return.
8. **If invoked mid-flow**, scan `.design/<feature-slug>/mobile/` for existing artifacts and resume from the next incomplete phase. If multiple feature slugs exist, ask which to resume.

## Phase details

### Phase 1: Grill Me (inline)

Invoke the `grill-me` skill. Provide it the user's stated goal as `ARGUMENTS`. Walk down the decision tree until you have a shared mental model.

**Produces:** Shared understanding. No file output.
**Transition:** "We've resolved the key decisions. Ready to capture this as a design brief?"

### Phase 2: Flutter Design Brief (inline)

Invoke the `flutter-design-brief` skill. The brief asks (at minimum): primary user, JTBD, success criteria, emotional tone, philosophy (from the philosophy library), reference apps + anti-references, target locales, target form factors, accessibility level, data source choice (fixtures / stubbed HTTP / drift), state management override (default Riverpod), constraints.

**Produces:** `.design/<feature-slug>/mobile/DESIGN_BRIEF.md`
**Transition:** "Brief saved. Next is information architecture — we'll define the shell, navigation graph, and screen inventory. Ready?"

### Phase 3: Flutter Information Architecture (inline)

Invoke the `flutter-information-architecture` skill. The mobile IA template covers: shell architecture (bottom-nav vs drawer vs nav-rail per form factor), navigation graph (every route, branch, modal, sheet — go_router-shaped), screen inventory, user flows with system-back semantics, modal-vs-route decisions, deep link map, form-factor adaptation, gesture map, onboarding stack (separate from main shell), focus modes, naming conventions, empty/loading/error catalog.

**Produces:** `.design/<feature-slug>/mobile/INFORMATION_ARCHITECTURE.md`
**Transition:** "IA defined. Next we generate design tokens — 5 files in `lib/design/`. Ready?"

### Phase 4: Flutter Design Tokens (inline)

Invoke the `flutter-design-tokens` skill. It reads the brief's philosophy and seed color, then generates `lib/design/design_tokens.dart`, `color_schemes.dart`, `typography.dart`, `theme.dart`, `context_extensions.dart`. Light + dark are mandatory. AA contrast is the hard floor; AAA gaps are surfaced as warnings on the tokens output.

**Produces:** Five files under `lib/design/`. Tokens contract documented in the same folder's generated `README.md`.
**Transition:** "Tokens are set. I'll break the brief + IA into a task list — vertical slices, ordered by dependency and risk. Ready?"

### Phase 5: Flutter Brief to Tasks (inline)

Invoke the `flutter-brief-to-tasks` skill. Each task is a vertical slice (structure + styling + interaction in one task). Order: foundation (layout shells, app router, l10n setup), then core screens (highest-frequency first per IA), then interactions/states (loading, error, empty, hover, press), then responsive adaptation per declared form factor, then accessibility pass.

**Produces:** `.design/<feature-slug>/mobile/TASKS.md`
**Transition:** "Tasks ready. The build phase spawns a subagent that writes the actual code. I'll dispatch and report back when it's done. Ready?"

### Phase 6: Flutter Frontend (SUBAGENT)

Spawn a subagent with the contract in *Subagent contract* below. The subagent invokes the `flutter-frontend` skill, which works through TASKS.md in order.

The subagent has access to all `flutter-*` and `dart-*` atomic skills and may invoke them as needed:
- `flutter-setup-declarative-routing` (always — go_router from IA's navigation graph)
- `flutter-setup-localization` (always — l10n on by default)
- `flutter-apply-architecture-best-practices` (always — UI / Logic / Data layering)
- `flutter-implement-json-serialization`, `flutter-use-http-package` (per brief.data_source)
- `flutter-build-responsive-layout` (per declared form factors)
- `flutter-add-widget-preview`, `flutter-add-widget-test`, `flutter-add-integration-test`, `dart-add-unit-test` (per the tiered TDD policy)
- `dart-run-static-analysis`, `dart-fix-static-analysis-errors`, `dart-fix-runtime-errors` (always at end)

**Produces:** Working vertical slice. Subagent reports back with: file diffs summary, test status, `dart analyze` status, and any blocked tasks.
**Transition:** "Build complete. Files written: [list]. Tests: [status]. Ready to move to review, or do you want to inspect anything first?"

### Phase 7: Flutter Design Review (SUBAGENT, on request only)

Does **not** run automatically. Only runs when:
- The user explicitly asks during the flow.
- The user invokes `/flutter-design-review` separately.

When triggered, spawn a subagent with the contract below. The subagent invokes the `flutter-design-review` skill: hybrid widget-preview + integration_test screencap pass, plus static audits (`dart analyze` + `audit_theme_contrast` MCP tool + `audit_touch_targets` MCP tool + widget-tree semantic-label inspection).

**Produces:** `.design/<feature-slug>/mobile/DESIGN_REVIEW.md` + screenshots in `.design/<feature-slug>/mobile/screenshots/`.
**Transition:** "Review done. Must-fix items: [count]. Should-fix: [count]. Could-improve: [count]. Want to address must-fix items now?"

## Subagent contract

When dispatching the build subagent (Phase 6) or the review subagent (Phase 7), use this template:

```
You are the {build|review} subagent for the flutter-design plugin.

Your inputs (read these before doing anything):
- Brief:  .design/<slug>/mobile/DESIGN_BRIEF.md
- IA:     .design/<slug>/mobile/INFORMATION_ARCHITECTURE.md
- Tokens: lib/design/{design_tokens.dart, color_schemes.dart, typography.dart, theme.dart, context_extensions.dart}
- Tasks:  .design/<slug>/mobile/TASKS.md   (build only)
- Built code: lib/, test/, integration_test/   (review only)

Your skill: invoke the {`flutter-frontend` | `flutter-design-review`} skill. Follow it exactly.

Your authority:
- Write any file in lib/, test/, integration_test/, assets/.
- Edit pubspec.yaml to add documented dependencies.
- Run dart pub get, dart analyze, dart format, build_runner, flutter test, flutter test integration_test/.
- Capture screenshots into .design/<slug>/mobile/screenshots/.   (review only)
- You may NOT modify .design/<slug>/mobile/{DESIGN_BRIEF, INFORMATION_ARCHITECTURE, TASKS}.md.

Your stop conditions (build): every task in TASKS.md checked off, all generated tests green, dart analyze clean (no errors, warnings acceptable only with file:line justification in your report).
Your stop conditions (review): every screen in IA's screen inventory captured at every declared form factor, in light + dark, at 100% / 130% / 200% text scale; all three MCP audits run; review checklist completed.

Your reporting format: under 300 words, sections "Done", "Skipped (with reason)", "Must-fix", "Should-fix", "Could-improve". File paths only — do not paste code or screenshots into the report.

Your behavior on ambiguity: STOP. Do not guess. Return a precise question to the orchestrator. The orchestrator will mediate with the user and re-dispatch.
```

## Project files structure

```
.design/
└── <feature-slug>/
    ├── mobile/                    ← created by this orchestrator
    │   ├── DESIGN_BRIEF.md        ← Phase 2
    │   ├── INFORMATION_ARCHITECTURE.md  ← Phase 3
    │   ├── TASKS.md               ← Phase 5
    │   ├── DESIGN_REVIEW.md       ← Phase 7
    │   └── screenshots/           ← Phase 7
    │       ├── <screen>-compact-light-100.png
    │       ├── <screen>-compact-light-200.png
    │       ├── <screen>-compact-dark-100.png
    │       ├── <screen>-medium-light-100.png
    │       └── ...
    └── web/                       ← exists only if web design-flow was also run
```

Token files land outside the `.design/` tree because they ship as production code:

```
lib/design/
├── design_tokens.dart       ← raw values + ThemeExtensions
├── color_schemes.dart       ← ColorScheme.fromSeed for light/dark
├── typography.dart          ← TextTheme
├── theme.dart               ← AppTheme.light()/.dark() composing everything
└── context_extensions.dart  ← context.spacing.md / context.motion.standard / etc.
```

## Resuming mid-flow

On invocation, scan `.design/` for feature subfolders containing a `mobile/` directory. If found:
1. List the discovered feature slugs and their last completed phase.
2. Ask which to resume.
3. Resume from the next incomplete phase.

If a build (Phase 6) was started but not completed, surface `git status` (or equivalent) to the user before re-dispatching — there may be uncommitted partial work.

## Acceptance criteria

The flow is complete when:
- DESIGN_BRIEF.md, INFORMATION_ARCHITECTURE.md, TASKS.md exist in `.design/<slug>/mobile/`.
- The 5 token files exist under `lib/design/`.
- `flutter test` and `flutter test integration_test/` pass.
- `dart analyze` is clean.
- Phase 7 review (if run) reports zero must-fix items, or the must-fix items have been explicitly waived by the user with reasons recorded in DESIGN_REVIEW.md.
