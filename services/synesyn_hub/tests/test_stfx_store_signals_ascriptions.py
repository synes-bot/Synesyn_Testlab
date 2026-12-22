"""Lever 1 (closure signals) + Lever 2 (ascriptions) for the Weight-axis slice."""

from __future__ import annotations

import json
import sys
import tempfile
import unittest
from pathlib import Path
from types import SimpleNamespace

from fastapi import FastAPI
from fastapi.testclient import TestClient

HERE = Path(__file__).resolve()
HUB_ROOT = HERE.parents[1]
if str(HUB_ROOT) not in sys.path:
	sys.path.insert(0, str(HUB_ROOT))

from app.config import WorkspaceConfig
from app.stfx_store.admissibility import (
	RULE_FORBIDDEN_SOURCE_TYPE,
	RULE_UNCERTAIN_MISSING_SOURCE,
	classify_source,
	classify_source_structured,
	gate_selected_candidates,
	normalize_admissibility_config,
)
from app.stfx_store.routes import router as store_router
from app.stfx_store.service import StfxStoreService


def _make_workspace(root: Path, name: str, slug: str) -> WorkspaceConfig:
	root.mkdir(parents=True, exist_ok=True)
	return WorkspaceConfig(
		name=name,
		slug=slug,
		root=root,
		substrate_dir=root / "substrate",
		artifacts_dir=root / "artifacts",
		exports_dir=root / "exports",
		logs_dir=root / "logs",
	)


class TestClosureSignalsAndAscriptions(unittest.TestCase):
	def setUp(self) -> None:
		self.tmp = tempfile.TemporaryDirectory()
		self.base = Path(self.tmp.name)
		self.source_md = self.base / "forward_remembrance.md"
		self.source_md.write_text(
			"# Forward Remembrance\n"
			"Memory and dreaming are coupled through social interpretation.\n"
			"## Human AI Agency\n"
			"Decision-making requires human agency, auditability, and repair.\n"
			"## Workshop Context\n"
			"The workshop uses scenario continuity and symbolic retrieval.\n",
			encoding="utf-8",
		)
		self.workspace = _make_workspace(self.base / "Workspace_A", "Workspace A", "workspace-a")

	def tearDown(self) -> None:
		self.tmp.cleanup()

	def _commit_linked_closures(self, service: StfxStoreService) -> dict:
		ingested = service.ingest_source(str(self.source_md))
		source_id = ingested["source_id"]
		chunks = sorted((self.workspace.root / "stfx_store" / "sources" / source_id / "chunks").glob("*.json"))
		chunk_id = chunks[0].stem
		memory = service.commit_memory(
			{
				"title": "Agency Memory",
				"summary": "Human agency constraint.",
				"symbolic_address": {"primary_seed": "primary", "tensions": ["agency"]},
				"related": {"source_ids": [source_id], "chunk_ids": [chunk_id]},
				"rationale": "Reusable agency memory.",
				"relations": [{"type": "grounds", "target": chunk_id, "rationale": "Grounded by chunk."}],
			},
			{"produced_by": "test.memory"},
		)
		primary = service.commit_closure(
			{
				"title": "Primary Closure",
				"selected": {
					"source_ids": [source_id],
					"chunk_ids": [chunk_id],
					"memory_ids": [memory["memory_id"]],
				},
				"symbolic_constraints": {"primary_seed": "primary"},
				"human_commit": {
					"committed_by": "tester",
					"decision": "commit",
					"ui_closure_artifact_id": "art_ui_primary",
				},
				"rationale": "Primary reviewable closure.",
				"relations": [
					{"type": "selects", "target": memory["memory_id"], "rationale": "Selects memory."},
					{"type": "supports", "target": chunk_id, "rationale": "Supports chunk."},
				],
			},
			{"produced_by": "test.closure_primary"},
		)
		secondary = service.commit_closure(
			{
				"title": "Secondary Closure",
				"selected": {"source_ids": [source_id], "chunk_ids": [chunk_id]},
				"symbolic_constraints": {"primary_seed": "primary"},
				"human_commit": {"committed_by": "tester", "decision": "commit"},
				"rationale": "Shares sources with primary.",
				"relations": [
					{
						"type": "mirrors",
						"target": primary["closure_id"],
						"rationale": "Mirrors primary closure.",
					}
				],
			},
			{"produced_by": "test.closure_secondary"},
		)
		return {
			"source_id": source_id,
			"chunk_id": chunk_id,
			"memory_id": memory["memory_id"],
			"primary": primary,
			"secondary": secondary,
		}

	def test_classify_source_structured_rule_ids(self) -> None:
		cfg = normalize_admissibility_config({
			"enabled": True,
			"uncertain_exclude": True,
			"forbidden_source_types": ["promotional"],
			"forbidden_produced_by_prefixes": ["llm_generation"],
			"forbidden_authorship_kinds": ["ai_summary"],
		})
		missing = classify_source_structured(None, cfg, source_id="src_missing")
		self.assertTrue(missing["is_forbidden"])
		self.assertEqual(missing["rule_id"], RULE_UNCERTAIN_MISSING_SOURCE)
		self.assertEqual(missing["rule_category"], "uncertain_provenance")

		promo = {
			"source_id": "src_promo",
			"source_type": "promotional",
			"provenance": {"produced_by": "partner", "authorship_kind": "human"},
		}
		promo_verdict = classify_source_structured(promo, cfg)
		self.assertEqual(promo_verdict["rule_id"], RULE_FORBIDDEN_SOURCE_TYPE)
		self.assertEqual(promo_verdict["matched_value"], "promotional")

		# Boolean companion stays aligned.
		forbidden, reason = classify_source(promo, cfg)
		self.assertTrue(forbidden)
		self.assertEqual(reason, promo_verdict["reason"])

	def test_gate_selected_candidates_unchanged_hard_filter(self) -> None:
		cfg = normalize_admissibility_config({
			"enabled": True,
			"uncertain_exclude": False,
			"forbidden_source_types": ["promotional"],
			"forbidden_produced_by_prefixes": [],
			"forbidden_authorship_kinds": [],
		})
		selected = [{"chunk_id": "chk_1", "source_id": "src_promo"}]
		sources = {
			"src_promo": {
				"source_id": "src_promo",
				"source_type": "promotional",
				"provenance": {"produced_by": "partner"},
			}
		}
		report = gate_selected_candidates(selected, sources, cfg)
		self.assertEqual(report["admissible"], [])
		self.assertEqual(report["leakage"], 0.0)
		self.assertTrue(report["provably_faithful"])
		self.assertEqual(len(report["policy_rejected"]), 1)
		self.assertIn("promotional", report["policy_rejected"][0]["reason"])

	def test_closure_signals_and_ascription_immutability(self) -> None:
		service = StfxStoreService(self.workspace)
		self.assertTrue((self.workspace.root / "stfx_store" / "ascriptions").exists())
		linked = self._commit_linked_closures(service)
		primary_id = linked["primary"]["closure_id"]
		closure_path = Path(linked["primary"]["path"])
		before = json.loads(closure_path.read_text(encoding="utf-8"))
		before_hash = before["content_hash"]

		service.update_config(admissibility={
			"enabled": True,
			"uncertain_exclude": True,
			"forbidden_source_types": ["promotional"],
			"forbidden_produced_by_prefixes": ["llm_generation"],
			"forbidden_authorship_kinds": ["ai_summary", "ai_inference"],
		})

		signals_res = service.get_closure_signals(primary_id)
		self.assertTrue(signals_res["ok"])
		signals = signals_res["signals"]
		self.assertEqual(signals["schema"], "stfx.closure_signals.v1")
		self.assertEqual(signals["closure_id"], primary_id)
		self.assertEqual(signals["content_hash"], before_hash)
		self.assertTrue(signals["provenance_signals"]["human_committed"])
		self.assertTrue(signals["provenance_signals"]["chain_complete"])
		self.assertEqual(signals["admissibility_signals"]["verdict"], "admissible")
		self.assertEqual(signals["admissibility_signals"]["leakage"], 0.0)
		self.assertGreaterEqual(signals["relational_signals"]["out_degree"], 1)
		self.assertIn(linked["secondary"]["closure_id"], signals["relational_signals"]["shared_source_closure_ids"])
		self.assertEqual(signals["ascription_summary"]["count"], 0)

		ascription = service.commit_ascription(primary_id, {
			"kind": "weight_override",
			"by": {"kind": "person", "id": "ayodele", "label": "Ayodele"},
			"payload": {
				"effective_magnitude": 0.92,
				"mode": "human_override",
				"provisional_snapshot": {"magnitude": 0.48},
			},
			"rationale": "Central to workshop synthesis despite low degree.",
		})
		self.assertTrue(ascription["ok"])
		self.assertTrue(str(ascription["ascription_id"]).startswith("asc_"))
		self.assertEqual(ascription["record"]["target_content_hash"], before_hash)
		self.assertEqual(ascription["record"]["schema"], "stfx.ascription.v1")

		after = json.loads(closure_path.read_text(encoding="utf-8"))
		self.assertEqual(after["content_hash"], before_hash)
		self.assertEqual(after, before)

		listed = service.list_ascriptions(primary_id, kind="weight_override")
		self.assertEqual(len(listed["ascriptions"]), 1)
		self.assertEqual(listed["ascriptions"][0]["ascription_id"], ascription["ascription_id"])

		signals_after = service.get_closure_signals(primary_id)["signals"]
		self.assertEqual(signals_after["ascription_summary"]["count"], 1)
		self.assertEqual(
			signals_after["ascription_summary"]["latest_ascription_id"],
			ascription["ascription_id"],
		)
		self.assertEqual(signals_after["content_hash"], before_hash)

		batch = service.get_closure_signals_batch(
			[primary_id, linked["secondary"]["closure_id"], "clo_missing"],
		)
		self.assertEqual(len(batch["signals"]), 2)
		self.assertEqual(batch["missing_closure_ids"], ["clo_missing"])

	def test_excluded_closure_reports_structured_rule_ids(self) -> None:
		service = StfxStoreService(self.workspace)
		canon = service.ingest_source(str(self.source_md))
		promo_path = self.workspace.root / "promo_note.md"
		promo_path.write_text("# Promo\n\nBuy our repair kit today.\n", encoding="utf-8")
		promo = service.ingest_source(str(promo_path))
		promo_source_path = self.workspace.root / "stfx_store" / "sources" / promo["source_id"] / "source.json"
		promo_record = json.loads(promo_source_path.read_text(encoding="utf-8"))
		promo_record["source_type"] = "promotional"
		promo_record["provenance"]["produced_by"] = "partner_marketing"
		promo_source_path.write_text(json.dumps(promo_record, indent=2), encoding="utf-8")
		service.rebuild_indexes()

		closure = service.commit_closure(
			{
				"title": "Mixed Provenance Closure",
				"selected": {"source_ids": [canon["source_id"], promo["source_id"]]},
				"symbolic_constraints": {"primary_seed": "primary"},
				"human_commit": {"committed_by": "tester", "decision": "commit"},
				"rationale": "Includes a promotional source for gate testing.",
			},
			{"produced_by": "test.mixed_closure"},
		)
		service.update_config(admissibility={
			"enabled": True,
			"uncertain_exclude": False,
			"forbidden_source_types": ["promotional"],
			"forbidden_produced_by_prefixes": ["llm_generation"],
			"forbidden_authorship_kinds": [],
		})
		signals = service.get_closure_signals(closure["closure_id"])["signals"]
		adm = signals["admissibility_signals"]
		self.assertEqual(adm["verdict"], "excluded")
		self.assertEqual(adm["leakage"], 0.0)
		self.assertTrue(adm["provably_faithful"])
		self.assertTrue(any(
			item.get("rule_id") == RULE_FORBIDDEN_SOURCE_TYPE and item.get("source_id") == promo["source_id"]
			for item in adm["excluded_sources"]
		))

	def test_hub_routes_for_signals_and_ascriptions(self) -> None:
		service = StfxStoreService(self.workspace)
		linked = self._commit_linked_closures(service)
		primary_id = linked["primary"]["closure_id"]
		before_hash = json.loads(Path(linked["primary"]["path"]).read_text(encoding="utf-8"))["content_hash"]

		app = FastAPI()
		app.state.cfg = SimpleNamespace(workspace=self.workspace)
		app.state.stfx_store = None
		app.include_router(store_router, prefix="/stfx-store")
		client = TestClient(app)

		single = client.get(f"/stfx-store/closures/{primary_id}/signals")
		self.assertEqual(single.status_code, 200)
		body = single.json()
		self.assertTrue(body["ok"])
		self.assertEqual(body["signals"]["schema"], "stfx.closure_signals.v1")

		batch = client.post(
			"/stfx-store/closures/signals/batch",
			json={"closure_ids": [primary_id, linked["secondary"]["closure_id"]]},
		)
		self.assertEqual(batch.status_code, 200)
		self.assertEqual(len(batch.json()["signals"]), 2)

		created = client.post(
			f"/stfx-store/closures/{primary_id}/ascriptions",
			json={
				"kind": "weight_override",
				"by": {"kind": "person", "id": "ayodele", "label": "Ayodele"},
				"payload": {"effective_magnitude": 0.8, "mode": "human_override"},
				"rationale": "Route-level override persistence check.",
			},
		)
		self.assertEqual(created.status_code, 200)
		created_body = created.json()
		self.assertTrue(created_body["ok"])
		self.assertEqual(created_body["record"]["target_content_hash"], before_hash)

		listed = client.get(f"/stfx-store/closures/{primary_id}/ascriptions?kind=weight_override")
		self.assertEqual(listed.status_code, 200)
		self.assertEqual(len(listed.json()["ascriptions"]), 1)

		after_hash = json.loads(Path(linked["primary"]["path"]).read_text(encoding="utf-8"))["content_hash"]
		self.assertEqual(after_hash, before_hash)

		missing = client.get("/stfx-store/closures/clo_does_not_exist/signals")
		self.assertEqual(missing.status_code, 404)

	def test_ingest_optional_produced_by(self) -> None:
		service = StfxStoreService(self.workspace)
		ingested = service.ingest_source(
			str(self.source_md),
			produced_by="partner.catalog@v1",
		)
		self.assertTrue(ingested["ok"])
		source_path = self.workspace.root / "stfx_store" / "sources" / ingested["source_id"] / "source.json"
		record = json.loads(source_path.read_text(encoding="utf-8"))
		self.assertEqual(record["provenance"]["produced_by"], "partner.catalog@v1")

		defaulted = service.ingest_source(str(self.source_md))
		default_path = self.workspace.root / "stfx_store" / "sources" / defaulted["source_id"] / "source.json"
		default_record = json.loads(default_path.read_text(encoding="utf-8"))
		self.assertEqual(default_record["provenance"]["produced_by"], "stfx_store.source_ingest@v0")

	def test_relational_signals_expose_outbound_inbound(self) -> None:
		service = StfxStoreService(self.workspace)
		linked = self._commit_linked_closures(service)
		primary_id = linked["primary"]["closure_id"]
		signals_res = service.get_closure_signals(primary_id)
		self.assertTrue(signals_res["ok"])
		rel = signals_res["signals"]["relational_signals"]
		self.assertGreaterEqual(rel["out_degree"], 1)
		self.assertEqual(len(rel["outbound"]), rel["out_degree"])
		self.assertEqual(len(rel["inbound"]), rel["in_degree"])
		self.assertTrue(all(edge.get("direction") == "outbound" for edge in rel["outbound"]))

		# Alias `to` must also index into relation edges.
		service.commit_memory(
			{
				"title": "Alias Target Memory",
				"summary": "Uses to instead of target.",
				"symbolic_address": {"primary_seed": "primary"},
				"related": {"source_ids": [linked["source_id"]], "chunk_ids": [linked["chunk_id"]]},
				"rationale": "Alias relation shape.",
				"relations": [{"type": "grounds", "to": linked["chunk_id"], "rationale": "to-alias"}],
			},
			{"produced_by": "test.memory_alias"},
		)
		from app.stfx_store.relation_index import build_relation_index

		chunks = []
		src_dir = self.workspace.root / "stfx_store" / "sources" / linked["source_id"] / "chunks"
		for path in src_dir.glob("*.json"):
			chunks.append(json.loads(path.read_text(encoding="utf-8")))
		memories = []
		for path in (self.workspace.root / "stfx_store" / "memories").glob("*.json"):
			memories.append(json.loads(path.read_text(encoding="utf-8")))
		index = build_relation_index(chunks, memories=memories, closures=[])
		self.assertTrue(any(edge.get("to") == linked["chunk_id"] for edge in index["edges"]))


if __name__ == "__main__":
	unittest.main()
