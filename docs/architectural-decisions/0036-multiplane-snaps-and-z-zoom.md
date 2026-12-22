# 0036 — Multiplane snap planes, Z dolly zoom, and CDCP four-entity chunking

- **Status:** Accepted (Phase 2)
- **Date:** 2026-12-21
- **Area:** SynAxes / STFX core / closure HTTP
- **Relates to:** ADR 0015, ADR 0033, ADR 0034, ADR 0035

## Context

Z (Scale) runs between **Singular** (near) and **Manifold** (far). STFX exposes
discrete algebraic LOD (`depth`, collapse, base-`b` addressing). SynAxes needs
continuous dolly zoom, focal-plane choreography, and a cognitive chunking ceiling
without mutating the expansion algebra.

## Decision

### Multiplane camera metaphor

- Snaps are discrete focal planes $P_k$ along Z.
- Proxistance is Camera3D dolly; crossing a plane changes what is legible.
- Continuous $z \in [0,1]$ maps to adjacent STFX levels with blend $\tau$ and
  hysteresis $\Delta u = 0.08$.

### Lever 3 (STFX)

- Kernel parity: `index_to_address`, `address_to_index`, `cell_at_address`,
  `row_at_address`, `expand_seed_matrix(..., pm1=False)` default preserved.
- `POST /closure/address/batch` and `POST /closure/occupancy/window` serve
  bounded viewport queries without dense $b^k \times b^k$ allocations.

### CDCP four-entity chunking

- Active focal frames surface at most four legible entities, ranked by effective
  Weight (human ascriptions break ties).
- Hard-excluded closures never enter synthesis chunk counts; Audit Lens keeps
  them quarantined.
- Click-through drill-down narrows prefix addresses and dollies toward Singular
  without discarding records.

### Weight cross-plane salience

- $M_{\text{eff}} \ge 0.80$ may bleed visibility ±1 plane.
- Near-Minimum magnitudes attenuate outside their native plane first.

## Consequences

- Smooth human navigation over discrete STFX LOD.
- Requires client-side occupancy caching for interactive dolly rates (later
  optimisation; Phase 2 ships the contracts and sandbox integration).
