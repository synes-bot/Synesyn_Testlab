"""ADR-002 Lever 3: batch address + occupancy window coverage."""

from __future__ import annotations

import sys
import unittest
from pathlib import Path

from fastapi import FastAPI
from fastapi.testclient import TestClient

HERE = Path(__file__).resolve()
HUB_ROOT = HERE.parents[1]
if str(HUB_ROOT) not in sys.path:
	sys.path.insert(0, str(HUB_ROOT))

from app.closure.routes import router as closure_router
from app.closure.service import ClosureService, resolve_seed
from app.stfx_core import cell_at_address, expand_seed_matrix, field_cells_batch, occupancy_prefix_window


class TestClosureLever3(unittest.TestCase):
	def setUp(self) -> None:
		self.seed = resolve_seed(lexicon="ifa_odu", family="primary")
		self.service = ClosureService()

	def test_field_cells_batch_matches_expand(self) -> None:
		depth = 1
		field = expand_seed_matrix(self.seed.as_list(), depth, pm1=True)
		s = self.seed.size
		row_addrs = []
		col_addrs = []
		expected = []
		for i in range(min(8, field.shape[0])):
			for j in range(min(8, field.shape[1])):
				from app.stfx_core import index_to_address
				ra = list(index_to_address(i, depth, s))
				ca = list(index_to_address(j, depth, s))
				row_addrs.append(ra)
				col_addrs.append(ca)
				expected.append(int(field[i, j]))
		got = field_cells_batch(self.seed.as_list(), row_addrs, col_addrs, pm1=True)
		self.assertEqual(got.tolist(), expected)
		single = cell_at_address(self.seed.as_list(), row_addrs[0], col_addrs[0], pm1=True)
		self.assertEqual(int(got[0]), single)

	def test_occupancy_prefix_window_counts(self) -> None:
		row_addrs = [
			[0, 0], [0, 1], [0, 2], [0, 3],
			[1, 0], [2, 0],
		]
		col_addrs = [
			[0, 0], [0, 0], [0, 1], [1, 0],
			[0, 0], [0, 0],
		]
		result = occupancy_prefix_window(
			row_addrs,
			col_addrs,
			level=2,
			prefix_row=[0],
			prefix_col=[0],
			base=4,
		)
		self.assertEqual(result.window_side, 4)
		self.assertEqual(result.total_in_window, 3)  # [0,0]/[0,0], [0,1]/[0,0], [0,2]/[0,1]
		self.assertEqual(int(result.counts[0, 0]), 1)
		self.assertEqual(int(result.counts[1, 0]), 1)
		self.assertEqual(int(result.counts[2, 1]), 1)

	def test_service_address_batch_and_lineage(self) -> None:
		res = self.service.address_batch(
			self.seed,
			[[0, 1], [1, 0]],
			[[0, 0], [1, 1]],
			pm1=True,
			include_lineage=True,
		)
		self.assertTrue(res["ok"])
		self.assertEqual(res["count"], 2)
		self.assertEqual(len(res["values"]), 2)
		self.assertIsNotNone(res["lineages"])
		self.assertEqual(len(res["lineages"][0]["steps"]), 2)

	def test_service_occupancy_from_uv(self) -> None:
		res = self.service.occupancy_window(
			uv=[[0.1, 0.1], [0.12, 0.11], [0.9, 0.9]],
			level=2,
			prefix_row=[],
			prefix_col=[],
			base=4,
			sparse=True,
			seed=self.seed,
		)
		self.assertTrue(res["ok"])
		self.assertEqual(res["window_side"], 16)
		self.assertGreaterEqual(res["total_in_window"], 2)
		self.assertTrue(res["sparse"])
		self.assertIn("cells", res)

	def test_http_routes(self) -> None:
		app = FastAPI()
		app.include_router(closure_router, prefix="/closure")
		client = TestClient(app)
		batch = client.post(
			"/closure/address/batch",
			json={
				"lexicon": "ifa_odu",
				"family": "primary",
				"row_addrs": [[0, 0], [0, 1]],
				"col_addrs": [[0, 0], [1, 0]],
				"pm1": True,
			},
		)
		self.assertEqual(batch.status_code, 200)
		self.assertTrue(batch.json()["ok"])
		self.assertEqual(len(batch.json()["values"]), 2)

		occ = client.post(
			"/closure/occupancy/window",
			json={
				"row_addrs": [[0, 0], [0, 1], [1, 0]],
				"col_addrs": [[0, 0], [0, 0], [0, 0]],
				"level": 2,
				"prefix_row": [0],
				"prefix_col": [0],
				"base": 4,
				"sparse": True,
			},
		)
		self.assertEqual(occ.status_code, 200)
		body = occ.json()
		self.assertTrue(body["ok"])
		self.assertEqual(body["window_side"], 4)
		self.assertGreaterEqual(body["total_in_window"], 2)


if __name__ == "__main__":
	unittest.main()
