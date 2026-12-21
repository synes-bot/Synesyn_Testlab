# 0034 — STFX Store signal read and ascription levers

- **Status:** Accepted (Phase 1: Levers 1 & 2)
- **Date:** 2026-12-21
- **Area:** hub / STFX Store
- **Relates to:** ADR 0016, ADR 0033, ADR 0035

## Context

Per ADR 0033, SynAxes needs domain-neutral raw signals and immutable override
storage without scraping store files or mutating `stfx.closure.v1`. Existing
routes expose commit/list/retrieve but not per-closure provenance,
structured ADR 0016 reasons, relational adjacency, or append-only ascriptions.

## Decision

### Lever 1 — Typed per-closure raw-signal read API

- `GET /stfx-store/closures/{closure_id}/signals`
- `POST /stfx-store/closures/signals/batch`
- Derived schema: `stfx.closure_signals.v1` with
  `provenance_signals`, `admissibility_signals` (including structured
  `ADM_*` rule IDs), `relational_signals`, and `ascription_summary`.
- Companion `classify_source_structured()`; `classify_source()` and
  `gate_selected_candidates()` remain authoritative and unchanged
  (`leakage = 0.0`).

### Lever 2 — Append-only ascription / weight_override audit hook

- Storage: `stfx_store/ascriptions/{closure_id}/{ascription_id}.json`
- Schema: `stfx.ascription.v1` pins `target_closure_id` + `target_content_hash`
- `POST/GET /stfx-store/closures/{closure_id}/ascriptions`
- Envelope validated by the store; `payload` is consumer-owned JSON
- Never mutates `stfx.closure.v1` or breaks existing content hashes

Levers 3–5 (batch addressing, re-anchoring, inward lineage) remain deferred
until Z/T/Y navigation work.

## Consequences

- Additive, backward-compatible store surface for SynAxes Weight composition.
- Zero SynAxes vocabulary in STFX (no Weight formulas, quadrants, or Proxistance).
- Structured exclusion reasons enable an opt-in Audit Lens without silent leakage.
