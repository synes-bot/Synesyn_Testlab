"""Closure signal + ascription service methods (ADR-002 Levers 1 & 2).

Kept separate from service.py so the core store service stays under the soft
line-limit while Weight-axis signal/ascription surface area can grow.
"""

from __future__ import annotations

from typing import Any, Dict

from .admissibility import normalize_admissibility_config
from .ascriptions import append_ascription_record, list_ascription_records
from .atomic_io import read_json
from .closure_signals import build_closure_signals
from .schemas import validate_closure_record


class StfxStoreSignalsMixin:
	def get_closure(self, closure_id: str) -> Dict[str, Any]:
		cid = str(closure_id or "").strip()
		if not cid:
			raise ValueError("closure_id is required")
		path = self.paths.closure_path(cid)
		if not path.exists():
			raise KeyError(f"closure not found: {cid}")
		record = read_json(path)
		validate_closure_record(record)
		return record

	def _relation_index_or_empty(self) -> Dict[str, Any]:
		self._ensure_indexes_present()
		path = self.paths.index_path("relation_index.json")
		if not path.exists():
			return {"edges": [], "by_type": {}, "reverse": {}}
		index = read_json(path)
		return index if isinstance(index, dict) else {"edges": [], "by_type": {}, "reverse": {}}

	def _admissibility_cfg(self, override: Dict[str, Any] | None = None) -> Dict[str, Any]:
		manifest = self.load_manifest()
		base = normalize_admissibility_config(manifest.get("admissibility", {}))
		if override is None:
			return base
		merged = dict(base)
		merged.update(override if isinstance(override, dict) else {})
		return normalize_admissibility_config(merged)

	def get_closure_signals(
		self,
		closure_id: str,
		admissibility_override: Dict[str, Any] | None = None,
	) -> Dict[str, Any]:
		closure = self.get_closure(closure_id)
		closures = self._load_closures()
		sources_by_id = self._source_by_id()
		chunks = self._load_chunks()
		memories = self._load_memories()
		ascriptions = list_ascription_records(self.paths, str(closure["closure_id"]))
		signals = build_closure_signals(
			closure,
			sources_by_id=sources_by_id,
			relation_index=self._relation_index_or_empty(),
			closures=closures,
			ascriptions=ascriptions,
			admissibility_cfg=self._admissibility_cfg(admissibility_override),
			chunk_ids={str(chunk.get("chunk_id", "")).strip() for chunk in chunks if chunk.get("chunk_id")},
			memory_ids={str(memory.get("memory_id", "")).strip() for memory in memories if memory.get("memory_id")},
		)
		return {"ok": True, "signals": signals}

	def get_closure_signals_batch(
		self,
		closure_ids: list[str],
		admissibility_override: Dict[str, Any] | None = None,
	) -> Dict[str, Any]:
		if not isinstance(closure_ids, list):
			raise ValueError("closure_ids must be a list")
		requested = [str(item or "").strip() for item in closure_ids if str(item or "").strip()]
		ordered: list[str] = []
		seen: set[str] = set()
		for cid in requested:
			if cid not in seen:
				ordered.append(cid)
				seen.add(cid)

		closures = self._load_closures()
		closures_by_id = {str(item.get("closure_id", "")).strip(): item for item in closures}
		sources_by_id = self._source_by_id()
		chunks = self._load_chunks()
		memories = self._load_memories()
		relation_index = self._relation_index_or_empty()
		adm_cfg = self._admissibility_cfg(admissibility_override)
		chunk_ids = {str(chunk.get("chunk_id", "")).strip() for chunk in chunks if chunk.get("chunk_id")}
		memory_ids = {str(memory.get("memory_id", "")).strip() for memory in memories if memory.get("memory_id")}

		signals_out: list[Dict[str, Any]] = []
		missing: list[str] = []
		for cid in ordered:
			closure = closures_by_id.get(cid)
			if closure is None:
				missing.append(cid)
				continue
			ascriptions = list_ascription_records(self.paths, cid)
			signals_out.append(
				build_closure_signals(
					closure,
					sources_by_id=sources_by_id,
					relation_index=relation_index,
					closures=closures,
					ascriptions=ascriptions,
					admissibility_cfg=adm_cfg,
					chunk_ids=chunk_ids,
					memory_ids=memory_ids,
				)
			)
		return {"ok": True, "signals": signals_out, "missing_closure_ids": missing}

	def list_ascriptions(self, closure_id: str, kind: str | None = None) -> Dict[str, Any]:
		self.get_closure(closure_id)
		records = list_ascription_records(self.paths, closure_id, kind=kind)
		return {"ok": True, "closure_id": str(closure_id).strip(), "ascriptions": records}

	def commit_ascription(self, closure_id: str, payload: Dict[str, Any]) -> Dict[str, Any]:
		closure = self.get_closure(closure_id)
		before_hash = str(closure.get("content_hash", "")).strip()
		result = append_ascription_record(self.paths, closure, payload)
		after = self.get_closure(closure_id)
		after_hash = str(after.get("content_hash", "")).strip()
		if after_hash != before_hash:
			raise RuntimeError("ascription write mutated closure content_hash")
		return result
