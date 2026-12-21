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

## Consequences

- Completes the four-axis Proxistant workspace without violating STFX algebraic
  purity or ADR 0015 dual-grid separation.
- Dual-tension morph keeps both coordinate sets per node; keep the morph optional
  for lower-end GPUs.
