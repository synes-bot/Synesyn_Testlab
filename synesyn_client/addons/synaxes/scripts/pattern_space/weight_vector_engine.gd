@tool
extends RefCounted
## SynAxes Weight vector composition (ADR-003).
## Consumes stfx.closure_signals.v1; never lives in stfx_store / stfx_core.

class_name WeightVectorEngine

const POLICY_ID := "synaxes.weight_policy.v1"
const DEFAULT_ALPHA := 0.35
const LAMBDA_P := 0.35
const LAMBDA_A := 0.35
const LAMBDA_R := 0.30

const FACTOR_PROVENANCE := "provenance"
const FACTOR_ADMISSIBILITY := "admissibility"
const FACTOR_RELATIONAL := "relational"
const FACTOR_NONE := "none"

const VISUAL_PROVISIONAL := "provisional"
const VISUAL_HUMAN_ASCRIBED := "human_ascribed"
const VISUAL_HARD_EXCLUDED := "hard_excluded"


static func default_policy() -> Dictionary:
	return {
		"policy_id": POLICY_ID,
		"lambda": {
			"provenance": LAMBDA_P,
			"admissibility": LAMBDA_A,
			"relational": LAMBDA_R,
		},
		"relational_alpha": DEFAULT_ALPHA,
	}


const KIND_WEIGHT_OVERRIDE := "weight_override"
const KIND_QUARANTINE := "quarantine"
const MODE_HUMAN_OVERRIDE := "human_override"
const MODE_RELEASE_PROVISIONAL := "release_to_provisional"
const MODE_HUMAN_QUARANTINE := "human_quarantine"
const MODE_RELEASE_QUARANTINE := "release_from_quarantine"


static func compute_from_signals(
	signals: Dictionary,
	policy: Dictionary = {},
	active_ascription: Dictionary = {},
	human_quarantined: bool = false
) -> Dictionary:
	var profile: Dictionary = default_policy()
	if not policy.is_empty():
		for key in policy.keys():
			profile[key] = policy[key]

	var provenance: Dictionary = signals.get("provenance_signals", {}) if typeof(signals.get("provenance_signals", {})) == TYPE_DICTIONARY else {}
	var admissibility: Dictionary = signals.get("admissibility_signals", {}) if typeof(signals.get("admissibility_signals", {})) == TYPE_DICTIONARY else {}
	var relational: Dictionary = signals.get("relational_signals", {}) if typeof(signals.get("relational_signals", {})) == TYPE_DICTIONARY else {}

	var w_p: float = _compute_provenance(provenance)
	var adm: Dictionary = _compute_admissibility(admissibility)
	var w_a: float = float(adm.get("w_a", 0.0))
	var policy_eligible: bool = bool(adm.get("synthesis_eligible", false))
	## Human quarantine parks an otherwise admissible closure out of synthesis.
	var synthesis_eligible: bool = policy_eligible and not human_quarantined
	var w_r: float = _compute_relational(relational, float(profile.get("relational_alpha", DEFAULT_ALPHA)))

	var components := {
		"provenance": w_p,
		"admissibility": w_a,
		"relational": w_r,
	}

	var direction: Dictionary = _direction(components)
	var dominant_factor: String = str(direction.get("dominant_factor", FACTOR_NONE))
	var exclusion_dominant: bool = not synthesis_eligible

	var m_prov: float = 0.0
	if synthesis_eligible:
		var lambdas: Dictionary = profile.get("lambda", {}) if typeof(profile.get("lambda", {})) == TYPE_DICTIONARY else {}
		var lp: float = float(lambdas.get("provenance", LAMBDA_P))
		var la: float = float(lambdas.get("admissibility", LAMBDA_A))
		var lr: float = float(lambdas.get("relational", LAMBDA_R))
		m_prov = clampf((lp * w_p) + (la * w_a) + (lr * w_r), 0.0, 1.0)
	else:
		dominant_factor = FACTOR_NONE
		direction = {
			"d_p": 0.0,
			"d_a": 0.0,
			"d_r": 0.0,
			"dominant_factor": FACTOR_NONE,
		}

	var provisional := {
		"magnitude": m_prov,
		"components": components,
		"direction": {
			"provenance": float(direction.get("d_p", 0.0)),
			"admissibility": float(direction.get("d_a", 0.0)),
			"relational": float(direction.get("d_r", 0.0)),
		},
		"dominant_factor": dominant_factor,
		"policy_id": str(profile.get("policy_id", POLICY_ID)),
		"synthesis_eligible": synthesis_eligible,
		"exclusion_dominant": exclusion_dominant,
		"pole": _pole_label(m_prov),
	}

	var effective: Dictionary = _apply_ascription(
		provisional, active_ascription, synthesis_eligible, human_quarantined, policy_eligible
	)
	var visual_state: String = VISUAL_PROVISIONAL
	if not synthesis_eligible:
		visual_state = VISUAL_HARD_EXCLUDED
	elif bool(effective.get("has_human_override", false)):
		visual_state = VISUAL_HUMAN_ASCRIBED

	return {
		"closure_id": str(signals.get("closure_id", "")),
		"content_hash": str(signals.get("content_hash", "")),
		"provisional": provisional,
		"effective": effective,
		"visual_state": visual_state,
		"admissibility_verdict": str(admissibility.get("verdict", "")),
		"excluded_sources": admissibility.get("excluded_sources", []) if typeof(admissibility.get("excluded_sources", [])) == TYPE_ARRAY else [],
		"ascription_summary": signals.get("ascription_summary", {}) if typeof(signals.get("ascription_summary", {})) == TYPE_DICTIONARY else {},
		"can_override": synthesis_eligible,
		"policy_eligible": policy_eligible,
		"is_human_quarantined": human_quarantined and policy_eligible,
		"can_quarantine": policy_eligible and not human_quarantined,
		"can_release_quarantine": human_quarantined and policy_eligible,
	}


static func active_weight_override_from_ascriptions(ascriptions: Array) -> Dictionary:
	## Walk append-only history; latest person weight_override wins unless released.
	if ascriptions.is_empty():
		return {}
	var active: Dictionary = {}
	for item_any in ascriptions:
		if typeof(item_any) != TYPE_DICTIONARY:
			continue
		var item: Dictionary = item_any
		if str(item.get("kind", "")).strip_edges() != KIND_WEIGHT_OVERRIDE:
			continue
		var by: Dictionary = item.get("by", {}) if typeof(item.get("by", {})) == TYPE_DICTIONARY else {}
		if str(by.get("kind", "")).strip_edges() != "person":
			continue
		var payload: Dictionary = item.get("payload", {}) if typeof(item.get("payload", {})) == TYPE_DICTIONARY else {}
		var mode: String = str(payload.get("mode", "")).strip_edges()
		if mode == MODE_RELEASE_PROVISIONAL:
			active = {}
			continue
		active = {
			"ascription_id": str(item.get("ascription_id", "")),
			"by": by,
			"rationale": str(item.get("rationale", "")),
			"created_at": str(item.get("created_at", "")),
			"payload": payload,
			"mode": mode if not mode.is_empty() else MODE_HUMAN_OVERRIDE,
			"effective_magnitude": float(payload.get("effective_magnitude", payload.get("magnitude", 0.0))),
		}
	return active


static func is_human_quarantined_from_ascriptions(ascriptions: Array) -> bool:
	## Latest person quarantine ascription wins; release clears the park.
	if ascriptions.is_empty():
		return false
	var parked := false
	for item_any in ascriptions:
		if typeof(item_any) != TYPE_DICTIONARY:
			continue
		var item: Dictionary = item_any
		if str(item.get("kind", "")).strip_edges() != KIND_QUARANTINE:
			continue
		var by: Dictionary = item.get("by", {}) if typeof(item.get("by", {})) == TYPE_DICTIONARY else {}
		if str(by.get("kind", "")).strip_edges() != "person":
			continue
		var payload: Dictionary = item.get("payload", {}) if typeof(item.get("payload", {})) == TYPE_DICTIONARY else {}
		var mode: String = str(payload.get("mode", MODE_HUMAN_QUARANTINE)).strip_edges()
		if mode == MODE_RELEASE_QUARANTINE:
			parked = false
		else:
			parked = true
	return parked


static func build_override_payload(
	effective_magnitude: float,
	provisional: Dictionary,
	mode: String = MODE_HUMAN_OVERRIDE
) -> Dictionary:
	return {
		"effective_magnitude": clampf(effective_magnitude, 0.0, 1.0),
		"mode": mode,
		"provisional_snapshot": {
			"magnitude": float(provisional.get("magnitude", 0.0)),
			"components": provisional.get("components", {}),
			"dominant_factor": str(provisional.get("dominant_factor", FACTOR_NONE)),
			"policy_id": str(provisional.get("policy_id", POLICY_ID)),
		},
	}


static func build_quarantine_payload(mode: String = MODE_HUMAN_QUARANTINE) -> Dictionary:
	return {"mode": mode}


static func _compute_provenance(provenance: Dictionary) -> float:
	var chain_complete: bool = bool(provenance.get("chain_complete", false))
	var human_committed: bool = bool(provenance.get("human_committed", false))
	var verified: int = int(provenance.get("verified_source_hash_count", 0))
	var resolved: Array = provenance.get("resolved_source_ids", []) if typeof(provenance.get("resolved_source_ids", [])) == TYPE_ARRAY else []
	var missing: Array = provenance.get("missing_source_ids", []) if typeof(provenance.get("missing_source_ids", [])) == TYPE_ARRAY else []
	var denom: int = maxi(1, resolved.size() + missing.size())
	var r_hash: float = float(verified) / float(denom)
	if human_committed and resolved.is_empty() and missing.is_empty():
		r_hash = 0.5
	var w_p: float = 0.0
	if chain_complete:
		w_p += 0.40
	if human_committed:
		w_p += 0.30
	w_p += 0.30 * r_hash
	return clampf(w_p, 0.0, 1.0)


static func _compute_admissibility(admissibility: Dictionary) -> Dictionary:
	var verdict: String = str(admissibility.get("verdict", "")).strip_edges()
	if verdict == "admissible":
		return {"w_a": 1.0, "synthesis_eligible": true}
	if verdict == "unverified":
		return {"w_a": 0.5, "synthesis_eligible": true}
	if verdict == "excluded" or verdict == "uncertain_excluded":
		return {"w_a": 0.0, "synthesis_eligible": false}
	# Unknown / missing verdict: fail safe to unverified-eligible.
	return {"w_a": 0.5, "synthesis_eligible": true}


static func _compute_relational(relational: Dictionary, alpha: float) -> float:
	var connected_closures: Array = relational.get("connected_closure_ids", []) if typeof(relational.get("connected_closure_ids", [])) == TYPE_ARRAY else []
	var shared_sources: Array = relational.get("shared_source_closure_ids", []) if typeof(relational.get("shared_source_closure_ids", [])) == TYPE_ARRAY else []
	var connected_chunks: Array = relational.get("connected_chunk_ids", []) if typeof(relational.get("connected_chunk_ids", [])) == TYPE_ARRAY else []
	var connected_memories: Array = relational.get("connected_memory_ids", []) if typeof(relational.get("connected_memory_ids", [])) == TYPE_ARRAY else []
	var d_eff: float = (
		1.0 * float(connected_closures.size())
		+ 0.5 * float(shared_sources.size())
		+ 0.25 * float(connected_chunks.size() + connected_memories.size())
	)
	if d_eff <= 0.0:
		return 0.0
	var a: float = alpha if alpha > 0.0 else DEFAULT_ALPHA
	return clampf(1.0 - exp(-a * d_eff), 0.0, 1.0)


static func _direction(components: Dictionary) -> Dictionary:
	var w_p: float = float(components.get("provenance", 0.0))
	var w_a: float = float(components.get("admissibility", 0.0))
	var w_r: float = float(components.get("relational", 0.0))
	var total: float = w_p + w_a + w_r
	if total <= 0.0:
		return {
			"d_p": 0.0,
			"d_a": 0.0,
			"d_r": 0.0,
			"dominant_factor": FACTOR_NONE,
		}
	var dominant: String = FACTOR_PROVENANCE
	var best: float = w_p
	if w_a > best:
		best = w_a
		dominant = FACTOR_ADMISSIBILITY
	if w_r > best:
		dominant = FACTOR_RELATIONAL
	return {
		"d_p": w_p / total,
		"d_a": w_a / total,
		"d_r": w_r / total,
		"dominant_factor": dominant,
	}


static func _apply_ascription(
	provisional: Dictionary,
	active_ascription: Dictionary,
	synthesis_eligible: bool,
	human_quarantined: bool = false,
	policy_eligible: bool = true
) -> Dictionary:
	var m_prov: float = float(provisional.get("magnitude", 0.0))
	if not synthesis_eligible:
		var reason: String = "hard_excluded_adr_0016"
		if human_quarantined and policy_eligible:
			reason = "human_quarantine"
		return {
			"magnitude": 0.0,
			"has_human_override": false,
			"override_delta": 0.0,
			"ascription_id": "",
			"mode": "",
			"pole": _pole_label(0.0),
			"rejected_reason": reason,
		}
	if active_ascription.is_empty():
		return {
			"magnitude": m_prov,
			"has_human_override": false,
			"override_delta": 0.0,
			"ascription_id": "",
			"mode": "",
			"pole": _pole_label(m_prov),
			"rejected_reason": "",
		}
	var m_eff: float = clampf(float(active_ascription.get("effective_magnitude", m_prov)), 0.0, 1.0)
	return {
		"magnitude": m_eff,
		"has_human_override": true,
		"override_delta": m_eff - m_prov,
		"ascription_id": str(active_ascription.get("ascription_id", "")),
		"mode": str(active_ascription.get("mode", "human_override")),
		"by": active_ascription.get("by", {}),
		"rationale": str(active_ascription.get("rationale", "")),
		"created_at": str(active_ascription.get("created_at", "")),
		"pole": _pole_label(m_eff),
		"rejected_reason": "",
	}


static func _pole_label(magnitude: float) -> String:
	if magnitude >= 0.999:
		return "Maximum"
	if magnitude <= 0.001:
		return "Minimum"
	return "between"
