"""
closure.service
===============

SynAxes-facing closure service. A thin, stateless wrapper over the shared
``stfx_core`` kernel that exposes the closure-algebra operations as the
Hub's canonical "latent reality engine" surface:

	field()         -> the un-collapsed superposition (UNCERTAINTY)
	collapse()      -> a determinate, provenanced pattern (the manifestation event)
	twin()          -> the Ìbejì complement (NEIGHBOURHOOD / decentering)
	neighbourhood() -> Hamming neighbours

Seeds may be supplied directly (a 4x4 binary matrix) or resolved from a
pluggable lexicon (e.g. the Ifá/Odù binding). The kernel itself is
culture-neutral; lexicons live here at the binding layer.
"""

from __future__ import annotations

import time
from typing import Any, Dict, List, Optional, Sequence

from ..stfx_core import (
	CDCPState,
	IFA_ODU,
	Lexicon,
	Seed,
	cell_at_address,
	field_cells_batch,
	index_to_address,
	lineage_at_address,
	occupancy_prefix_window,
	twin_cells,
)


# Registry of available lexicons (bindings). Add new paradigms here without
# touching the kernel.
LEXICONS: Dict[str, Lexicon] = {IFA_ODU.name: IFA_ODU}


def resolve_seed(
	seed_matrix: Optional[Sequence[Sequence[int]]] = None,
	lexicon: str = "",
	family: str = "",
	symbols: Optional[Sequence[str]] = None,
) -> Seed:
	"""Resolve a Seed from an explicit matrix or a lexicon family/symbols."""
	if seed_matrix:
		return Seed.from_signatures(seed_matrix)
	lex = LEXICONS.get(str(lexicon or "").strip().lower())
	if lex is None:
		raise KeyError(f"unknown lexicon: {lexicon!r} (have: {sorted(LEXICONS)})")
	if symbols:
		return lex.seed_from_symbols(symbols)
	if family:
		try:
			return lex.seed(str(family).strip().lower())
		except KeyError:
			raise KeyError(f"unknown family {family!r} in lexicon {lex.name!r}")
	raise ValueError("provide seed_matrix, or lexicon+family, or lexicon+symbols")


def _seed_info(seed: Seed) -> Dict[str, Any]:
	return {
		"labels": list(seed.labels),
		"matrix": seed.as_list(),
		"fingerprint": seed.fingerprint(),
		"density": seed.density,
	}


class ClosureService:
	"""Stateless closure-algebra operations over the shared kernel."""

	def list_lexicons(self) -> Dict[str, Any]:
		return {
			"ok": True,
			"lexicons": [
				{
					"name": lex.name,
					"families": {fam: list(syms) for fam, syms in lex.families.items()},
					"symbols": sorted(lex.signatures.keys()),
					"notes": lex.notes,
				}
				for lex in LEXICONS.values()
			],
		}

	def field(self, seed: Seed, depth: int = 3) -> Dict[str, Any]:
		state = CDCPState(seed=seed, depth=int(depth))
		payload = state.payload()
		payload.update({
			"ok": True,
			"seed": _seed_info(seed),
			"depth": int(depth),
			"theorems": state.verify_theorems(),
		})
		return payload

	def collapse(self, seed: Seed, index: int, depth: int = 3) -> Dict[str, Any]:
		state = CDCPState(seed=seed, depth=int(depth))
		row, record = state.collapse(int(index))
		return {
			"ok": True,
			"seed": _seed_info(seed),
			"depth": int(depth),
			"index": record.index,
			"pattern": [int(v) for v in row.tolist()],
			"provenance": record.as_provenance(),
			"recipe": record.recipe(),
		}

	def twin(self, seed: Seed, index: int, depth: int = 3) -> Dict[str, Any]:
		state = CDCPState(seed=seed, depth=int(depth))
		twin_idx = state.twin_index(int(index))
		out: Dict[str, Any] = {
			"ok": True,
			"seed": _seed_info(seed),
			"depth": int(depth),
			"index": int(index) % state.side,
			"twin_index": twin_idx,
		}
		if twin_idx is not None:
			out["twin_pattern"] = [int(v) for v in state.field()[twin_idx].tolist()]
		return out

	def neighbourhood(self, seed: Seed, index: int, radius: int = 8,
					  depth: int = 3) -> Dict[str, Any]:
		state = CDCPState(seed=seed, depth=int(depth))
		idx = list(state.neighbourhood(int(index), int(radius)))
		return {
			"ok": True,
			"seed": _seed_info(seed),
			"depth": int(depth),
			"index": int(index) % state.side,
			"radius": int(radius),
			"neighbour_indices": idx,
			"count": len(idx),
		}

	def commit_artifact(self, seed: Seed, index: int, depth: int = 3) -> Dict[str, Any]:
		"""Build a substrate-ready artifact for a committed closure.

		Returns the artifact_type, body payload and provenance for the route to
		persist via the substrate ArtifactStore + repo.
		"""
		state = CDCPState(seed=seed, depth=int(depth))
		row, record = state.collapse(int(index))
		return {
			"artifact_type": "json.closure_commitment",
			"payload": {
				"schema_version": 1,
				"seed": _seed_info(seed),
				"depth": int(depth),
				"index": record.index,
				"pattern": [int(v) for v in row.tolist()],
				"meta": state.stats(),
			},
			"provenance": record.as_provenance(),
		}

	def address_batch(
		self,
		seed: Seed,
		row_addrs: Sequence[Sequence[int]],
		col_addrs: Sequence[Sequence[int]],
		*,
		pm1: bool = True,
		include_lineage: bool = False,
	) -> Dict[str, Any]:
		"""ADR-002 Lever 3: bounded batch cell lookup without dense field alloc."""
		rows = [list(addr) for addr in row_addrs]
		cols = [list(addr) for addr in col_addrs]
		if len(rows) != len(cols):
			raise ValueError("row_addrs and col_addrs must have equal length")
		if any(len(r) != len(c) for r, c in zip(rows, cols)):
			raise ValueError("each row_addr/col_addr pair must have equal length")
		if rows and any(len(r) != len(rows[0]) for r in rows):
			raise ValueError("all addresses in a batch must share the same length k")
		values = field_cells_batch(seed.as_list(), rows, cols, pm1=bool(pm1))
		lineages: List[Dict[str, Any]] | None = None
		if include_lineage:
			lineages = []
			for row_addr, col_addr in zip(rows, cols):
				steps = []
				sign = 1
				for level, (rd, cd) in enumerate(zip(row_addr, col_addr)):
					entry = int(seed.as_array()[int(rd), int(cd)])
					entry_pm1 = 1 if entry == 1 else -1
					sign *= entry_pm1
					steps.append({
						"level": level,
						"row_digit": int(rd),
						"col_digit": int(cd),
						"seed_entry": entry_pm1 if pm1 else entry,
						"cumulative_sign": sign if pm1 else (1 if sign > 0 else 0),
					})
				lineages.append({
					"row_addr": list(row_addr),
					"col_addr": list(col_addr),
					"steps": steps,
				})
		return {
			"ok": True,
			"seed_fingerprint": seed.fingerprint(),
			"values": [int(v) for v in values.tolist()],
			"pm1": bool(pm1),
			"count": int(values.shape[0]),
			"lineages": lineages,
		}

	def occupancy_window(
		self,
		*,
		row_addrs: Sequence[Sequence[int]] | None = None,
		col_addrs: Sequence[Sequence[int]] | None = None,
		level: int,
		prefix_row: Sequence[int] = (),
		prefix_col: Sequence[int] = (),
		base: int = 4,
		sparse: bool = True,
		seed: Seed | None = None,
		depth: int | None = None,
		uv: Sequence[Sequence[float]] | None = None,
	) -> Dict[str, Any]:
		"""ADR-002 Lever 3: sparse occupancy over a base-b prefix window."""
		resolved_rows: List[List[int]]
		resolved_cols: List[List[int]]
		if row_addrs is not None and col_addrs is not None:
			resolved_rows = [list(addr) for addr in row_addrs]
			resolved_cols = [list(addr) for addr in col_addrs]
		elif uv is not None:
			# Map unit-square uv samples into base-b digit addresses at `level`.
			level_i = int(level)
			base_i = int(base)
			if level_i < 1:
				raise ValueError("level must be >= 1 when deriving addresses from uv")
			resolved_rows = []
			resolved_cols = []
			side = base_i ** level_i
			for point in uv:
				if not isinstance(point, (list, tuple)) or len(point) != 2:
					raise ValueError("uv entries must be [u, v] pairs")
				u = float(point[0])
				v = float(point[1])
				u = min(max(u, 0.0), 0.999999)
				v = min(max(v, 0.0), 0.999999)
				row_i = int(u * side)
				col_i = int(v * side)
				# depth = level - 1 for index_to_address k = depth + 1.
				resolved_rows.append(list(index_to_address(row_i, level_i - 1, base_i)))
				resolved_cols.append(list(index_to_address(col_i, level_i - 1, base_i)))
		else:
			raise ValueError("provide row_addrs/col_addrs or uv samples")

		result = occupancy_prefix_window(
			resolved_rows,
			resolved_cols,
			level=int(level),
			prefix_row=prefix_row,
			prefix_col=prefix_col,
			base=int(base),
		)
		out = result.as_dict(sparse=bool(sparse))
		out["ok"] = True
		if seed is not None:
			out["seed_fingerprint"] = seed.fingerprint()
		if depth is not None:
			out["depth"] = int(depth)
		return out

	def reanchor(
		self,
		*,
		parent_closure_id: str,
		parent_content_hash: str,
		seed: Seed,
		depth: int = 3,
		parent_address: Dict[str, Any] | None = None,
		reanchored_by: Dict[str, Any] | None = None,
	) -> Dict[str, Any]:
		"""ADR-002 Lever 4: spawn a fresh local expansion with parent-anchor provenance.

		Stateless — never mutates stfx_store or prior history. Maps to `.stfxl`
		``op: "branch"`` when a consumer later logs the envelope.
		"""
		cid = str(parent_closure_id or "").strip()
		chash = str(parent_content_hash or "").strip()
		if not cid:
			raise ValueError("parent_closure_id is required")
		if not chash:
			raise ValueError("parent_content_hash is required")
		depth_i = int(depth)
		if depth_i < 0:
			raise ValueError("depth must be >= 0")
		state = CDCPState(seed=seed, depth=depth_i)
		stats = state.stats()
		fingerprint = seed.fingerprint()
		addr = parent_address if isinstance(parent_address, dict) else {}
		by = reanchored_by if isinstance(reanchored_by, dict) else {}
		provenance = {
			"schema": "stfx.reanchor.v1",
			"parent_closure_id": cid,
			"parent_content_hash": chash,
			"parent_address": {
				"row_addr": list(addr.get("row_addr", [])) if isinstance(addr.get("row_addr", []), list) else [],
				"col_addr": list(addr.get("col_addr", [])) if isinstance(addr.get("col_addr", []), list) else [],
			},
			"seed_fingerprint": fingerprint,
			"reanchored_by": {
				"kind": str(by.get("kind", "person")).strip() or "person",
				"id": str(by.get("id", "")).strip(),
				"label": str(by.get("label", "")).strip(),
			},
			"timestamp": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
			"stfxl_op": "branch",
		}
		return {
			"ok": True,
			"seed_fingerprint": fingerprint,
			"depth": depth_i,
			"seed": _seed_info(seed),
			"field_summary": {
				"side": int(stats.get("side", 0)),
				"density": float(stats.get("density", 0.0)),
				"unique_rows": int(stats.get("unique_rows", 0)),
				"complementary_pairs": int(stats.get("complementary_pairs", 0)),
			},
			"reanchor_provenance": provenance,
		}

	def lineage(
		self,
		seed: Seed,
		row_addr: Sequence[int],
		col_addr: Sequence[int],
		*,
		include_twins: bool = False,
		pm1: bool = True,
	) -> Dict[str, Any]:
		"""ADR-002 Lever 5: read-only inward lineage alongside outward expansion."""
		steps = lineage_at_address(seed.as_list(), row_addr, col_addr, pm1=True)
		final_pm1 = int(steps[-1].cumulative_sign) if steps else 0
		twins = twin_cells(seed.as_list(), row_addr, col_addr) if include_twins else None
		return {
			"ok": True,
			"seed_fingerprint": seed.fingerprint(),
			"row_addr": [int(d) for d in row_addr],
			"col_addr": [int(d) for d in col_addr],
			"final_value_pm1": final_pm1,
			"final_value": final_pm1 if pm1 else (1 if final_pm1 > 0 else 0),
			"steps": [step.as_dict() for step in steps],
			"twins": twins,
			"cell_value": cell_at_address(seed.as_list(), row_addr, col_addr, pm1=bool(pm1)),
		}
