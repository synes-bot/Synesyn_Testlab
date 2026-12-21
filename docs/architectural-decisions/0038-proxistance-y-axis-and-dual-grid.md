# 0038 — Y-axis stratification, cross-axis Proxistance, and dual-grid tension

- **Status:** Accepted (Phase 4)
- **Date:** 2026-12-21
- **Area:** SynAxes / STFX closure HTTP
- **Relates to:** ADR 0015, ADR 0016, ADR 0017, ADR 0020, ADR 0033, ADR 0036, ADR 0037

## Context

Y asks *how deep or far*: Distal / *Ọ̀run* ($Y > 0$) vs Deep / *Ayé* ($Y < 0$).
Proxistance is the verb across $(T, Y, Z, \text{Weight})$ — never a third pole
on Y. Pattern Space XYZ (embedding similarity) and Closure Map stance remain
co-navigable without collapsing (ADR 0015).

## Decision

### Y stratification

- **Distal:** outward STFX expansion; ClosureOrientation `A`/`B`.
- **Deep:** Lever 5 read-only inward lineage (`LineageEntry`,
  `lineage_at_address`, `lineage_at`, optional `twin_cells` via
  `POST /closure/lineage`). Bit-polarity `mirror` remains orthogonal; negative
  STFX `depth` is forbidden.
- Quadrant vocabulary is read only from `ClosureOrientation` in `synesyn_core`.

### Proxistance over `NavStance`

Four gestures: Dolly-Zoom ($Z$+Weight), Oscillate ($Y$+$Z$), Recontextualise
($T$+Window / Lever 4), Reframe Significance (Weight / Lever 2). State lives in
SynAxes `NavStance` only.

### Dual-grid modes

1. `closure_map` — stance coordinates modulated by Weight.
2. `pattern_space_xyz` — embedding projection with Weight / orientation overlays.
3. `dual_tension` — ghosted displacement vectors for semantic-close/stance-distant
   and semantic-distant/high-weight co-presence.

Neither grid overwrites the other's stored coordinates; embeddings never
auto-assign A–D or human weight overrides.

### Swappable axis-pair projection

`NavStance` keeps the four semantic axes (`T`, `Y`, `Z`, `Weight`/`W`)
decoupled from screen coordinates. An `AxisProjection` layer maps any unordered
pair onto planar `(H, V)` without mutating stance or stored weights:

| Preset | H | V | Role |
| --- | --- | --- | --- |
| `multiplane` (default) | T | Y | Embodied multiplane; remaining axes → depth + visual mass |
| `signal_scale` | W | Z | Signal × Scale — Weight overrides become a literal H shift |
| `trajectory` | T | W | Time × Weight trajectory |

All six unordered pairs (`T×Y`, `W×Z`, `T×W`, `T×Z`, `Y×W`, `Y×Z`) are reachable
via `(h_axis, v_axis)`. Selecting an axis already assigned to the other slot
swaps the pair so `H ≠ V` always holds. The two non-planar axes map to camera
depth and visual mass/halo; pole labels (`Past ↔ Future`, `Minimum ↔ Maximum`,
…) drive viewport edge HUD. Sandbox transitions lerp node positions (~0.35s
cubic ease-out) and expose `set_projection` / `apply_projection_preset` with an
`instant` flag for headless screenshots. On `signal_scale`, a Weight override
with `|Δ| > 0.01` may render a provisional→effective horizontal ghost bar.

## Consequences

- Completes the four-axis Proxistant workspace without violating STFX algebraic
  purity or ADR 0015 dual-grid separation.
- Dual-tension morph keeps both coordinate sets per node; keep the morph optional
  for lower-end GPUs.
- Projection pairs are a view transform only — scrubbing stance, Weight
  overrides, and Overton re-anchors remain authoritative regardless of which
  pair is on screen.
