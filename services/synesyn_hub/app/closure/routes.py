"""
closure.routes
==============

HTTP surface for the SynAxes-facing closure service (mounted at ``/closure``).
The field/collapse/twin/neighbourhood endpoints are stateless and require no
workspace; ``/closure/commit`` persists a closure commitment as a substrate
artifact with provenance (mirroring the stfx-memory export pattern).
"""

from __future__ import annotations

from typing import List, Optional

from fastapi import APIRouter, HTTPException, Request
from pydantic import BaseModel

from ..substrate.artifact_store import ArtifactStore
from .service import ClosureService, resolve_seed


router = APIRouter()
_service = ClosureService()


class SeedSpec(BaseModel):
	seed_matrix: Optional[List[List[int]]] = None
	lexicon: str = "ifa_odu"
	family: str = ""
	symbols: Optional[List[str]] = None
	depth: int = 3


class IndexSpec(SeedSpec):
	index: int = 0


class NeighbourhoodSpec(IndexSpec):
	radius: int = 8


class CommitSpec(IndexSpec):
	metadata: dict = {}


class AddressBatchSpec(SeedSpec):
	row_addrs: List[List[int]] = []
	col_addrs: List[List[int]] = []
	pm1: bool = True
	include_lineage: bool = False


class OccupancyWindowSpec(BaseModel):
	seed_matrix: Optional[List[List[int]]] = None
	lexicon: str = "ifa_odu"
	family: str = ""
	symbols: Optional[List[str]] = None
	depth: Optional[int] = None
	row_addrs: Optional[List[List[int]]] = None
	col_addrs: Optional[List[List[int]]] = None
	uv: Optional[List[List[float]]] = None
	level: int = 1
	prefix_row: List[int] = []
	prefix_col: List[int] = []
	base: int = 4
	sparse: bool = True


class ReanchorSpec(BaseModel):
	parent_closure_id: str
	parent_content_hash: str
	parent_address: Optional[dict] = None
	seed_spec: Optional[dict] = None
	seed_matrix: Optional[List[List[int]]] = None
	lexicon: str = "ifa_odu"
	family: str = ""
	symbols: Optional[List[str]] = None
	depth: int = 3
	reanchored_by: Optional[dict] = None


class LineageSpec(SeedSpec):
	row_addr: List[int] = []
	col_addr: List[int] = []
	include_twins: bool = False
	pm1: bool = True


def _resolve(spec: SeedSpec):
	try:
		return resolve_seed(
			seed_matrix=spec.seed_matrix,
			lexicon=spec.lexicon,
			family=spec.family,
			symbols=spec.symbols,
		)
	except KeyError as e:
		raise HTTPException(status_code=404, detail=str(e))
	except ValueError as e:
		raise HTTPException(status_code=400, detail=str(e))


@router.get("/lexicons")
async def list_lexicons():
	return _service.list_lexicons()


@router.post("/field")
async def field(spec: SeedSpec):
	return _service.field(_resolve(spec), spec.depth)


@router.post("/collapse")
async def collapse(spec: IndexSpec):
	return _service.collapse(_resolve(spec), spec.index, spec.depth)


@router.post("/twin")
async def twin(spec: IndexSpec):
	return _service.twin(_resolve(spec), spec.index, spec.depth)


@router.post("/neighbourhood")
async def neighbourhood(spec: NeighbourhoodSpec):
	return _service.neighbourhood(_resolve(spec), spec.index, spec.radius, spec.depth)


@router.post("/commit")
async def commit(spec: CommitSpec, request: Request):
	seed = _resolve(spec)
	repo = getattr(request.app.state, "substrate_repo", None)
	cfg = getattr(request.app.state, "cfg", None)
	if not repo or not cfg or not cfg.workspace:
		raise HTTPException(status_code=503, detail="Workspace/substrate not initialized")
	built = _service.commit_artifact(seed, spec.index, spec.depth)
	metadata = spec.metadata if isinstance(spec.metadata, dict) else {}
	prov = metadata.get("provenance", {}) if isinstance(metadata.get("provenance", {}), dict) else {}
	prov.setdefault("generated_by", "closure.commit")
	prov.setdefault("inputs", [built["provenance"]])
	metadata["provenance"] = prov
	store = ArtifactStore(cfg.workspace.artifacts_dir)
	art_id, uri, h = store.write_json(built["artifact_type"], built["payload"], "json")
	await repo.insert_artifact({
		"id": art_id,
		"artifact_type": built["artifact_type"],
		"uri": uri,
		"hash": h,
		"metadata": metadata,
	})
	await repo.commit()
	return {"ok": True, "id": art_id, "artifact_type": built["artifact_type"],
			"uri": uri, "hash": h, "recipe": built["provenance"]}


@router.post("/address/batch")
async def address_batch(spec: AddressBatchSpec):
	try:
		return _service.address_batch(
			_resolve(spec),
			spec.row_addrs,
			spec.col_addrs,
			pm1=spec.pm1,
			include_lineage=spec.include_lineage,
		)
	except ValueError as exc:
		raise HTTPException(status_code=400, detail=str(exc))


@router.post("/occupancy/window")
async def occupancy_window(spec: OccupancyWindowSpec):
	seed = None
	if spec.seed_matrix or spec.family or spec.symbols:
		seed = _resolve(SeedSpec(
			seed_matrix=spec.seed_matrix,
			lexicon=spec.lexicon,
			family=spec.family,
			symbols=spec.symbols,
			depth=int(spec.depth or 0),
		))
	try:
		return _service.occupancy_window(
			row_addrs=spec.row_addrs,
			col_addrs=spec.col_addrs,
			level=spec.level,
			prefix_row=spec.prefix_row,
			prefix_col=spec.prefix_col,
			base=spec.base,
			sparse=spec.sparse,
			seed=seed,
			depth=spec.depth,
			uv=spec.uv,
		)
	except (ValueError, KeyError) as exc:
		status = 404 if isinstance(exc, KeyError) else 400
		raise HTTPException(status_code=status, detail=str(exc))


@router.post("/reanchor")
async def reanchor(spec: ReanchorSpec):
	seed_spec = spec.seed_spec if isinstance(spec.seed_spec, dict) else {}
	try:
		seed = resolve_seed(
			seed_matrix=spec.seed_matrix if spec.seed_matrix is not None else seed_spec.get("seed_matrix"),
			lexicon=str(seed_spec.get("lexicon", spec.lexicon) or "ifa_odu"),
			family=str(seed_spec.get("family", spec.family) or ""),
			symbols=seed_spec.get("symbols", spec.symbols),
		)
		depth = int(seed_spec.get("depth", spec.depth))
		return _service.reanchor(
			parent_closure_id=spec.parent_closure_id,
			parent_content_hash=spec.parent_content_hash,
			seed=seed,
			depth=depth,
			parent_address=spec.parent_address,
			reanchored_by=spec.reanchored_by,
		)
	except KeyError as exc:
		raise HTTPException(status_code=404, detail=str(exc))
	except ValueError as exc:
		raise HTTPException(status_code=400, detail=str(exc))


@router.post("/lineage")
async def lineage(spec: LineageSpec):
	try:
		return _service.lineage(
			_resolve(spec),
			spec.row_addr,
			spec.col_addr,
			include_twins=spec.include_twins,
			pm1=spec.pm1,
		)
	except ValueError as exc:
		raise HTTPException(status_code=400, detail=str(exc))
