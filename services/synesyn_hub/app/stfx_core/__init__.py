"""stfx_core: canonical closure-algebra kernel for the Synesyn Hub.

Single source of truth for the STFX (Seed-to-Field Expansion) operator and the
CDCP-state formalism. Consumed by StfxMemory (memory specialisation), the
SynAxes closure service, and the visual conditioning nodes.
"""

from .kernel import (
	# Low-level operators (behaviour-identical to the legacy engine)
	boolean_tensor_product,
	expand_seed_matrix,
	complementarity_report,
	matrix_to_payload,
	complement,
	# +-1 view + base-b hierarchical addressing (ADR-002 Lever 3 prerequisite)
	bits_to_pm1,
	pm1_to_bits,
	index_to_address,
	address_to_index,
	cell_at_address,
	cell_at,
	row_at_address,
	row_at,
	LineageEntry,
	lineage_at_address,
	lineage_at,
	twin_cells,
	# Rich closure-algebra API
	Seed,
	ClosureRecord,
	CDCPState,
	Lexicon,
	IFA_ODU,
)
from .read_path import (
	OccupancyWindowResult,
	field_cells_batch,
	occupancy_prefix_window,
)

__all__ = [
	"boolean_tensor_product",
	"expand_seed_matrix",
	"complementarity_report",
	"matrix_to_payload",
	"complement",
	"bits_to_pm1",
	"pm1_to_bits",
	"index_to_address",
	"address_to_index",
	"cell_at_address",
	"cell_at",
	"row_at_address",
	"row_at",
	"LineageEntry",
	"lineage_at_address",
	"lineage_at",
	"twin_cells",
	"field_cells_batch",
	"occupancy_prefix_window",
	"OccupancyWindowResult",
	"Seed",
	"ClosureRecord",
	"CDCPState",
	"Lexicon",
	"IFA_ODU",
]
