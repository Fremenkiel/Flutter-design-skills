# Philosophy library

The mapping from named aesthetic philosophy to Material 3 token deltas. This is the heart of the design system — every Phase 4 token generation reads from here, and every Phase 6 review measures against the philosophy declared in the brief.

The library is **closed**. Adding a new philosophy means editing this file and re-running the generator; it is not improvised by the LLM at runtime.

## How a philosophy is encoded

Every entry declares the same eleven dimensions. Anything not listed is a no-op delta (M3 default applies).

| Dimension                | What it controls                                                              |
| ------------------------ | ----------------------------------------------------------------------------- |
| `spacing.base_dp`        | Base unit (4 or 8). Drives the multiplier curve.                              |
| `spacing.curve`          | `tight` / `balanced` / `spacious` — multiplier shape between scale steps.     |
| `radius.profile`         | `sharp` (0–4) / `medium` (4–16) / `pill` (8–28) / `expressive` (12–32).       |
| `motion.durations`       | Five durations (instant/fast/standard/slow/expressive), in milliseconds.      |
| `motion.curves`          | Default curve choice for each interaction class.                              |
| `elevation.profile`      | `flat` / `m3-default` / `heavy`. Tonal vs shadow stance.                      |
| `typography.display`     | Display/headline font family, weights, tracking ratio.                        |
| `typography.body`        | Body font family, weights, tracking ratio.                                    |
| `color.contrast_level`   | M3 `contrastLevel` for AA-default briefs (-1.0..1.0).                         |
| `density.visual`         | `VisualDensity` value.                                                        |
| `density.split_button_padding` | Whether buttons collapse padding (Density-First) or expand it (Calm).   |
| `components.overrides`   | Per-component-theme deltas (cardTheme, navigationBarTheme, etc.).             |
| `mobile_rating`          | `strong` / `medium` / `weak` — guidance, not restriction.                     |

## Inherited from the web frontend-design library

### Dieter Rams

> "Less, but better." Subtractive design. Indispensable elements only.

| Field                  | Value                                                                           |
| ---------------------- | ------------------------------------------------------------------------------- |
| `spacing.base_dp`      | 8                                                                               |
| `spacing.curve`        | balanced (8/12/16/24/32/48/64/96)                                               |
| `radius.profile`       | sharp (0/2/4/6/8/9999)                                                          |
| `motion.durations`     | instant 50, fast 120, standard 200, slow 320, expressive 500                    |
| `motion.curves`        | M3 standard for everything                                                      |
| `elevation.profile`    | flat (0/0.5/1/1.5/2/3) — tonal only, no shadows                                 |
| `typography.display`   | Inter / SF Pro Display, w500, tracking -1%                                      |
| `typography.body`      | Inter / SF Pro Text, w400, tracking 0                                           |
| `color.contrast_level` | 0.0 (M3 default)                                                                |
| `density.visual`       | `VisualDensity.standard`                                                        |
| `components.overrides` | cards: 0 elevation, hairline outline · buttons: 4dp radius · appbar: not center |
| `mobile_rating`        | strong                                                                          |

### Swiss / International

> Strict grid. Single neutral seed. Helvetica or IBM Plex. Near-zero radius.

| Field                  | Value                                                                           |
| ---------------------- | ------------------------------------------------------------------------------- |
| `spacing.base_dp`      | 4                                                                               |
| `spacing.curve`        | tight (2/4/8/12/16/24/32/48)                                                    |
| `radius.profile`       | sharp (0/0/2/4/4/9999)                                                          |
| `motion.durations`     | instant 50, fast 100, standard 180, slow 280, expressive 400                    |
| `motion.curves`        | M3 standard, never bounce/elastic                                               |
| `elevation.profile`    | flat                                                                            |
| `typography.display`   | IBM Plex Sans / Helvetica Neue, w500, tracking -1%                              |
| `typography.body`      | IBM Plex Sans / Helvetica Neue, w400                                            |
| `color.contrast_level` | 0.0                                                                             |
| `density.visual`       | `VisualDensity.compact`                                                         |
| `components.overrides` | cards: 0 radius · chips: 0 radius · appbar: not center                          |
| `mobile_rating`        | medium (small radius reads cold on mobile; works for utility apps)              |

### Brutalist

> Aggressive. Type-led. High-contrast. Fights M3's softness deliberately.

| Field                  | Value                                                                                 |
| ---------------------- | ------------------------------------------------------------------------------------- |
| `spacing.base_dp`      | 4                                                                                     |
| `spacing.curve`        | tight                                                                                 |
| `radius.profile`       | sharp (0/0/0/0/0/9999) — only zero or pill, nothing in between                        |
| `motion.durations`     | instant 30, fast 80, standard 120, slow 200, expressive 280                           |
| `motion.curves`        | linear or sharp ease — no soft easing                                                 |
| `elevation.profile`    | heavy with hard shadows (offset 4 0, blur 0, color #000)                              |
| `typography.display`   | Space Grotesk / JetBrains Mono / Druk, w700-w900, tracking 0                          |
| `typography.body`      | Inter / Mona Sans, w500                                                               |
| `color.contrast_level` | 1.0                                                                                   |
| `density.visual`       | `VisualDensity.standard`                                                              |
| `components.overrides` | cards: 2dp solid border · buttons: 0 radius, 2dp border, no elevation · appbar: bold  |
| `mobile_rating`        | weak (visual aggression fatigues on mobile; works for editorial / one-off feature)    |

### Editorial

> Magazine-quality typography. Long-form. Serif headlines, sans body.

| Field                  | Value                                                                            |
| ---------------------- | -------------------------------------------------------------------------------- |
| `spacing.base_dp`      | 8                                                                                |
| `spacing.curve`        | spacious (4/8/16/24/40/64/96/128)                                                |
| `radius.profile`       | sharp                                                                            |
| `motion.durations`     | instant 50, fast 150, standard 250, slow 400, expressive 700                     |
| `motion.curves`        | M3 emphasized for content reveals; standard for system motion                    |
| `elevation.profile`    | flat                                                                             |
| `typography.display`   | Tiempos Headline / GT Sectra / Source Serif Pro, w400, tracking -2%              |
| `typography.body`      | Inter / Source Sans, w400                                                        |
| `color.contrast_level` | 0.0                                                                              |
| `density.visual`       | `VisualDensity.standard`                                                         |
| `components.overrides` | appbar: not center, large title scrolled · cards: 0 radius, hairline             |
| `mobile_rating`        | medium (works for reading apps; weaker for transactional flows)                  |

### Japanese Minimalism

> Negative space is a primary actor. Soft warm neutrals. Single accent.

| Field                  | Value                                                                          |
| ---------------------- | ------------------------------------------------------------------------------ |
| `spacing.base_dp`      | 8                                                                              |
| `spacing.curve`        | spacious (4/8/16/24/40/64/96/144)                                              |
| `radius.profile`       | medium (0/4/8/12/16/9999)                                                      |
| `motion.durations`     | instant 60, fast 180, standard 300, slow 500, expressive 800                   |
| `motion.curves`        | M3 emphasized-decelerate, soft-out everything                                  |
| `elevation.profile`    | flat                                                                           |
| `typography.display`   | Noto Serif JP / Shippori Mincho / Source Han Serif, w400                       |
| `typography.body`      | Noto Sans JP / Source Han Sans, w400                                           |
| `color.contrast_level` | -0.5 (intentionally softer; respect AA where possible, allow controlled drops) |
| `density.visual`       | `VisualDensity.standard`                                                       |
| `components.overrides` | bottom-sheet: extra-large radius · cards: warm neutral surface · iconbar: ghost |
| `mobile_rating`        | strong (mobile rewards quietude)                                               |

### Scandinavian

> Functional warmth. Light woods, soft contrasts. Humanist sans.

| Field                  | Value                                                                           |
| ---------------------- | ------------------------------------------------------------------------------- |
| `spacing.base_dp`      | 8                                                                               |
| `spacing.curve`        | balanced                                                                        |
| `radius.profile`       | medium (4/8/12/16/20/9999) — friendlier than Rams                               |
| `motion.durations`     | instant 50, fast 140, standard 240, slow 380, expressive 580                    |
| `motion.curves`        | M3 standard                                                                     |
| `elevation.profile`    | m3-default                                                                      |
| `typography.display`   | Söhne / Inter / Mona Sans, w500                                                 |
| `typography.body`      | Söhne / Inter, w400                                                             |
| `color.contrast_level` | 0.0                                                                             |
| `density.visual`       | `VisualDensity.standard`                                                        |
| `components.overrides` | cards: surfaceContainerLow · navbar: indicator on, large radius                  |
| `mobile_rating`        | strong                                                                          |

### Material You

> Dynamic color from the user's wallpaper. Expressive components. M3 default applied confidently.

| Field                  | Value                                                                           |
| ---------------------- | ------------------------------------------------------------------------------- |
| `spacing.base_dp`      | 4                                                                               |
| `spacing.curve`        | balanced                                                                        |
| `radius.profile`       | expressive (8/12/16/20/28/9999)                                                 |
| `motion.durations`     | instant 50, fast 150, standard 250, slow 400, expressive 600 (M3 defaults)      |
| `motion.curves`        | M3 emphasized everywhere user-initiated                                         |
| `elevation.profile`    | m3-default                                                                      |
| `typography.display`   | Roboto Flex / Google Sans, w500, optical-size optimized                         |
| `typography.body`      | Roboto Flex, w400                                                               |
| `color.contrast_level` | 0.0                                                                             |
| `density.visual`       | `VisualDensity.standard`                                                        |
| `components.overrides` | dynamic color from system if available · floating action button extended on key screens |
| `mobile_rating`        | strong                                                                          |

## Mobile-native additions

### Material You Expressive

> The maximalist sibling of Material You. Big shapes, bouncy motion, dense color. For products that want to feel current and joyful.

| Field                  | Value                                                                                  |
| ---------------------- | -------------------------------------------------------------------------------------- |
| `spacing.base_dp`      | 4                                                                                      |
| `spacing.curve`        | balanced                                                                               |
| `radius.profile`       | expressive (12/16/20/28/32/9999) — squircle-leaning                                    |
| `motion.durations`     | instant 50, fast 150, standard 280, slow 450, expressive 700                           |
| `motion.curves`        | M3 emphasized + spring-physics for primary actions; emphasized-decelerate for sheets   |
| `elevation.profile`    | m3-default with surfaceTint cranked                                                    |
| `typography.display`   | Roboto Flex w700 + variable optical-size · large display sizes                         |
| `typography.body`      | Roboto Flex w400                                                                       |
| `color.contrast_level` | 0.0                                                                                    |
| `density.visual`       | `VisualDensity.comfortable`                                                            |
| `components.overrides` | navigationBar height 84 · FAB extended/lowered · switches with springy thumb           |
| `mobile_rating`        | strong                                                                                 |

### Calm / Spatial

> Generous whitespace. Single hero per screen. Soft motion. Low chroma. Reference: Things 3, Headspace, Oak, Stoic.

| Field                  | Value                                                                                  |
| ---------------------- | -------------------------------------------------------------------------------------- |
| `spacing.base_dp`      | 8                                                                                      |
| `spacing.curve`        | spacious (4/8/16/24/40/64/96/144)                                                      |
| `radius.profile`       | medium (8/12/16/20/24/9999)                                                            |
| `motion.durations`     | instant 80, fast 200, standard 350, slow 550, expressive 850                           |
| `motion.curves`        | M3 emphasized-decelerate everywhere; never fast-in                                     |
| `elevation.profile`    | flat (0/0/0.5/1/1.5/2)                                                                 |
| `typography.display`   | Söhne / Tiempos / Inter, w300, tracking -1.5%                                          |
| `typography.body`      | Söhne / Inter, w400, tracking +0.5%, line-height 1.6                                   |
| `color.contrast_level` | 0.0                                                                                    |
| `density.visual`       | `VisualDensity.comfortable`                                                            |
| `components.overrides` | bottom-sheet: drag-handle prominent · cards: zero elevation, soft surface              |
| `mobile_rating`        | strong                                                                                 |

### Density-First

> Information rich. Tabular. High-contrast. Fast. Reference: Robinhood, Trading 212, Bloomberg, Linear iOS.

| Field                  | Value                                                                                  |
| ---------------------- | -------------------------------------------------------------------------------------- |
| `spacing.base_dp`      | 4                                                                                      |
| `spacing.curve`        | tight (2/4/6/8/12/16/24/32)                                                            |
| `radius.profile`       | sharp (2/4/6/8/8/9999)                                                                 |
| `motion.durations`     | instant 30, fast 100, standard 160, slow 240, expressive 320                           |
| `motion.curves`        | M3 standard-accelerate; no bounces                                                     |
| `elevation.profile`    | flat                                                                                   |
| `typography.display`   | Inter / Söhne Mono / IBM Plex Mono, w600                                               |
| `typography.body`      | Inter / IBM Plex Mono for tabular numerals, w400                                       |
| `color.contrast_level` | 0.5                                                                                    |
| `density.visual`       | `VisualDensity.compact`                                                                |
| `components.overrides` | tables (DataTable theme) prominent · navbar: shorter, label-always · NoSplash factory  |
| `mobile_rating`        | strong (great for power-user mobile apps; weaker for first-time-user flows)            |

### Storytelling

> Full-bleed illustrations. One thought per screen. Swipe-as-narrative. Reference: Duolingo onboarding, Calm, Pi.

| Field                  | Value                                                                                  |
| ---------------------- | -------------------------------------------------------------------------------------- |
| `spacing.base_dp`      | 8                                                                                      |
| `spacing.curve`        | spacious                                                                               |
| `radius.profile`       | expressive (12/20/28/32/40/9999)                                                       |
| `motion.durations`     | instant 60, fast 200, standard 400, slow 700, expressive 1100                          |
| `motion.curves`        | M3 emphasized; spring-physics for hero/illustration entrances                          |
| `elevation.profile`    | flat                                                                                   |
| `typography.display`   | DM Serif Display / Recoleta / Tiempos, w400, tracking -2%                              |
| `typography.body`      | DM Sans / Inter, w400, line-height 1.55                                                |
| `color.contrast_level` | 0.0                                                                                    |
| `density.visual`       | `VisualDensity.comfortable`                                                            |
| `components.overrides` | page transitions: SharedAxis or Fade-through · large hero illustrations on every screen |
| `mobile_rating`        | strong (for onboarding, course, meditation apps; weaker for utility apps)              |

### Tactile / Glass

> Translucent surfaces. Parallax. Depth via blur. Premium feel. Reference: Apple Music, Arc Search, iOS 26 Liquid Glass.

| Field                  | Value                                                                                       |
| ---------------------- | ------------------------------------------------------------------------------------------- |
| `spacing.base_dp`      | 8                                                                                           |
| `spacing.curve`        | balanced                                                                                    |
| `radius.profile`       | expressive (12/16/24/32/40/9999)                                                            |
| `motion.durations`     | instant 50, fast 150, standard 250, slow 400, expressive 600                                |
| `motion.curves`        | M3 emphasized + parallax tracking ratio 0.3 on hero; spring on dismiss                      |
| `elevation.profile`    | heavy with soft tinted shadows (color from primary, blur 24, alpha 0.12)                    |
| `typography.display`   | SF Pro Display / Inter, w500-w600, tracking -1.5%                                           |
| `typography.body`      | SF Pro Text / Inter, w400                                                                   |
| `color.contrast_level` | 0.0                                                                                         |
| `density.visual`       | `VisualDensity.standard`                                                                    |
| `components.overrides` | bottom-sheet: BackdropFilter blur 24 · navbar: glass surface · cards: blurred translucent   |
| `mobile_rating`        | strong on iOS, medium on Android (BackdropFilter is GPU-heavy on lower-end devices)         |

## Choosing a philosophy at brief time

The `flutter-design-brief` skill asks for the philosophy explicitly. The brief should:

1. Pick from this library by exact name (case-sensitive). Improvising new names produces a generation error.
2. Optionally override one or two dimensions with a written justification (e.g., "Calm/Spatial but with `density.visual = compact` because the app is a tool, not a sanctuary"). Surface every override in the generated file's header comment so future readers see it.
3. Supply the brand seed color. Optionally supply secondary/tertiary seeds.
4. Declare the accessibility level (`AA` default, `AAA` opt-in). Some philosophies (Japanese Minimalism with negative `contrast_level`) are incompatible with AAA strict — the orchestrator will surface this and ask for either a philosophy change or accessibility override.

## Mobile-rating reading guide

- **strong**: use without hesitation; the philosophy was conceived for or maps cleanly to mobile.
- **medium**: works with care; flagged here because the philosophy makes some mobile interactions awkward (e.g., dense Swiss type at 14pt strains in compact form factor).
- **weak**: use only if the brief has a specific reason; the philosophy fights mobile constraints by nature (e.g., Brutalist's hard shadows look low-fi on retina at standard scale unless deliberately art-directed).

The rating does not block the choice — the orchestrator surfaces it and asks for confirmation when `weak`.
