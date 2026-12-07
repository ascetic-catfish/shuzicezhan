extends RefCounted
class_name ExhibitLayoutStore
## Persists user-edited exhibit stand layouts per bundle.
##
## Layouts live in user://layouts/<bundle_id>.json as:
##   { "version": 1, "context": { "venue_id": "modern" },
##     "placements": { "<exhibit_id>": {
##       "position": [x, y, z], "rotation_y_deg": number } } }
##
## Only transforms are stored; the bundle itself is never modified, so a
## deleted layout file instantly restores the default curated arrangement.
##
## ``context`` records the venue (hall) the layout was arranged in. Stand
## positions are hall-local coordinates: after the exhibition is re-published
## into a different hall they would otherwise recreate the old hall's
## arrangement on top of the new hall's default layout. Loaders must compare
## the stored context with the current bundle and discard mismatches.

const VERSION := 1
const LAYOUT_DIR := "user://layouts"

var bundle_id := ""


static func path_for(bundle_id: String) -> String:
	return "%s/%s.json" % [LAYOUT_DIR, _safe_name(bundle_id)]


static func _safe_name(bundle_id: String) -> String:
	# Bundle ids are hex-ish, but stay defensive: keep word characters only.
	var regex := RegEx.new()
	regex.compile("[^A-Za-z0-9_-]")
	var cleaned := regex.sub(bundle_id, "_", true)
	return cleaned if not cleaned.is_empty() else "default"


func load_payload(id: String) -> Dictionary:
	## Returns the full stored payload (context + placements), or {} when no
	## valid layout file exists for ``id``.
	if id.strip_edges().is_empty():
		return {}
	var path := path_for(id)
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	return parsed.duplicate(true) if parsed is Dictionary else {}


func load_layout(id: String) -> Dictionary:
	bundle_id = id
	var payload := load_payload(id)
	var placements: Variant = payload.get("placements", {})
	return placements.duplicate(true) if placements is Dictionary else {}


func save_layout(id: String, placements: Dictionary, context: Dictionary = {}) -> bool:
	bundle_id = id
	if id.strip_edges().is_empty():
		return false
	DirAccess.make_dir_recursive_absolute(LAYOUT_DIR)
	var payload := {
		"version": VERSION,
		"bundle_id": id,
		"context": context,
		"placements": placements,
	}
	var path := path_for(id)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("[Layout] 无法写入布局文件：%s" % path)
		return false
	file.store_string(JSON.stringify(payload, "  "))
	file.close()
	return true


func clear_layout(id: String) -> bool:
	if id.strip_edges().is_empty():
		return false
	var path := path_for(id)
	if not FileAccess.file_exists(path):
		return true
	return DirAccess.remove_absolute(path) == OK
