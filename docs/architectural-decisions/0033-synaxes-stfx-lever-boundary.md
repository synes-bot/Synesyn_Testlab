# 0033 — SynAxes vs STFX architectural boundary (levers vs mechanisms)

- **Status:** Accepted
- **Date:** 2026-12-21
- **Area:** hub / SynAxes / STFX Store
- **Relates to:** ADR 0015, ADR 0016, ADR 0026, ADR 0032; companion ADRs 0034–0035

## Context

The Closure Map navigational system uses four axes — **T** (Past ↔ Future),
**Y** (Distal ↔ Deep), **Z** (Singular ↔ Manifold), and **Weight**
(Maximum ↔ Minimum) — plus multiplane snaps, a movable Window of Overton, and
cross-axis Proxistance. An audit of STFX (`stfx_core`, `.stfx` / `mapper@1`,
`stfx_store`) showed that Weight and the navigation primitives are only
partially covered by raw provenance metadata, the ADR 0016 gate, and flat
retrieval scoring.

The design question: should missing navigational capabilities be absorbed into
STFX as internal mechanisms, or exposed as low-level levers that SynAxes
composes?

## Decision

**STFX exposes domain-neutral API levers; SynAxes composes navigational
mechanisms.**

STFX remains a pure, deterministic, domain-independent expansion algebra and
immutable audit store. Situated navigation, scoring policies, and spatial UI
choreography live in SynAxes.

Five low-level levers are specified in ADR 0034. The Weight-axis thin vertical
slice (ADR 0035) implements Levers 1 and 2 first.

## Consequences

- Preserves STFX determinism, zero-UI-dependency, and multi-consumer reuse.
- Keeps `.stfxl` / `stfx.closure.v1` hashes immutable while SynAxes scoring and
  human overrides evolve independently.
- Requires clean bridge contracts (typed signal reads, append-only ascriptions,
  later batch addressing) so the separation does not become a latency bottleneck.
