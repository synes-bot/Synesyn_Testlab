@tool
extends RefCounted
## Multiplane camera rig for Z dolly zoom (ADR-0036 / uploaded ADR-004).
## Maps continuous z_scale [0 Singular .. 1 Manifold] onto discrete snap planes
## with hysteresis so LOD strata do not strobe at boundaries.

class_name MultiplaneCameraRig

signal focal_plane_changed(plane_idx: int, z_scale: float)
signal dolly_updated(z_scale: float, blend_tau: float, level_lo: int, level_hi: int)

const DEFAULT_PLANE_COUNT := 5
const DEFAULT_HYSTERESIS := 0.08
const DEFAULT_DOLLY_SPEED := 0.045

var plane_count: int = DEFAULT_PLANE_COUNT
var hysteresis: float = DEFAULT_HYSTERESIS
var dolly_speed: float = DEFAULT_DOLLY_SPEED

var z_scale: float = 0.55
var target_z: float = 0.55
var snap_plane_index: int = 2
var _locked_plane: int = -1


func configure(plane_count_in: int = DEFAULT_PLANE_COUNT, hysteresis_in: float = DEFAULT_HYSTERESIS) -> void:
	plane_count = maxi(2, plane_count_in)
	hysteresis = clampf(hysteresis_in, 0.0, 0.4)
	_sync_plane_from_z(true)


func set_z_scale(value: float, *, emit_signal_now: bool = true) -> void:
	target_z = clampf(value, 0.0, 1.0)
	z_scale = target_z
	_sync_plane_from_z(emit_signal_now)


func nudge_dolly(delta_z: float) -> void:
	target_z = clampf(target_z + delta_z, 0.0, 1.0)


func lock_plane(plane_idx: int) -> void:
	_locked_plane = clampi(plane_idx, 0, plane_count - 1)
	snap_plane_index = _locked_plane
	# Map locked plane to Z centre of that stratum.
	var u_center: float = float(_locked_plane) + 0.5
	target_z = 1.0 - (u_center / float(plane_count))
	z_scale = target_z
	focal_plane_changed.emit(snap_plane_index, z_scale)


func unlock_plane() -> void:
	_locked_plane = -1


func tick(delta: float) -> Dictionary:
	if absf(target_z - z_scale) > 0.0001:
		var step: float = clampf(dolly_speed * maxf(delta, 0.016) * 60.0, 0.0, 1.0)
		z_scale = lerpf(z_scale, target_z, step)
	_sync_plane_from_z(true)
	return continuous_to_discrete()


func continuous_to_discrete() -> Dictionary:
	## u = (1 - z) * K brackets adjacent STFX levels with blend tau.
	var k: float = float(maxi(plane_count - 1, 1))
	var u: float = (1.0 - z_scale) * k
	var level_lo: int = clampi(int(floor(u)), 0, plane_count - 1)
	var level_hi: int = clampi(int(ceil(u)), 0, plane_count - 1)
	var tau: float = clampf(u - float(level_lo), 0.0, 1.0)
	return {
		"z_scale": z_scale,
		"u": u,
		"level_lo": level_lo,
		"level_hi": level_hi,
		"blend_tau": tau,
		"snap_plane_index": snap_plane_index,
		"pole": pole_label(),
	}


func pole_label() -> String:
	if z_scale <= 0.02:
		return "Singular"
	if z_scale >= 0.98:
		return "Manifold"
	return "between"


func plane_opacity(plane_idx: int) -> float:
	## Active plane crisp; neighbours haze; farther dissolve.
	var discrete: Dictionary = continuous_to_discrete()
	var u: float = float(discrete.get("u", 0.0))
	var dist: float = absf(float(plane_idx) - u)
	if dist < 0.5:
		return 1.0
	if dist < 1.5:
		return clampf(1.0 - (dist - 0.5), 0.15, 0.85)
	return 0.0


func should_salience_bleed(effective_magnitude: float, plane_delta: int) -> bool:
	## High-weight closures remain visible ±1 stratum away.
	if effective_magnitude < 0.80:
		return false
	return absi(plane_delta) <= 1


func attenuation_for_low_weight(effective_magnitude: float, plane_delta: int) -> float:
	if absi(plane_delta) == 0:
		return 1.0
	if effective_magnitude <= 0.05:
		return 0.0
	return clampf(1.0 - (absf(float(plane_delta)) * (1.0 - effective_magnitude)), 0.0, 1.0)


func _sync_plane_from_z(emit_now: bool) -> void:
	if _locked_plane >= 0:
		if snap_plane_index != _locked_plane:
			snap_plane_index = _locked_plane
			if emit_now:
				focal_plane_changed.emit(snap_plane_index, z_scale)
		dolly_updated.emit(z_scale, float(continuous_to_discrete().get("blend_tau", 0.0)),
			int(continuous_to_discrete().get("level_lo", 0)),
			int(continuous_to_discrete().get("level_hi", 0)))
		return
	var discrete: Dictionary = continuous_to_discrete()
	var u: float = float(discrete.get("u", 0.0))
	var candidate: int = clampi(int(round(u)), 0, plane_count - 1)
	if candidate != snap_plane_index:
		var boundary: float = float(snap_plane_index) + (0.5 if candidate > snap_plane_index else -0.5)
		if absf(u - boundary) >= hysteresis or absi(candidate - snap_plane_index) > 1:
			snap_plane_index = candidate
			if emit_now:
				focal_plane_changed.emit(snap_plane_index, z_scale)
	if emit_now:
		dolly_updated.emit(
			z_scale,
			float(discrete.get("blend_tau", 0.0)),
			int(discrete.get("level_lo", 0)),
			int(discrete.get("level_hi", 0))
		)
