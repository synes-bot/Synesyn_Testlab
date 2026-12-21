@tool
extends RefCounted
## Y-axis stratification Distal/Ọ̀run ↔ Deep/Ayé (ADR-0038).
## Reads quadrant definitions only from ClosureOrientation (ADR 0017/0020).
## Deep stratum uses Lever 5 lineage — never fake negative depth.

class_name YAxisStratifier

const ClosureOrientationScript = preload(
	"res://addons/synesyn_core/scripts/closure_orientation.gd"
)

const STRATUM_DISTAL := "distal"
const STRATUM_DEEP := "deep"
const STRATUM_HORIZON := "horizon"


static func stratum_from_quadrant(quadrant_id: String) -> String:
	var q: String = String(quadrant_id).strip_edges().to_upper()
	if q == "A" or q == "B":
		return STRATUM_DISTAL
	if q == "C" or q == "D":
		return STRATUM_DEEP
	return STRATUM_HORIZON


static func y_from_quadrant(quadrant_id: String) -> float:
	## Distal > 0 (Ọ̀run), Deep < 0 (Ayé), untagged = 0.
	var stratum: String = stratum_from_quadrant(quadrant_id)
	if stratum == STRATUM_DISTAL:
		return 0.75
	if stratum == STRATUM_DEEP:
		return -0.75
	return 0.0


static func y_from_orientation(orientation: Dictionary) -> float:
	var quadrant_id: String = str(orientation.get("quadrant", "")).strip_edges()
	if quadrant_id.is_empty():
		# Accept machine label fallback.
		var label: String = str(orientation.get("label", "")).strip_edges()
		for q in ClosureOrientationScript.QUADRANTS:
			if str(ClosureOrientationScript.LABEL_BY_QUADRANT.get(q, "")) == label:
				quadrant_id = q
				break
	return y_from_quadrant(quadrant_id)


static func canonical_quadrant_meta(quadrant_id: String) -> Dictionary:
	## Always read display vocabulary from ClosureOrientation — never duplicate.
	var q: String = String(quadrant_id).strip_edges().to_upper()
	if not ClosureOrientationScript.QUADRANTS.has(q):
		return {
			"quadrant": "",
			"label": "",
			"display": "",
			"plain": "",
			"map_version": ClosureOrientationScript.MAP_VERSION,
			"stratum": STRATUM_HORIZON,
			"y": 0.0,
		}
	return {
		"quadrant": q,
		"label": str(ClosureOrientationScript.LABEL_BY_QUADRANT.get(q, "")),
		"display": str(ClosureOrientationScript.DISPLAY_BY_QUADRANT.get(q, "")),
		"plain": str(ClosureOrientationScript.PLAIN_BY_QUADRANT.get(q, "")),
		"map_version": ClosureOrientationScript.MAP_VERSION,
		"stratum": stratum_from_quadrant(q),
		"y": y_from_quadrant(q),
	}


static func place_on_y_axis(closures: Array) -> Array:
	## {closure_id, y, stratum, quadrant, lineage_depth}
	var rows: Array = []
	for item_any in closures:
		if typeof(item_any) != TYPE_DICTIONARY:
			continue
		var item: Dictionary = item_any
		var cid: String = str(item.get("closure_id", "")).strip_edges()
		if cid.is_empty():
			continue
		var orientation: Dictionary = item.get("orientation", {}) if typeof(item.get("orientation", {})) == TYPE_DICTIONARY else {}
		if orientation.is_empty() and item.has("quadrant"):
			orientation = {"quadrant": item.get("quadrant", "")}
		var y_val: float = y_from_orientation(orientation)
		var lineage_steps: Array = item.get("lineage_steps", []) if typeof(item.get("lineage_steps", [])) == TYPE_ARRAY else []
		# Deep nesting from lineage deepens Y further without negative STFX depth.
		if y_val < 0.0 and lineage_steps.size() > 0:
			y_val = clampf(y_val - 0.05 * float(lineage_steps.size()), -1.0, 0.0)
		elif y_val == 0.0 and lineage_steps.size() > 1:
			y_val = clampf(-0.15 * float(lineage_steps.size() - 1), -1.0, 0.0)
		rows.append({
			"closure_id": cid,
			"y": y_val,
			"stratum": _stratum_label(y_val),
			"quadrant": str(orientation.get("quadrant", "")),
			"lineage_depth": lineage_steps.size(),
		})
	return rows


static func lineage_request(
	row_addr: Array,
	col_addr: Array,
	seed_spec: Dictionary,
	include_twins: bool = true
) -> Dictionary:
	## Hub POST /closure/lineage body — never sends negative depth.
	return {
		"row_addr": row_addr.duplicate(),
		"col_addr": col_addr.duplicate(),
		"include_twins": include_twins,
		"pm1": true,
		"lexicon": str(seed_spec.get("lexicon", "ifa_odu")),
		"family": str(seed_spec.get("family", "primary")),
		"depth": maxi(0, int(seed_spec.get("depth", 3))),
	}


static func _stratum_label(y_val: float) -> String:
	if y_val < -0.02:
		return STRATUM_DEEP
	if y_val > 0.02:
		return STRATUM_DISTAL
	return STRATUM_HORIZON
