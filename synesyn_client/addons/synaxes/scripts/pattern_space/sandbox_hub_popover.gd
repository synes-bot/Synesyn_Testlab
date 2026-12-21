extends RefCounted
## Compact Hub connection popover helpers (URL + workspace readout).

const DEFAULT_URLS := [
	"http://127.0.0.1:17777",
	"http://127.0.0.1:8765",
]


static func normalize_base_url(raw: String) -> String:
	var url: String = String(raw).strip_edges()
	if url.is_empty():
		return DEFAULT_URLS[0]
	if not url.begins_with("http://") and not url.begins_with("https://"):
		url = "http://%s" % url
	return url.rstrip("/")


static func workspace_summary(payload: Dictionary) -> Dictionary:
	## Accept either raw GET /workspace body or transport-wrapped {ok,data}.
	var data: Dictionary = payload
	if typeof(payload.get("data", null)) == TYPE_DICTIONARY:
		data = payload["data"]
	var ws_any: Variant = data.get("workspace", data)
	if typeof(ws_any) != TYPE_DICTIONARY:
		return {"name": "", "slug": "", "root": "", "label": "No active workspace"}
	var ws: Dictionary = ws_any
	var ws_name: String = str(ws.get("name", "") if ws.get("name") != null else "").strip_edges()
	var ws_slug: String = str(ws.get("slug", "") if ws.get("slug") != null else "").strip_edges()
	var ws_root: String = str(ws.get("root", "") if ws.get("root") != null else "").strip_edges()
	if ws_name.is_empty() and ws_slug.is_empty():
		return {"name": "", "slug": "", "root": ws_root, "label": "No active workspace"}
	var label: String = ws_name if not ws_name.is_empty() else ws_slug
	if not ws_slug.is_empty() and ws_slug != ws_name:
		label = "%s (%s)" % [label, ws_slug]
	return {"name": ws_name, "slug": ws_slug, "root": ws_root, "label": label}


static func preset_urls(current: String = "") -> PackedStringArray:
	var out := PackedStringArray()
	var cur: String = normalize_base_url(current)
	if not cur.is_empty():
		out.append(cur)
	for url in DEFAULT_URLS:
		if url != cur:
			out.append(url)
	return out
