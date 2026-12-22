"""ADR-002 Levers 4 (reanchor) and 5 (inward lineage)."""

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
from app.stfx_core import (
	cell_at_address,
	lineage_at,
	lineage_at_address,
	twin_cells,
)


class TestClosureLevers45(unittest.TestCase):
	def setUp(self) -> None:
		self.seed = resolve_seed(lexicon="ifa_odu", family="primary")
		self.service = ClosureService()

	def test_lineage_matches_cell_product(self) -> None:
		row_addr = [0, 1, 2]
		col_addr = [1, 0, 3]
		steps = lineage_at_address(self.seed.as_list(), row_addr, col_addr, pm1=True)
		self.assertEqual(len(steps), 3)
		self.assertEqual(steps[-1].cumulative_sign, cell_at_address(self.seed.as_list(), row_addr, col_addr, pm1=True))
		with self.assertRaises(ValueError):
			lineage_at(self.seed.as_list(), 0, 0, -1)

	def test_lineage_orthogonal_to_twins(self) -> None:
		row_addr = [0, 1]
		col_addr = [1, 0]
		steps = lineage_at_address(self.seed.as_list(), row_addr, col_addr)
		twins = twin_cells(self.seed.as_list(), row_addr, col_addr)
		self.assertIn("antipode", twins)
		self.assertIn("row_twins", twins)
		# Antipode address differs; lineage steps stay on original digits.
		self.assertEqual([s.row_digit for s in steps], row_addr)
		self.assertNotEqual(twins["antipode"]["row_addr"], row_addr)

	def test_reanchor_envelope_immutable(self) -> None:
		res = self.service.reanchor(
			parent_closure_id="clo_parent_abc",
			parent_content_hash="sha256:deadbeef",
			seed=self.seed,
			depth=2,
			parent_address={"row_addr": [0, 1], "col_addr": [1, 0]},
			reanchored_by={"kind": "person", "id": "ayodele", "label": "Ayodele"},
		)
		self.assertTrue(res["ok"])
		self.assertEqual(res["depth"], 2)
		prov = res["reanchor_provenance"]
		self.assertEqual(prov["schema"], "stfx.reanchor.v1")
		self.assertEqual(prov["parent_closure_id"], "clo_parent_abc")
		self.assertEqual(prov["stfxl_op"], "branch")
		self.assertEqual(prov["seed_fingerprint"], res["seed_fingerprint"])
		self.assertIn("side", res["field_summary"])

	def test_http_reanchor_and_lineage(self) -> None:
		app = FastAPI()
		app.include_router(closure_router, prefix="/closure")
		client = TestClient(app)

		reanchor = client.post(
			"/closure/reanchor",
			json={
				"parent_closure_id": "clo_x",
				"parent_content_hash": "sha256:abc",
				"seed_spec": {"lexicon": "ifa_odu", "family": "primary", "depth": 2},
				"parent_address": {"row_addr": [0, 0], "col_addr": [1, 1]},
				"reanchored_by": {"kind": "person", "id": "tester"},
			},
		)
		self.assertEqual(reanchor.status_code, 200)
		self.assertEqual(reanchor.json()["reanchor_provenance"]["schema"], "stfx.reanchor.v1")

		lineage = client.post(
			"/closure/lineage",
			json={
				"lexicon": "ifa_odu",
				"family": "primary",
				"row_addr": [0, 1],
				"col_addr": [1, 0],
				"include_twins": True,
			},
		)
		self.assertEqual(lineage.status_code, 200)
		body = lineage.json()
		self.assertTrue(body["ok"])
		self.assertEqual(len(body["steps"]), 2)
		self.assertIsNotNone(body["twins"])
		self.assertIn("antipode", body["twins"])


if __name__ == "__main__":
	unittest.main()
