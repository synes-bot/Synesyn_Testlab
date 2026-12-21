# 0035 — SynAxes Weight vector, poles, and human override policy

- **Status:** Accepted (Phase 1 thin vertical slice)
- **Date:** 2026-12-21
- **Area:** SynAxes / Pattern Space
- **Relates to:** ADR 0015, ADR 0016, ADR 0033, ADR 0034

## Context

Weight is the non-directional Closure Map axis asking *how much a closure
counts* in the observer's current synthesis. STFX supplies raw signals and
ascription storage (ADR 0034); SynAxes owns composition, poles, ADR 0016
interaction, and human override UX (*models propose, humans close*).

## Decision

### Poles

Native poles are **Maximum (`1.0`)** ↔ **Minimum (`0.0`)**.

### Three-component provisional vector

From `stfx.closure_signals.v1`, SynAxes computes
$\mathbf{w} = (w_P, w_A, w_R) \in [0,1]^3$:

- **Provenance** — chain completeness, human commit, verified source hashes
- **Admissibility** — ADR 0016 verdict (`admissible` → 1.0,
  `unverified` → 0.5, excluded variants → 0.0 with
  `synthesis_eligible = false`)
- **Relational structure** — saturating function of connected closures,
  shared-source closures, and chunk/memory adjacency

Magnitude uses policy weights $(\lambda_P,\lambda_A,\lambda_R)=(0.35,0.35,0.30)$
when synthesis-eligible; hard-excluded closures force magnitude `0.0`.
Direction / `dominant_factor` is the argmax component share.

### Hard ADR 0016 exclusion

Excluded closures stay out of synthesis by default, appear only under an
opt-in Audit Lens with structured rule reasons, and **cannot** be elevated by
a weight override.

### Human ascription

Overrides append `stfx.ascription.v1` (`kind: weight_override`) via Lever 2.
Effective magnitude uses the latest person override unless released with
`mode: release_to_provisional`. Pattern Space distinguishes provisional
(dashed halo), human-ascribed (solid ring + delta), and hard-excluded
(hollow wireframe under Audit Lens).

## Consequences

- Dual-grid with ADR 0015 preserved: Pattern Space XYZ stays embedding
  similarity; Weight modulates presence independently.
- Weight-axis sandbox validates live store levers before T/Y/Z navigation.
