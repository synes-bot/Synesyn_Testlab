"""Batch / prefix-range addressing helpers (ADR-002 Lever 3).

Domain-neutral derived read path over ``stfx_core.kernel`` cell addressing.
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import Any, Dict, List, Sequence, Tuple

import numpy as np

from .kernel import _as_bit_seed, cell_at_address


def field_cells_batch(
	seed: Any,
	row_addrs: np.ndarray | Sequence[Sequence[int]],
	col_addrs: np.ndarray | Sequence[Sequence[int]],
	*,
	pm1: bool = True,
) -> np.ndarray:
	"""Vectorised O(N * k) field lookup over hierarchical addresses."""
	rows = np.asarray(row_addrs, dtype=int)
	cols = np.asarray(col_addrs, dtype=int)
	if rows.ndim != 2 or cols.ndim != 2:
		raise ValueError("row_addrs and col_addrs must be 2D arrays of shape (N, k)")
	if rows.shape != cols.shape:
		raise ValueError("row_addrs and col_addrs must have identical shape")
	if rows.shape[0] == 0:
		return np.zeros((0,), dtype=int)
	# Validate seed once; cell_at_address re-validates per call but keeps semantics.
	_as_bit_seed(seed)
	out = np.empty((rows.shape[0],), dtype=int)
	for i in range(rows.shape[0]):
		out[i] = cell_at_address(seed, rows[i].tolist(), cols[i].tolist(), pm1=pm1)
	return out


@dataclass(frozen=True)
class OccupancyWindowResult:
	level: int
	prefix_row: Tuple[int, ...]
	prefix_col: Tuple[int, ...]
	window_side: int
	counts: np.ndarray
	total_in_window: int

	def as_dict(self, *, sparse: bool = True) -> Dict[str, Any]:
		payload: Dict[str, Any] = {
			"level": int(self.level),
			"prefix_row": list(self.prefix_row),
			"prefix_col": list(self.prefix_col),
			"window_side": int(self.window_side),
			"total_in_window": int(self.total_in_window),
			"sparse": bool(sparse),
		}
		if sparse:
			nonzero: List[Dict[str, Any]] = []
			side = int(self.window_side)
			for r in range(side):
				for c in range(side):
					count = int(self.counts[r, c])
					if count:
						nonzero.append({"row": r, "col": c, "count": count})
			payload["cells"] = nonzero
		else:
			payload["counts"] = self.counts.astype(int).tolist()
		return payload


def occupancy_prefix_window(
	row_addrs: np.ndarray | Sequence[Sequence[int]],
	col_addrs: np.ndarray | Sequence[Sequence[int]],
	*,
	level: int,
	prefix_row: Sequence[int] = (),
	prefix_col: Sequence[int] = (),
	base: int = 4,
) -> OccupancyWindowResult:
	"""Count samples within a bounded base-b prefix subtree at target level."""
	level = int(level)
	base = int(base)
	if level < 0:
		raise ValueError("level must be >= 0")
	if base < 2:
		raise ValueError("base must be >= 2")
	prefix_r = tuple(int(d) for d in prefix_row)
	prefix_c = tuple(int(d) for d in prefix_col)
	if len(prefix_r) != len(prefix_c):
		raise ValueError("prefix_row and prefix_col must have equal length")
	if any(not 0 <= d < base for d in prefix_r + prefix_c):
		raise ValueError(f"prefix digits must satisfy 0 <= d < {base}")
	prefix_len = len(prefix_r)
	if prefix_len > level:
		raise ValueError("prefix length must be <= level")

	rows = np.asarray(row_addrs, dtype=int)
	cols = np.asarray(col_addrs, dtype=int)
	if rows.ndim != 2 or cols.ndim != 2:
		raise ValueError("row_addrs and col_addrs must be 2D arrays of shape (N, k)")
	if rows.shape != cols.shape:
		raise ValueError("row_addrs and col_addrs must have identical shape")

	rem = level - prefix_len
	window_side = base ** rem if rem > 0 else 1
	counts = np.zeros((window_side, window_side), dtype=int)
	total = 0

	for i in range(rows.shape[0]):
		ra = rows[i]
		ca = cols[i]
		if ra.shape[0] < level or ca.shape[0] < level:
			# Skip underspecified addresses rather than inventing digits.
			continue
		if tuple(int(d) for d in ra[:prefix_len]) != prefix_r:
			continue
		if tuple(int(d) for d in ca[:prefix_len]) != prefix_c:
			continue
		if rem == 0:
			rr = 0
			cc = 0
		else:
			rr = 0
			cc = 0
			for d in ra[prefix_len:level]:
				rr = rr * base + int(d)
			for d in ca[prefix_len:level]:
				cc = cc * base + int(d)
		counts[rr, cc] += 1
		total += 1

	return OccupancyWindowResult(
		level=level,
		prefix_row=prefix_r,
		prefix_col=prefix_c,
		window_side=window_side,
		counts=counts,
		total_in_window=total,
	)
