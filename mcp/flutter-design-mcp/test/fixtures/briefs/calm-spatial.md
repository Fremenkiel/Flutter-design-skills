# Design Brief: Sample Journal

**Feature slug:** `journal`
**Created:** 2026-05-01
**Status:** Draft
**Owner:** sample

## Problem

Users want a quiet place to capture daily reflections without ceremony.

## Solution

A single-screen entry capture with calm transitions.

## Aesthetic direction

- **Philosophy:** `Calm / Spatial` — see `references/philosophy-library.md`.
- **Tone:** soft, deliberate
- **Reference apps:** Things 3, Stoic
- **Anti-references:** Twitter, TikTok
- **Brand seed color:** `#5C7A8A`
- **Optional secondary seed:** `null`
- **Optional tertiary seed:** `null`
- **Philosophy overrides:** none
- **Dynamic color (Android 12+):** false

## Engineering choices

- **State management:** `riverpod` — one of `riverpod` (default) | `bloc` | `provider` | `change_notifier`.
- **Routing:** `go_router` (always).
- **Localization:** on (always). Locales: `en`.
- **Data source:** `fixtures` — one of `fixtures` | `http_stub` | `drift` | `none`.
- **HTTP client:** `package:http` with `MockInterceptor` (when `data_source = http_stub`).
- **Form factors:** `compact, medium` — non-empty subset of `[compact, medium, expanded, large]`.
- **Adaptive shell:** `bottom-nav`.

## Accessibility

- **Level:** `AA` — `AA` (default) or `AAA`.
- **Touch target minimum:** `48` dp (default 48).
- **Reduced motion:** always honored.
- **High contrast:** always generated; switched at runtime via `MediaQuery.highContrastOf`.
- **Per-screen waivers:** none.
