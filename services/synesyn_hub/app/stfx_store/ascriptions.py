"""Append-only ascription / weight_override audit records (ADR-002 Lever 2).

Records pin a target closure_id + content_hash and never mutate stfx.closure.v1.
payload is consumer-owned JSON; stfx_store validates the envelope only.
"""

from __future__ import annotations

from pathlib import Path
from typing import Any, Dict, List, Optional

from .atomic_io import read_json, write_json_atomic
from .paths import StfxStorePaths
from .records import content_hash, make_ascription_id, utc_now
from .schemas import ASCRIPTION_SCHEMA, validate_ascription_record


def list_ascription_records(
	paths: StfxStorePaths,
	closure_id: str,
	*,
	kind: Optional[str] = None,
) -> List[Dict[str, Any]]:
	closure_id = str(closure_id or "").strip()
	if not closure_id:
		raise ValueError("closure_id is required")
	directory = paths.ascriptions_for_closure_dir(closure_id)
	if not directory.exists():
		return []
	records: List[Dict[str, Any]] = []
	for path in sorted(directory.glob("*.json")):
		record = read_json(path)
		validate_ascription_record(record)
		if kind is not None and str(record.get("kind", "")).strip() != str(kind).strip():
			continue
		records.append(record)
	records.sort(key=lambda item: (str(item.get("created_at", "")), str(item.get("ascription_id", ""))))
	return records


def _hashable_ascription_body(record: Dict[str, Any]) -> Dict[str, Any]:
	body = dict(record)
	body.pop("content_hash", None)
	return body


def append_ascription_record(
	paths: StfxStorePaths,
	closure: Dict[str, Any],
	payload: Dict[str, Any],
) -> Dict[str, Any]:
	"""Create an immutable ascription record for an existing closure."""
	if not isinstance(payload, dict):
		raise ValueError("ascription payload must be an object")

	closure_id = str(closure.get("closure_id", "")).strip()
	if not closure_id:
		raise ValueError("target closure_id is required")
	target_content_hash = str(closure.get("content_hash", "")).strip()
	if not target_content_hash:
		raise ValueError("target closure content_hash is required")

	kind = str(payload.get("kind", "")).strip()
	if not kind:
		raise ValueError("kind is required")
	rationale = str(payload.get("rationale", "")).strip()
	if not rationale:
		raise ValueError("rationale is required")
	by = payload.get("by", {})
	if not isinstance(by, dict):
		raise ValueError("by must be an object")
	consumer_payload = payload.get("payload", {})
	if not isinstance(consumer_payload, dict):
		raise ValueError("payload must be an object")

	existing = list_ascription_records(paths, closure_id)
	prev_ascription_id = None
	if existing:
		prev_ascription_id = str(existing[-1].get("ascription_id", "")).strip() or None

	requested_prev = payload.get("prev_ascription_id", None)
	if requested_prev is not None:
		prev_ascription_id = str(requested_prev).strip() or None

	ascription_id = str(payload.get("ascription_id", "")).strip() or make_ascription_id(kind)
	ascription_path = paths.ascription_path(closure_id, ascription_id)
	if ascription_path.exists():
		raise ValueError(f"ascription_id already exists: {ascription_id}")

	record: Dict[str, Any] = {
		"schema": ASCRIPTION_SCHEMA,
		"ascription_id": ascription_id,
		"target_closure_id": closure_id,
		"target_content_hash": target_content_hash,
		"prev_ascription_id": prev_ascription_id,
		"kind": kind,
		"by": {
			"kind": str(by.get("kind", "")).strip(),
			"id": str(by.get("id", "")).strip(),
			"label": str(by.get("label", "")).strip(),
		},
		"payload": consumer_payload,
		"rationale": rationale,
		"created_at": str(payload.get("created_at", "")).strip() or utc_now(),
	}
	record["content_hash"] = content_hash(str(_hashable_ascription_body(record)))
	validate_ascription_record(record)
	write_json_atomic(ascription_path, record)
	return {
		"ok": True,
		"ascription_id": ascription_id,
		"path": str(ascription_path),
		"record": record,
	}


def ascription_dir_exists(paths: StfxStorePaths) -> bool:
	return Path(paths.ascriptions_dir).exists()
