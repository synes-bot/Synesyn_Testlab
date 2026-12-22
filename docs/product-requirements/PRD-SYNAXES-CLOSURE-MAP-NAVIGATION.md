# PRD: SynAxes Four-Axis Closure Map Navigational System

**Status:** Draft (Phases 1–4 implemented on sandbox branch)  
**Date:** 2026-12-21  
**ADRs:** [0033](../architectural-decisions/0033-synaxes-stfx-lever-boundary.md),
[0034](../architectural-decisions/0034-stfx-store-signal-and-ascription-levers.md),
[0035](../architectural-decisions/0035-synaxes-weight-vector-and-overrides.md),
[0036](../architectural-decisions/0036-multiplane-snaps-and-z-zoom.md),
[0037](../architectural-decisions/0037-window-of-overton-and-t-axis.md),
[0038](../architectural-decisions/0038-proxistance-y-axis-and-dual-grid.md)

## Vision

Promote SynAxes 3D Pattern Space to the primary Proxistant workspace: an
infinite white field where STFX generates deterministic terrain and SynAxes
composes a four-axis navigational instrument — **T**, **Y**, **Z**, and
**Weight** — over the observer's stance toward closures.

Pattern Space XYZ (embedding similarity, ADR 0015) and Closure Map axes remain
explicitly distinct; disagreement between the two grids is a sense-making signal.

## Phase 1 outcome (Weight thin vertical slice)

1. STFX Store Levers 1 & 2: typed per-closure signals (with structured ADR 0016
   rule IDs) and append-only ascriptions that never mutate `stfx.closure.v1`.
2. SynAxes Weight vector engine (`Provenance`, `Admissibility`,
   `Relational structure`) with Maximum ↔ Minimum poles and human override
   semantics that honour hard exclusion.
3. Clean 3D Pattern Space sandbox wired to live store signals/overrides with
   distinct visuals for provisional, human-ascribed, and hard-excluded closures.

## Phase 2 outcome (Multiplane Z)

1. Kernel base-$b$ addressing parity and Lever 3 batch/occupancy HTTP endpoints.
2. Multiplane camera rig with continuous Z dolly, hysteresis cross-fades, and
   CDCP four-entity chunking ranked by effective Weight.
3. Sandbox integration so Weight modulation and Z dolly operate together.

## Phase 3 outcome (Window of Overton & T)

1. Lever 4 `POST /closure/reanchor` returning `stfx.reanchor.v1` without mutating
   history.
2. Movable Window of Overton HUD; passive T scrub reveals Past/Future; committing
   relocation relocates Now via Lever 4.
3. Safe constellations vs forbidden nebulae stay tied to ADR 0016 / Audit Lens.

## Phase 4 outcome (Y, Proxistance, dual-grid)

1. Lever 5 `POST /closure/lineage` with `LineageEntry` / `twin_cells` (no negative
   depth; polarity mirror stays orthogonal).
2. Y stratification Distal/Deep from `ClosureOrientation`; unified `NavStance`
   and four Proxistance gestures.
3. Dual-grid modes `closure_map` / `pattern_space_xyz` / `dual_tension` with
   ghosted displacement vectors in one interactive sandbox.
