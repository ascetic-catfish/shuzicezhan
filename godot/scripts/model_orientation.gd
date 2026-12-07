extends RefCounted
class_name MuseumModelOrientation
## Manual front-facing corrections for exhibit GLB models.
##
## GLB/glTF has no "front" axis convention and the bundle carries no orientation
## metadata, so a model whose authored front faces away its plaque cannot be
## corrected automatically without inventing data. Instead every correction is an
## explicit, human-verified value with rendered evidence:
##   docs/godot/gate12/REPORT.md  (per-model judgement)
##   docs/godot/gate12/turntable/ (4 yaw renders per model)
##   godot/assets/model_orientation.json (data source, schema model-orientation/1)
##
## Contract: `yaw_deg` is the rotation around +Y (degrees) that turns the model's
## front toward +Z. The label panel camera sits on +Z, so the panel applies the
## value as-is; the in-world display adds 180° so the front faces its plaque /
## approaching visitor (display-local -Z). Missing entries mean "no correction"
## (yaw 0), which is the honest default for unknown assets.
##
## Up-axis (pitch) corrections are RETIRED as of 2026-11-25: the museum-scan
## GLBs now carry their verified orientation inside the files themselves
## (asset.extras.up_axis_fixed + a baked root wrapper rotation, written by
## tools/fix_glb_up_axis.py), so load_glb()/attach_model() apply no pitch at
## all. Do not reintroduce per-asset pitch entries here — a pitch on a baked
## file would rotate it twice.

const JSON_PATH := "res://assets/model_orientation.json"

static var _loaded := false
static var _models: Dictionary = {}


static func release_exit_cache() -> void:
	## 退出时清空静态缓存（见 exhibit_assets.release_exit_cache 的说明）。
	_models.clear()
	_loaded = false


static func yaw_deg(asset_id: String) -> float:
	_ensure_loaded()
	var entry: Variant = _models.get(asset_id, {})
	if entry is Dictionary:
		return float((entry as Dictionary).get("yaw_deg", 0.0))
	return 0.0


static func has_entry(asset_id: String) -> bool:
	_ensure_loaded()
	return _models.has(asset_id)


static func entry_count() -> int:
	_ensure_loaded()
	return _models.size()


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(JSON_PATH):
		return
	var file := FileAccess.open(JSON_PATH, FileAccess.READ)
	if file == null:
		return
	var text := file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		return
	var models: Variant = (parsed as Dictionary).get("models", {})
	if models is Dictionary:
		_models = models
