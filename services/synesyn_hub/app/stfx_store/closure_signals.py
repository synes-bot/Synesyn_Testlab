"""Typed per-closure raw-signal derivation (ADR-002 Lever 1).

Domain-neutral: no Weight math, Closure Map axes, or SynAxes vocabulary.
"""

from __future__ import annotations

from typing import Any, Dict, List, Optional

from .admissibility import (
	RULE_CATEGORY_FORBIDDEN,
	RULE_CATEGORY_UNCERTAIN,
	classify_source_structured,
	normalize_admissibility_config,
	policy_description,
)
from .records import utc_now
from .schemas import CLOSURE_SIGNALS_SCHEMA


def _as_str_list(value: Any) -> List[str]:
	if not isinstance(value, list):
		return []
	out: List[str] = []
	seen: set[str] = set()
	for item in value:
		text = str(item or "").strip()
		if text and text not in seen:
			out.append(text)
			seen.add(text)
	return out


def _selected_counts(selected: Dict[str, Any]) -> Dict[str, int]:
	keys = ("source_ids", "chunk_ids", "memory_ids", "artifact_ids", "item_ids", "pattern_ids")
	return {key: len(_as_str_list(selected.get(key, []))) for key in keys}


def _kind_for_id(
	entity_id: str,
	closure_ids: set[str],
	chunk_ids: set[str],
	memory_ids: set[str],
) -> str:
	if entity_id in closure_ids:
		return "closure"
	if entity_id in chunk_ids:
		return "chunk"
	if entity_id in memory_ids:
		return "memory"
	if entity_id.startswith("clo_"):
		return "closure"
	if entity_id.startswith("chk_"):
		return "chunk"
	if entity_id.startswith("mem_"):
		return "memory"
	return "unknown"


def build_provenance_signals(
	closure: Dict[str, Any],
	sources_by_id: Dict[str, Dict[str, Any]],
) -> Dict[str, Any]:
	selected = closure.get("selected", {}) if isinstance(closure.get("selected", {}), dict) else {}
	human_commit = closure.get("human_commit", {}) if isinstance(closure.get("human_commit", {}), dict) else {}
	provenance = closure.get("provenance", {}) if isinstance(closure.get("provenance", {}), dict) else {}

	requested_source_ids = _as_str_list(selected.get("source_ids", []))
	resolved_source_ids: List[str] = []
	missing_source_ids: List[str] = []
	verified_source_hash_count = 0

	for source_id in requested_source_ids:
		source = sources_by_id.get(source_id)
		if source is None:
			missing_source_ids.append(source_id)
			continue
		resolved_source_ids.append(source_id)
		if str(source.get("content_hash", "")).strip():
			verified_source_hash_count += 1

	committed_by = str(human_commit.get("committed_by", "")).strip()
	commit_decision = str(human_commit.get("decision", "")).strip()
	human_committed = bool(committed_by) or commit_decision in {"commit", "accept", "gate"}

	return {
		"produced_by": str(provenance.get("produced_by", "")).strip(),
		"created_at": str(closure.get("created_at", "")).strip(),
		"updated_at": str(closure.get("updated_at", "")).strip(),
		"human_committed": human_committed,
		"committed_by": committed_by,
		"commit_decision": commit_decision,
		"ui_closure_artifact_id": str(human_commit.get("ui_closure_artifact_id", "")).strip(),
		"selected_counts": _selected_counts(selected),
		"resolved_source_ids": resolved_source_ids,
		"missing_source_ids": missing_source_ids,
		"verified_source_hash_count": verified_source_hash_count,
		"chain_complete": len(missing_source_ids) == 0,
	}


def build_admissibility_signals(
	closure: Dict[str, Any],
	sources_by_id: Dict[str, Dict[str, Any]],
	cfg: Dict[str, Any],
) -> Dict[str, Any]:
	cfg = normalize_admissibility_config(cfg)
	selected = closure.get("selected", {}) if isinstance(closure.get("selected", {}), dict) else {}
	source_ids = _as_str_list(selected.get("source_ids", []))
	gate_enabled = bool(cfg.get("enabled", False))

	admissible_source_ids: List[str] = []
	excluded_sources: List[Dict[str, Any]] = []
	has_forbidden = False
	has_uncertain = False

	for source_id in source_ids:
		source = sources_by_id.get(source_id)
		verdict = classify_source_structured(source, cfg, source_id=source_id)
		if not gate_enabled:
			# Gate off: still report structured reasons for audit, but do not exclude.
			if verdict["is_forbidden"]:
				excluded_sources.append({
					"source_id": source_id,
					"rule_id": verdict.get("rule_id"),
					"rule_category": verdict.get("rule_category"),
					"matched_value": verdict.get("matched_value", ""),
					"reason": verdict.get("reason", ""),
					"informational": True,
				})
			else:
				admissible_source_ids.append(source_id)
			continue

		if verdict["is_forbidden"]:
			excluded_sources.append({
				"source_id": source_id,
				"rule_id": verdict.get("rule_id"),
				"rule_category": verdict.get("rule_category"),
				"matched_value": verdict.get("matched_value", ""),
				"reason": verdict.get("reason", ""),
			})
			category = str(verdict.get("rule_category", "") or "")
			if category == RULE_CATEGORY_FORBIDDEN:
				has_forbidden = True
			elif category == RULE_CATEGORY_UNCERTAIN:
				has_uncertain = True
		else:
			admissible_source_ids.append(source_id)

	if not gate_enabled:
		verdict_label = "unverified"
	elif not source_ids:
		verdict_label = "unverified"
	elif has_forbidden:
		verdict_label = "excluded"
	elif has_uncertain:
		verdict_label = "uncertain_excluded"
	elif excluded_sources:
		# Gate on with only informational exclusions should not happen; fall safe.
		verdict_label = "excluded"
	else:
		verdict_label = "admissible"

	return {
		"gate_enabled": gate_enabled,
		"verdict": verdict_label,
		"provably_faithful": True,
		"leakage": 0.0,
		"method": "hard_provenance_filter" if gate_enabled else "gate_disabled",
		"policy": policy_description(cfg),
		"evaluated_source_count": len(source_ids),
		"admissible_source_ids": admissible_source_ids,
		"excluded_sources": excluded_sources,
	}


def build_relational_signals(
	closure: Dict[str, Any],
	relation_index: Dict[str, Any],
	closures: List[Dict[str, Any]],
	chunk_ids: Optional[set[str]] = None,
	memory_ids: Optional[set[str]] = None,
) -> Dict[str, Any]:
	closure_id = str(closure.get("closure_id", "")).strip()
	edges_raw = relation_index.get("edges", []) if isinstance(relation_index.get("edges", []), list) else []
	reverse = relation_index.get("reverse", {}) if isinstance(relation_index.get("reverse", {}), dict) else {}

	closure_id_set = {
		str(item.get("closure_id", "")).strip()
		for item in closures
		if str(item.get("closure_id", "")).strip()
	}
	chunk_id_set = set(chunk_ids or set())
	memory_id_set = set(memory_ids or set())

	outbound: List[Dict[str, Any]] = []
	inbound: List[Dict[str, Any]] = []
	by_relation_type: Dict[str, int] = {}
	connected_closure_ids: List[str] = []
	connected_chunk_ids: List[str] = []
	connected_memory_ids: List[str] = []
	seen_closure: set[str] = set()
	seen_chunk: set[str] = set()
	seen_memory: set[str] = set()

	for edge in edges_raw:
		if not isinstance(edge, dict):
			continue
		from_id = str(edge.get("from", "")).strip()
		to_id = str(edge.get("to", "")).strip()
		rel_type = str(edge.get("type", "")).strip().lower()
		if not from_id or not to_id or not rel_type:
			continue

		if from_id == closure_id:
			outbound.append({
				"from": from_id,
				"to": to_id,
				"type": rel_type,
				"direction": "outbound",
				"from_kind": str(edge.get("from_kind", "closure") or "closure"),
				"rationale": str(edge.get("rationale", "")),
			})
			by_relation_type[rel_type] = by_relation_type.get(rel_type, 0) + 1
			kind = _kind_for_id(to_id, closure_id_set, chunk_id_set, memory_id_set)
			if kind == "closure" and to_id not in seen_closure and to_id != closure_id:
				connected_closure_ids.append(to_id)
				seen_closure.add(to_id)
			elif kind == "chunk" and to_id not in seen_chunk:
				connected_chunk_ids.append(to_id)
				seen_chunk.add(to_id)
			elif kind == "memory" and to_id not in seen_memory:
				connected_memory_ids.append(to_id)
				seen_memory.add(to_id)

		if to_id == closure_id:
			inbound.append({
				"from": from_id,
				"to": to_id,
				"type": rel_type,
				"direction": "inbound",
				"from_kind": str(edge.get("from_kind", "") or _kind_for_id(from_id, closure_id_set, chunk_id_set, memory_id_set)),
				"rationale": str(edge.get("rationale", "")),
			})
			by_relation_type[rel_type] = by_relation_type.get(rel_type, 0) + 1
			kind = _kind_for_id(from_id, closure_id_set, chunk_id_set, memory_id_set)
			if kind == "closure" and from_id not in seen_closure and from_id != closure_id:
				connected_closure_ids.append(from_id)
				seen_closure.add(from_id)
			elif kind == "chunk" and from_id not in seen_chunk:
				connected_chunk_ids.append(from_id)
				seen_chunk.add(from_id)
			elif kind == "memory" and from_id not in seen_memory:
				connected_memory_ids.append(from_id)
				seen_memory.add(from_id)

	# Shared-source overlap across closures (typed relational adjacency).
	selected = closure.get("selected", {}) if isinstance(closure.get("selected", {}), dict) else {}
	own_sources = set(_as_str_list(selected.get("source_ids", [])))
	shared_source_closure_ids: List[str] = []
	if own_sources:
		for other in closures:
			other_id = str(other.get("closure_id", "")).strip()
			if not other_id or other_id == closure_id:
				continue
			other_selected = other.get("selected", {}) if isinstance(other.get("selected", {}), dict) else {}
			other_sources = set(_as_str_list(other_selected.get("source_ids", [])))
			if own_sources.intersection(other_sources):
				shared_source_closure_ids.append(other_id)

	# Include reverse-index neighbors that may not appear as typed edges yet.
	for neighbor in reverse.get(closure_id, []) if isinstance(reverse.get(closure_id, []), list) else []:
		neighbor_id = str(neighbor or "").strip()
		if not neighbor_id or neighbor_id == closure_id:
			continue
		kind = _kind_for_id(neighbor_id, closure_id_set, chunk_id_set, memory_id_set)
		if kind == "closure" and neighbor_id not in seen_closure:
			connected_closure_ids.append(neighbor_id)
			seen_closure.add(neighbor_id)

	out_degree = len(outbound)
	in_degree = len(inbound)
	return {
		"out_degree": out_degree,
		"in_degree": in_degree,
		"outbound": outbound,
		"inbound": inbound,
		"total_degree": out_degree + in_degree,
		"by_relation_type": by_relation_type,
		"connected_closure_ids": connected_closure_ids,
		"connected_chunk_ids": connected_chunk_ids,
		"connected_memory_ids": connected_memory_ids,
		"shared_source_closure_ids": shared_source_closure_ids,
		"edges": outbound + inbound,
	}


def build_ascription_summary(ascriptions: List[Dict[str, Any]]) -> Dict[str, Any]:
	if not ascriptions:
		return {
			"count": 0,
			"latest_ascription_id": None,
			"latest_kind": None,
			"latest_by": None,
			"latest_created_at": None,
		}
	latest = ascriptions[-1]
	by = latest.get("by", {}) if isinstance(latest.get("by", {}), dict) else {}
	return {
		"count": len(ascriptions),
		"latest_ascription_id": str(latest.get("ascription_id", "")).strip() or None,
		"latest_kind": str(latest.get("kind", "")).strip() or None,
		"latest_by": {
			"kind": str(by.get("kind", "")).strip(),
			"id": str(by.get("id", "")).strip(),
			"label": str(by.get("label", "")).strip(),
		},
		"latest_created_at": str(latest.get("created_at", "")).strip() or None,
	}


def build_closure_signals(
	closure: Dict[str, Any],
	*,
	sources_by_id: Dict[str, Dict[str, Any]],
	relation_index: Dict[str, Any],
	closures: List[Dict[str, Any]],
	ascriptions: List[Dict[str, Any]],
	admissibility_cfg: Dict[str, Any],
	chunk_ids: Optional[set[str]] = None,
	memory_ids: Optional[set[str]] = None,
) -> Dict[str, Any]:
	return {
		"schema": CLOSURE_SIGNALS_SCHEMA,
		"closure_id": str(closure.get("closure_id", "")).strip(),
		"content_hash": str(closure.get("content_hash", "")).strip(),
		"evaluated_at": utc_now(),
		"provenance_signals": build_provenance_signals(closure, sources_by_id),
		"admissibility_signals": build_admissibility_signals(closure, sources_by_id, admissibility_cfg),
		"relational_signals": build_relational_signals(
			closure,
			relation_index,
			closures,
			chunk_ids=chunk_ids,
			memory_ids=memory_ids,
		),
		"ascription_summary": build_ascription_summary(ascriptions),
	}
