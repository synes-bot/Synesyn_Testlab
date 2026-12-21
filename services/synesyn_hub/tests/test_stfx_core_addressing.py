import itertools

import numpy as np
import pytest

from app.stfx_core import (
    address_to_index,
    bits_to_pm1,
    cell_at,
    cell_at_address,
    expand_seed_matrix,
    index_to_address,
    pm1_to_bits,
    row_at,
    row_at_address,
)
from app.stfx_core.kernel import boolean_tensor_product

SEEDS = [
    [[1, 0], [0, 1]],
    [[1, 1], [1, 0]],
    [[1, 0, 1, 1], [0, 1, 1, 0], [1, 1, 0, 0], [0, 0, 0, 1]],
    [[1, 1, 0, 0], [0, 0, 1, 1], [1, 0, 1, 0], [0, 1, 0, 1]],
]


def _legacy_expand(seed, depth):
    s = np.array(seed, dtype=int)
    m = s.copy()
    for _ in range(depth):
        m = boolean_tensor_product(m, s)
    return m


def test_pm1_roundtrip_and_errors():
    b = np.array([[0, 1], [1, 0]])
    p = bits_to_pm1(b)
    assert p.tolist() == [[-1, 1], [1, -1]]
    assert np.array_equal(pm1_to_bits(p), b)
    with pytest.raises(ValueError):
        bits_to_pm1(np.array([0, 2]))
    with pytest.raises(ValueError):
        pm1_to_bits(np.array([0, 1]))


@pytest.mark.parametrize("base", [2, 3, 4])
@pytest.mark.parametrize("depth", [0, 1, 2, 3])
def test_address_roundtrip(base, depth):
    k = depth + 1
    seen = set()
    for i in range(base ** k):
        a = index_to_address(i, depth, base)
        assert len(a) == k and all(0 <= d < base for d in a)
        assert address_to_index(a, base) == i
        seen.add(a)
    assert len(seen) == base ** k


def test_address_errors():
    with pytest.raises(ValueError):
        index_to_address(16, 1, 4)
    with pytest.raises(ValueError):
        index_to_address(-1, 1, 4)
    with pytest.raises(ValueError):
        index_to_address(0, -1, 4)
    with pytest.raises(ValueError):
        index_to_address(0, 1, 1)
    with pytest.raises(ValueError):
        address_to_index([], 4)
    with pytest.raises(ValueError):
        address_to_index([4], 4)
    with pytest.raises(ValueError):
        address_to_index([0], 1)


@pytest.mark.parametrize("seed", SEEDS)
@pytest.mark.parametrize("depth", [0, 1, 2])
def test_expand_default_unchanged_and_pm1(seed, depth):
    legacy = _legacy_expand(seed, depth)
    out = expand_seed_matrix(seed, depth)
    assert out.dtype == legacy.dtype and np.array_equal(out, legacy)
    assert out.tobytes() == legacy.tobytes()
    assert np.array_equal(expand_seed_matrix(seed, depth, pm1=True), bits_to_pm1(out))


@pytest.mark.parametrize("seed", SEEDS)
@pytest.mark.parametrize("depth", [0, 1, 2])
@pytest.mark.parametrize("pm1", [False, True])
def test_cell_and_row_parity(seed, depth, pm1):
    field = expand_seed_matrix(seed, depth, pm1=pm1)
    s = len(seed)
    n = field.shape[0]
    for i in range(n):
        ra = index_to_address(i, depth, s)
        assert np.array_equal(row_at(seed, i, depth, pm1=pm1), field[i])
        assert np.array_equal(row_at_address(seed, ra, pm1=pm1), field[i])
        for j in range(n):
            ca = index_to_address(j, depth, s)
            assert cell_at(seed, i, j, depth, pm1=pm1) == field[i, j]
            assert cell_at_address(seed, ra, ca, pm1=pm1) == field[i, j]


def test_addressing_errors():
    good = [[1, 0], [0, 1]]
    for bad in ([[1, 0, 1], [0, 1, 0]], [], [[1, 2], [0, 1]]):
        with pytest.raises(ValueError):
            cell_at(bad, 0, 0, 0)
        with pytest.raises(ValueError):
            row_at(bad, 0, 0)
    with pytest.raises(ValueError):
        cell_at_address(good, [0, 1], [0])
    with pytest.raises(ValueError):
        cell_at_address(good, [], [])
    with pytest.raises(ValueError):
        row_at_address(good, [2])
    with pytest.raises(ValueError):
        cell_at(good, 4, 0, 1)
