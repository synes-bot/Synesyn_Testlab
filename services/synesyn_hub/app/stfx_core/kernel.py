"""
stfx_core.kernel
================

Canonical, single-source-of-truth implementation of the STFX (Seed-to-Field
Expansion) closure algebra for the Synesyn Hub. This is the shared kernel that
StfxMemory, the SynAxes closure service, and the visual conditioning nodes all
build on, so that a given seed yields provably consistent structure across
memory and image generation.

Two strictly separated layers:

1. KERNEL (culture-neutral). Seeds are arbitrary binary matrices; the operators
   are pure mathematics with no hardcoded cultural content. The operator
   semantics are:
       * EXPANSION  (Boolean Tensor Product)  -> proxistance / scale
       * COMPLEMENT (twinning / Ìbejì)         -> decentering
       * COLLAPSE   (row indexing)             -> measurement / manifestation

2. LEXICON (pluggable binding). A ``Lexicon`` maps domain/cultural symbols onto
   bit signatures. ``IFA_ODU`` is provided as one binding; others can be added
   without touching the kernel.

The low-level functions ``boolean_tensor_product``, ``expand_seed_matrix``,
``complementarity_report`` and ``matrix_to_payload`` are kept byte-for-byte
behaviour-identical to the original engine (the accumulator is the OUTER
operand of the Boolean Tensor Product), so that existing persisted documents,
expansions and provenance remain reproducible.
"""

from __future__ import annotations

import hashlib
from dataclasses import dataclass, field as dc_field
from typing import Any, Dict, List, Optional, Sequence, Tuple

import numpy as np


# ===========================================================================
# LAYER 1 -- KERNEL (culture-neutral)
# ===========================================================================

# --- Low-level operators (behaviour-identical to legacy engine) -------------

def boolean_tensor_product(matrix: np.ndarray, seed: np.ndarray) -> np.ndarray:
    """Boolean tensor product (canonical STFX operator).

    For each cell of ``matrix`` (the OUTER operand): place ``seed`` where the
    cell is 1 and the complement ``(1 - seed)`` where the cell is 0. This is the
    twinning-preserving variant of the Kronecker product (NOT the multiplicative
    ``np.kron``). Orientation is preserved from the original engine: the
    accumulator/parent is the outer operand.
    """
    h, w = matrix.shape
    sh, sw = seed.shape
    new_matrix = np.zeros((h * sh, w * sw), dtype=int)
    for i in range(h):
        for j in range(w):
            block = seed if matrix[i, j] == 1 else (1 - seed)
            new_matrix[i * sh:(i + 1) * sh, j * sw:(j + 1) * sw] = block
    return new_matrix


def expand_seed_matrix(seed_matrix: List[List[int]], depth: int, *, pm1: bool = False) -> np.ndarray:
    """Recursively apply the Boolean Tensor Product ``depth`` times.

    ``depth`` is the SCALE / TimeLens parameter. Side length grows as
    ``seed_side ** (depth + 1)``. With ``pm1=True`` the field is returned in
    the +-1 view (0 -> -1, 1 -> +1); the default 0/1 output is unchanged.
    """
    if pm1:
        return bits_to_pm1(expand_seed_matrix(seed_matrix, depth))
    if int(depth) < 0:
        raise ValueError("depth must be >= 0")
    seed = np.array(seed_matrix, dtype=int)
    matrix = seed.copy()
    for _ in range(int(depth)):
        matrix = boolean_tensor_product(matrix, seed)
    return matrix


# --- +-1 view and O(k) base-s hierarchical addressing -----------------------
#
# In the +-1 encoding (0 -> -1, 1 -> +1) the Boolean Tensor Product is the
# ordinary Kronecker product, so M_d = S (x) S (x) ... (x) S (k = depth + 1
# factors). Because the accumulator is the OUTER operand, the most significant
# base-s digit of a row/column index selects the entry of the OUTERMOST factor.
# Hence cell (i, j) = prod_t S[r_t, c_t] over the k digit pairs: O(k) work.

def _as_bit_seed(seed_matrix: Any) -> np.ndarray:
    seed = np.array(seed_matrix, dtype=int)
    if seed.ndim != 2 or seed.shape[0] != seed.shape[1] or seed.shape[0] < 1:
        raise ValueError("seed must be a non-empty square matrix")
    if not np.isin(seed, (0, 1)).all():
        raise ValueError("seed values must be 0 or 1")
    return seed


def bits_to_pm1(arr: np.ndarray) -> np.ndarray:
    """Map {0, 1} -> {-1, +1} (int dtype). Raises ValueError on other values."""
    a = np.asarray(arr)
    if not np.isin(a, (0, 1)).all():
        raise ValueError("bits_to_pm1 expects values in {0, 1}")
    return (2 * a.astype(int) - 1).astype(int)


def pm1_to_bits(arr: np.ndarray) -> np.ndarray:
    """Map {-1, +1} -> {0, 1} (int dtype). Raises ValueError on other values."""
    a = np.asarray(arr)
    if not np.isin(a, (-1, 1)).all():
        raise ValueError("pm1_to_bits expects values in {-1, 1}")
    return ((a.astype(int) + 1) // 2).astype(int)


def index_to_address(index: int, depth: int, base: int = 4) -> Tuple[int, ...]:
    """Integer index -> k = depth + 1 base-`base` digits, most significant first."""
    index, depth, base = int(index), int(depth), int(base)
    if depth < 0:
        raise ValueError("depth must be >= 0")
    if base < 2:
        raise ValueError("base must be >= 2")
    k = depth + 1
    if not 0 <= index < base ** k:
        raise ValueError(f"index must satisfy 0 <= index < {base}**{k}")
    digits = [0] * k
    for t in range(k - 1, -1, -1):
        index, digits[t] = divmod(index, base)
    return tuple(digits)


def address_to_index(address: Sequence[int], base: int = 4) -> int:
    """Inverse of ``index_to_address`` (digits most significant first)."""
    base = int(base)
    if base < 2:
        raise ValueError("base must be >= 2")
    if len(address) == 0:
        raise ValueError("address must be non-empty")
    index = 0
    for d in address:
        d = int(d)
        if not 0 <= d < base:
            raise ValueError(f"address digits must satisfy 0 <= d < {base}")
        index = index * base + d
    return index


def _check_addr(addr: Sequence[int], s: int) -> Tuple[int, ...]:
    if len(addr) == 0:
        raise ValueError("address must be non-empty")
    out = tuple(int(d) for d in addr)
    if any(not 0 <= d < s for d in out):
        raise ValueError(f"address digits must satisfy 0 <= d < {s}")
    return out


def cell_at_address(seed_matrix: Any, row_addr: Sequence[int], col_addr: Sequence[int],
                    *, pm1: bool = False) -> int:
    """O(k) lookup of one field cell from hierarchical digit addresses.

    ``row_addr`` and ``col_addr`` are equal-length (k >= 1) base-s digit
    sequences, outermost first, for an s x s seed; depth = k - 1.
    """
    sp = bits_to_pm1(_as_bit_seed(seed_matrix))
    s = sp.shape[0]
    r, c = _check_addr(row_addr, s), _check_addr(col_addr, s)
    if len(r) != len(c):
        raise ValueError("row_addr and col_addr must have equal length")
    v = 1
    for rt, ct in zip(r, c):
        v *= int(sp[rt, ct])
    return v if pm1 else (v + 1) // 2


def cell_at(seed_matrix: Any, row: int, col: int, depth: int, *, pm1: bool = False) -> int:
    """O(k) lookup of field cell (row, col) at ``depth`` without materialising it."""
    s = _as_bit_seed(seed_matrix).shape[0]
    return cell_at_address(seed_matrix, index_to_address(row, depth, s),
                           index_to_address(col, depth, s), pm1=pm1)


def row_at_address(seed_matrix: Any, row_addr: Sequence[int], *, pm1: bool = False) -> np.ndarray:
    """One field row (length s**k) as the 1D Kronecker product of the k seed rows."""
    sp = bits_to_pm1(_as_bit_seed(seed_matrix))
    r = _check_addr(row_addr, sp.shape[0])
    vec = sp[r[0]].copy()
    for rt in r[1:]:
        vec = np.kron(vec, sp[rt])
    vec = vec.astype(int)
    return vec if pm1 else pm1_to_bits(vec)


def row_at(seed_matrix: Any, row: int, depth: int, *, pm1: bool = False) -> np.ndarray:
    """One field row by integer index at ``depth`` without materialising the field."""
    s = _as_bit_seed(seed_matrix).shape[0]
    return row_at_address(seed_matrix, index_to_address(row, depth, s), pm1=pm1)


# --- Read-only inward lineage (ADR-002 Lever 5; never fake negative depth) ---

@dataclass(frozen=True)
class LineageEntry:
    """One prefix step on the inward walk of a hierarchical address."""

    level: int
    row_digit: int
    col_digit: int
    seed_entry: int
    cumulative_sign: int

    def as_dict(self) -> Dict[str, Any]:
        return {
            "level": int(self.level),
            "row_digit": int(self.row_digit),
            "col_digit": int(self.col_digit),
            "seed_entry": int(self.seed_entry),
            "cumulative_sign": int(self.cumulative_sign),
        }


def lineage_at_address(
    seed_matrix: Any,
    row_addr: Sequence[int],
    col_addr: Sequence[int],
    *,
    pm1: bool = True,
) -> List[LineageEntry]:
    """Walk prefix digits m = 0..k-1 of one address (read-only inward lineage).

    Orthogonal to bit-polarity ``mirror`` / ``complement``. Does not expand the
    field and never accepts a negative depth.
    """
    sp = bits_to_pm1(_as_bit_seed(seed_matrix))
    s = sp.shape[0]
    r, c = _check_addr(row_addr, s), _check_addr(col_addr, s)
    if len(r) != len(c):
        raise ValueError("row_addr and col_addr must have equal length")
    steps: List[LineageEntry] = []
    sign = 1
    for level, (rd, cd) in enumerate(zip(r, c)):
        entry_pm1 = int(sp[rd, cd])
        sign *= entry_pm1
        steps.append(LineageEntry(
            level=level,
            row_digit=int(rd),
            col_digit=int(cd),
            seed_entry=entry_pm1 if pm1 else (1 if entry_pm1 > 0 else 0),
            cumulative_sign=sign if pm1 else (1 if sign > 0 else 0),
        ))
    return steps


def lineage_at(
    seed_matrix: Any,
    row: int,
    col: int,
    depth: int,
    *,
    pm1: bool = True,
) -> List[LineageEntry]:
    """Inward lineage for integer (row, col) at ``depth`` (depth must be >= 0)."""
    if int(depth) < 0:
        raise ValueError("depth must be >= 0")
    s = _as_bit_seed(seed_matrix).shape[0]
    return lineage_at_address(
        seed_matrix,
        index_to_address(row, depth, s),
        index_to_address(col, depth, s),
        pm1=pm1,
    )


def twin_cells(
    seed_matrix: Any,
    row_addr: Sequence[int],
    col_addr: Sequence[int],
) -> Dict[str, Any]:
    """Polarity twins for an address: row twins (complement seed-row digits) and antipode.

    Distinct from inward lineage — flipping polarity digits is not negative depth.
    """
    seed = _as_bit_seed(seed_matrix)
    s = seed.shape[0]
    r, c = _check_addr(row_addr, s), _check_addr(col_addr, s)
    if len(r) != len(c):
        raise ValueError("row_addr and col_addr must have equal length")

    # Antipode: complement every digit (s - 1 - d) — opposite corner of the hypercube.
    antipode_row = tuple((s - 1 - d) for d in r)
    antipode_col = tuple((s - 1 - d) for d in c)

    # Row twins: same col address, each row digit replaced by a complementary-row twin
    # when the seed has a row that is the bitwise complement of seed[row_digit].
    row_twins: List[Dict[str, Any]] = []
    seed_rows = [tuple(int(v) for v in seed[i].tolist()) for i in range(s)]
    for level, rd in enumerate(r):
        target = tuple(1 - v for v in seed_rows[rd])
        matches = [i for i, row in enumerate(seed_rows) if row == target and i != rd]
        for twin_digit in matches:
            twin_addr = list(r)
            twin_addr[level] = twin_digit
            row_twins.append({
                "level": level,
                "row_addr": twin_addr,
                "col_addr": list(c),
                "twin_row_digit": twin_digit,
            })

    return {
        "row_twins": row_twins,
        "antipode": {
            "row_addr": list(antipode_row),
            "col_addr": list(antipode_col),
            "value_pm1": cell_at_address(seed, antipode_row, antipode_col, pm1=True),
        },
    }


def complementarity_report(matrix: np.ndarray) -> Dict[str, Any]:
    """Per-row complement (Ìbejì) statistics over the unique rows."""
    rows = {tuple(int(v) for v in row.tolist()) for row in matrix}
    pairs = 0
    seen: set[tuple[int, ...]] = set()
    for row in rows:
        if row in seen:
            continue
        comp = tuple(1 - v for v in row)
        if comp in rows:
            pairs += 1
            seen.add(row)
            seen.add(comp)
    return {
        "complementarity_verified": pairs > 0,
        "unique_rows": len(rows),
        "complementary_pairs": pairs,
    }


def matrix_to_payload(matrix: np.ndarray) -> Dict[str, Any]:
    """Serialisable payload for a generated field (matrix + complementarity meta)."""
    report = complementarity_report(matrix)
    return {
        "matrix_shape": [int(matrix.shape[0]), int(matrix.shape[1])],
        "matrix": matrix.astype(int).tolist(),
        "meta": report,
    }


def complement(block: np.ndarray) -> np.ndarray:
    """COMPLEMENT operator (twinning) -> decentering."""
    return 1 - block


# --- The SEED: an abstract symbolic coordinate ------------------------------

@dataclass(frozen=True)
class Seed:
    """A seed = a small square binary matrix + optional opaque row labels.

    The bridge object between Latent Reality (a symbolic coordinate) and Latent
    Space (a binary vector). The kernel attaches no meaning to ``labels`` --
    meaning is supplied by a ``Lexicon``.
    """

    matrix: Tuple[Tuple[int, ...], ...]
    labels: Tuple[str, ...] = ()

    @classmethod
    def from_array(cls, arr: np.ndarray, labels: Sequence[str] = ()) -> "Seed":
        return cls(matrix=tuple(tuple(int(v) for v in row) for row in arr),
                   labels=tuple(labels))

    @classmethod
    def from_signatures(cls, rows: Sequence[Sequence[int]],
                        labels: Sequence[str] = ()) -> "Seed":
        return cls(matrix=tuple(tuple(int(v) for v in r) for r in rows),
                   labels=tuple(labels))

    def as_list(self) -> List[List[int]]:
        return [list(row) for row in self.matrix]

    def as_array(self) -> np.ndarray:
        return np.array(self.matrix, dtype=int)

    @property
    def size(self) -> int:
        return self.as_array().shape[0]

    @property
    def density(self) -> float:
        a = self.as_array()
        return float(a.sum()) / a.size

    def fingerprint(self) -> str:
        a = self.as_array()
        return hashlib.sha256(a.tobytes() + str(a.shape).encode()).hexdigest()[:12]

    def label(self) -> str:
        return "+".join(self.labels) if self.labels else f"seed{self.fingerprint()}"


# --- Provenance -------------------------------------------------------------

@dataclass(frozen=True)
class ClosureRecord:
    """A complete, reproducible record of one latent -> manifest collapse.

    (seed + depth + index) fully determines the manifested pattern. Maps onto
    the Hub's ``substrate/provenance`` mandate.
    """

    seed_label: str
    seed_fingerprint: str
    depth: int
    index: int
    pattern_hash: str
    pattern_density: float

    def as_provenance(self) -> Dict[str, Any]:
        """Shape suitable for embedding in a substrate artifact's provenance."""
        return {
            "engine": "stfx_core",
            "seed_label": self.seed_label,
            "seed_fingerprint": self.seed_fingerprint,
            "depth": self.depth,
            "index": self.index,
            "pattern_hash": self.pattern_hash,
            "pattern_density": self.pattern_density,
        }

    def recipe(self) -> str:
        return (f"{self.seed_label}@d{self.depth}#row{self.index} "
                f"(seed={self.seed_fingerprint}, out={self.pattern_hash}, "
                f"rho={self.pattern_density:.4f})")


# --- The CDCPState: a named, reversible bundle of closure operations --------

@dataclass
class CDCPState:
    """STFX as a reference implementation of the CDCP-state formalism.

        Projection   -> reshape + render/extraction map
        Scale        -> depth (Boolean-Tensor LOD / proxistance)
        TimeLens     -> depth read as a generation/semantic-evolution index
        Neighbourhood-> Hamming / complement (twin) relations between rows
        Uncertainty  -> pre-collapse field (superposition) vs collapsed row
        Narrative    -> traversal order over rows/seeds
        Interaction  -> seed editing + index selection
        Provenance   -> ClosureRecord (seed + depth + index)

    ``field()`` delegates to ``expand_seed_matrix`` so row ordering (and hence
    collapse indices) match the canonical matrix used by StfxMemory.
    """

    seed: Seed
    depth: int = 3
    traversal: str = "sequential"
    _cache: dict = dc_field(default_factory=dict, repr=False, compare=False)

    def field(self) -> np.ndarray:
        key = ("field", self.depth)
        if key not in self._cache:
            self._cache[key] = expand_seed_matrix(self.seed.as_list(), self.depth)
        return self._cache[key]

    @property
    def side(self) -> int:
        return self.field().shape[0]

    def collapse(self, index: int) -> Tuple[np.ndarray, ClosureRecord]:
        f = self.field()
        index %= f.shape[0]
        row = f[index].copy()
        record = ClosureRecord(
            seed_label=self.seed.label(),
            seed_fingerprint=self.seed.fingerprint(),
            depth=self.depth,
            index=index,
            pattern_hash=hashlib.sha256(row.tobytes()).hexdigest()[:12],
            pattern_density=float(row.mean()),
        )
        return row, record

    def twin_index(self, index: int) -> Optional[int]:
        f = self.field()
        target = complement(f[index % f.shape[0]])
        matches = np.where((f == target).all(axis=1))[0]
        return int(matches[0]) if matches.size else None

    def neighbourhood(self, index: int, radius: int) -> List[int]:
        f = self.field()
        dists = (f != f[index % f.shape[0]]).sum(axis=1)
        return sorted(int(i) for i in np.where(dists <= radius)[0])

    def at_depth(self, new_depth: int) -> "CDCPState":
        return CDCPState(seed=self.seed, depth=new_depth, traversal=self.traversal)

    def stats(self) -> Dict[str, Any]:
        f = self.field()
        report = complementarity_report(f)
        return {
            "side": int(f.shape[0]),
            "total": int(f.size),
            "density": float(f.mean()),
            "unique_rows": int(report["unique_rows"]),
            "complementary_pairs": int(report["complementary_pairs"]),
        }

    def verify_theorems(self) -> Dict[str, Any]:
        f = self.field()
        seed_side = self.seed.size
        t3 = f.shape[0] == seed_side ** (self.depth + 1)
        rowset = {tuple(int(v) for v in r) for r in np.unique(f, axis=0)}
        covered = sum(1 for r in rowset if tuple(1 - v for v in r) in rowset)
        t2 = covered / len(rowset) if rowset else 1.0
        return {
            "theorem2_twin_coverage": round(float(t2), 4),
            "theorem3_scaling": bool(t3),
        }

    def payload(self) -> Dict[str, Any]:
        """Canonical serialisable payload (matrix + complementarity meta)."""
        return matrix_to_payload(self.field())


# ===========================================================================
# LAYER 2 -- LEXICON (pluggable binding). The ONLY place cultural content lives.
# ===========================================================================

@dataclass(frozen=True)
class Lexicon:
    """Maps domain/cultural symbols onto bit signatures and named seed families."""

    name: str
    signatures: Dict[str, Tuple[int, ...]]
    families: Dict[str, List[str]]
    notes: str = ""

    def seed(self, family: str) -> Seed:
        symbols = self.families[family]
        rows = [self.signatures[s] for s in symbols]
        return Seed.from_signatures(rows, labels=symbols)

    def seed_from_symbols(self, symbols: Sequence[str]) -> Seed:
        rows = [self.signatures[s] for s in symbols]
        return Seed.from_signatures(rows, labels=list(symbols))


# Ifá/Odù reference lexicon. Signatures and families are kept consistent with
# the production ``stfx_memory.seed_registry`` so the two never drift.
IFA_ODU = Lexicon(
    name="ifa_odu",
    signatures={
        "Ogbe": (0, 0, 0, 0), "Oyeku": (1, 1, 1, 1),
        "Iwori": (1, 0, 0, 1), "Odi": (0, 1, 1, 0),
        "Irosun": (0, 0, 1, 1), "Owonrin": (1, 1, 0, 0),
        "Obara": (0, 1, 1, 1), "Okanran": (1, 1, 1, 0),
        "Ogunda": (0, 0, 0, 1), "Osa": (1, 0, 0, 0),
        "Ika": (1, 1, 0, 1), "Oturupon": (1, 0, 1, 1),
        "Otura": (0, 1, 0, 0), "Irete": (0, 0, 1, 0),
        "Ose": (0, 1, 0, 1), "Ofun": (1, 0, 1, 0),
    },
    families={
        "primary":      ["Ogbe", "Oyeku", "Iwori", "Odi"],
        "transitional": ["Irosun", "Owonrin", "Obara", "Okanran"],
        "rhythmic":     ["Ogunda", "Osa", "Ika", "Oturupon"],
        "alternating":  ["Otura", "Irete", "Ose", "Ofun"],
    },
    notes="Longe (1998) 4-bit Odu codings; one binding among many possible.",
)


# ===========================================================================
# Self-test (known-answer against STFX seed-family invariants).
# ===========================================================================

if __name__ == "__main__":
    expected = {
        "primary":      (0.5000, 32, 16),
        "transitional": (0.5020, 146, 65),
        "alternating":  (0.5020, 146, 65),
    }
    print("stfx_core.kernel self-test:")
    all_ok = True
    for fam, (ed, eu, ep) in expected.items():
        st = CDCPState(seed=IFA_ODU.seed(fam), depth=3)
        s = st.stats()
        ok = (abs(s["density"] - ed) < 5e-4
              and s["unique_rows"] == eu
              and s["complementary_pairs"] == ep)
        all_ok = all_ok and ok
        print(f"  {fam:13s} density={s['density']:.4f} unique={s['unique_rows']:<4d} "
              f"pairs={s['complementary_pairs']:<4d} {'OK' if ok else 'MISMATCH'}")
    print("ALL OK" if all_ok else "FAILURES PRESENT")
