# PRD: SynAxes Four-Axis Closure Map Navigational System

**Status:** Draft (Phase 1 Weight + Phase 2 multiplane Z in progress)  
**Date:** 2026-12-21  
**ADRs:** [0033](../architectural-decisions/0033-synaxes-stfx-lever-boundary.md),
[0034](../architectural-decisions/0034-stfx-store-signal-and-ascription-levers.md),
[0035](../architectural-decisions/0035-synaxes-weight-vector-and-overrides.md),
[0036](../architectural-decisions/0036-multiplane-snaps-and-z-zoom.md)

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

Later phases add the movable Window of Overton (T/Y) and cross-axis Proxistance
without collapsing the dual-grid.
