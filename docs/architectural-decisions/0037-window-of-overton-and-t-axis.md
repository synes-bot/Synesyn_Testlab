# 0037 — Movable Window of Overton HUD and bidirectional T-axis scrubbing

- **Status:** Accepted (Phase 3)
- **Date:** 2026-12-21
- **Area:** SynAxes / STFX closure HTTP
- **Relates to:** ADR 0015, ADR 0016, ADR 0026, ADR 0033, ADR 0034, ADR 0036

## Context

T (Time) displaces Cartesian X as the Closure Map horizontal axis: **Past**
($T < 0$), **Future** ($T > 0$), meeting at a movable here-and-now ($T = 0$).
STFX's `.stfxl` log is append-only; SynAxes must own bidirectional scrubbing and
here-and-now relocation without forcing reversible expansion.

## Decision

### Reveal vs relocate

| Gesture | Effect |
| --- | --- |
| Passive camera pan / T scrub | Reveals archival Past and projected Future only. Origin stays fixed; no STFX seed spawn; no provenance write. |
| Moving the Window of Overton | Commits a new here-and-now via Lever 4 (`POST /closure/reanchor`), returning immutable `stfx.reanchor.v1` provenance (`parent_closure_id`, `parent_content_hash`, `parent_address`, `seed_fingerprint`) mapped to `.stfxl` `op: "branch"`. |

### Window of Overton HUD

- Threshold crosshair at $(T=0, Y=0)$ with active `closure_id`, seed fingerprint,
  and reanchor depth.
- Explicit relocation handle (never accidental pan).
- Breadcrumb of parent-anchor hops for one-click return.

### Bidirectional T feeds

- **Past:** `ui.closure` `time_window` / `created_at`, mirrored Store records,
  `.stfxl` `seq`, ClosureOrientation `A`/`C`.
- **Future:** outward expansion cells, Dream Inbox candidates, orientation
  `B`/`D` or future-dated windows.

### Safe constellations vs forbidden nebulae

Admissibility stays ADR 0016 / Audit Lens — never conflated with Time. Moving
the Window changes the seed anchor; it never relaxes provenance gates.

## Consequences

- Honest Past ↔ Future instrument without mutating STFX history.
- Closures lacking `time_window` fall back to `created_at` / `seq` and must be
  badged as fallback timestamps in the HUD.
