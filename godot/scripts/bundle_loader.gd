extends RefCounted
class_name MuseumBundleLoader
## Reads a local godot-bundle/2 exhibition, validates its venue contract and
## builds the runtime venue + exhibit displays. No backend or network access.

const Assets = preload("res://scripts/exhibit_assets.gd")
const Builder = preload("res://scripts/exhibit_builder.gd")
const RemoteBundle = preload("res://scripts/remote_bundle.gd")
const SCHEMA_VERSION := "godot-bundle/2"
const VENUE_SCHEMA := "venue/1"

var bundle_path := ""
var bundle_dir := ""
var manifest: Dictionary = {}
var venue: Dictionary = {}
var placements: Array = []
var exhibits: Array = []
var exhibits_by_id: Dictionary = {}
## 观众可见的策展故事线（章节顺序 / 命题 / 归属展厅）。旧包没有这一段，
## 客户端要能降级成“只有房间名”的参观。
var story: Dictionary = {}
var errors: Array[String] = []
var warnings: Array[String] = []
var anchor_ids: Array[String] = []


static func open_bundle(path_or_dir: String) -> MuseumBundleLoader:
	var loader := MuseumBundleLoader.new()
	loader._load(path_or_dir)
	return loader


func ok() -> bool:
	return errors.is_empty()


func get_title() -> String:
	var exhibition: Dictionary = manifest.get("exhibition", {})
	return String(exhibition.get("title", "未命名展览"))


func get_venue_name() -> String:
	return String(venue.get("name", "博物馆纪实"))


func find_anchor(anchor_id: String) -> Dictionary:
	for anchor in venue.get("anchors", []):
		if String(anchor.get("id", "")) == anchor_id:
			return anchor
	return {}


func instantiate_venue(parent: Node3D) -> Node3D:
	## 场馆场景开始构建前，把展览包的全部图片与 GLB 丢进后台线程并行
	## 解析——场馆构建的这段时间正好给它们跑，装载总时长大幅缩短。
	Assets.preload_bundle_media(exhibits, bundle_dir)
	var scene_path := String(venue.get("scene", ""))
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		errors.append("场馆场景不存在：%s" % scene_path)
		return null
	var packed := load(scene_path) as PackedScene
	if packed == null:
		errors.append("场馆场景无法加载：%s" % scene_path)
		return null
	var instance := packed.instantiate()
	if not instance is Node3D:
		errors.append("场馆场景根节点不是 Node3D：%s" % scene_path)
		instance.queue_free()
		return null
	var venue_root := instance as Node3D
	for required_method in ["get_anchor_count", "get_materials", "get_tour_length", "get_tour_points", "get_tour_labels", "get_room_info", "get_mesh_metrics", "hide_all_placeholders", "set_anchor_debug_visible", "is_anchor_debug_visible"]:
		if not venue_root.has_method(required_method):
			errors.append("场馆场景缺少 API：%s（%s）" % [required_method, scene_path])
			venue_root.queue_free()
			return null
	parent.add_child(venue_root)
	_validate_venue_anchors(venue_root, scene_path)
	if not errors.is_empty():
		venue_root.queue_free()
		return null
	return venue_root


## Web builds fetch bundle media over HTTP after the hall is already standing, so
## the exhibit builder keeps a list of pedestals whose GLB has not arrived yet.
## main.gd drains it through this handle.
var exhibit_builder = null


func build_exhibits(museum: Node3D) -> Node3D:
	if not errors.is_empty():
		return null
	var builder = Builder.new(bundle_dir, museum.get_materials())
	var root := builder.build(museum, placements, exhibits_by_id)
	exhibit_builder = builder
	for message in builder.errors:
		errors.append(message)
	for message in builder.warnings:
		warnings.append(message)
	return root


func summary() -> Dictionary:
	var counts := {"images": 0, "models": 0, "audio": 0}
	for exhibit in exhibits:
		var media: Dictionary = exhibit.get("media", {})
		counts["images"] += (media.get("images", []) as Array).size()
		counts["models"] += (media.get("models", []) as Array).size()
		counts["audio"] += (media.get("audio", []) as Array).size()
	return {
		"bundle_path": bundle_path,
		"bundle_dir": bundle_dir,
		"schema_version": manifest.get("schema_version", ""),
		"title": get_title(),
		"venue_id": venue.get("venue_id", ""),
		"venue_name": get_venue_name(),
		"exhibit_count": exhibits.size(),
		"placement_count": placements.size(),
		"anchor_count": anchor_ids.size(),
		"media_counts": counts,
		"warnings": warnings.duplicate(),
		"errors": errors.duplicate(),
	}


static func find_latest_bundle() -> String:
	var root := ProjectSettings.globalize_path("res://")
	var exports_dir := (root + "../data/exports").simplify_path()
	var directory := DirAccess.open(exports_dir)
	if directory == null:
		return ""
	var best_path := ""
	var best_mtime := -1
	for folder in directory.get_directories():
		var manifest_path := exports_dir.path_join(folder).path_join("exhibition.json")
		if not FileAccess.file_exists(manifest_path):
			continue
		var mtime := int(FileAccess.get_modified_time(manifest_path))
		if mtime > best_mtime:
			best_mtime = mtime
			best_path = manifest_path
	return best_path


func _load(path_or_dir: String) -> void:
	bundle_path = _resolve_manifest_path(path_or_dir)
	if bundle_path.is_empty():
		errors.append("找不到 exhibition.json：%s" % path_or_dir)
		return
	bundle_dir = bundle_path.get_base_dir()
	manifest = _read_json(bundle_path)
	if manifest.is_empty():
		return
	if String(manifest.get("schema_version", "")) != SCHEMA_VERSION:
		errors.append("bundle schema 不是 %s（实际 %s）" % [SCHEMA_VERSION, manifest.get("schema_version", "")])
		return
	var venue_block: Dictionary = manifest.get("venue", {})
	var venue_relative := String(venue_block.get("manifest", "venue.json"))
	var venue_path := Assets.safe_join(bundle_dir, venue_relative)
	if venue_path.is_empty() or not _json_available(venue_path):
		errors.append("bundle 内缺少 venue.json")
		return
	venue = _read_json(venue_path)
	if venue.is_empty():
		return
	if String(venue.get("schema_version", "")) != VENUE_SCHEMA:
		errors.append("venue schema 不是 %s" % VENUE_SCHEMA)
		return
	var expected_venue_id := String(venue_block.get("id", ""))
	if expected_venue_id.is_empty() or expected_venue_id != String(venue.get("venue_id", "")):
		errors.append("manifest.venue.id 与 venue.json 不一致")
		return
	anchor_ids.clear()
	for anchor in venue.get("anchors", []):
		if anchor is Dictionary:
			anchor_ids.append(String(anchor.get("id", "")))
	# Extra slots only carry mount geometry now; they are not a capacity budget.
	for slot in venue.get("extra_slots", []):
		if slot is Dictionary:
			anchor_ids.append(String(slot.get("id", "")))
	var core_anchor_count := (venue.get("anchors", []) as Array).size()
	if core_anchor_count < 10 or core_anchor_count > 15:
		errors.append("场馆核心锚点数量必须在 10–15 之间")
		return
	if anchor_ids.size() > 90:
		errors.append("锚点+扩展槽位总数不得超过 90")
		return
	_parse_story()
	_sync_story_rooms()
	_parse_exhibits()
	_parse_placements()
	_validate_media()
	if placements.is_empty():
		errors.append("bundle 没有展品放置记录")


func _resolve_manifest_path(path_or_dir: String) -> String:
	var raw := path_or_dir.strip_edges()
	if raw.is_empty():
		return ""
	if RemoteBundle.is_remote(raw):
		var remote := raw.trim_suffix("/")
		if remote.ends_with(".json"):
			return remote
		return remote + "/exhibition.json"
	var candidates: Array[String] = []
	var normalized := raw.replace("\\", "/")
	if normalized.ends_with(".json"):
		candidates.append(normalized)
	else:
		candidates.append(normalized.trim_suffix("/") + "/exhibition.json")
	if not normalized.is_absolute_path():
		var project_root := ProjectSettings.globalize_path("res://")
		candidates.append((project_root + normalized).simplify_path())
		candidates.append((project_root + "../" + normalized).simplify_path())
	for candidate in candidates:
		if FileAccess.file_exists(candidate):
			return candidate
	return ""


func _parse_story() -> void:
	story = {}
	var raw: Variant = manifest.get("story", {})
	if not raw is Dictionary:
		return
	var block: Dictionary = raw
	var chapters: Array = []
	for item in block.get("chapters", []):
		if not item is Dictionary:
			continue
		var chapter: Dictionary = item
		if String(chapter.get("room_id", "")).is_empty():
			warnings.append("章节缺少 room_id，已跳过：%s" % chapter.get("name", ""))
			continue
		chapters.append(chapter)
	if chapters.is_empty():
		return
	story = {
		"title": String(block.get("title", "")),
		"thesis": String(block.get("thesis", "")),
		"chapters": chapters,
	}


func _sync_story_rooms() -> void:
	## 场馆改版后，旧展览包的 story 章节仍引用相同 room_id，但 room_name /
	## entry 可能已经变化（例如画廊扩建后房间改名、入口移动）。章节的主题
	## 文案保留，只把「房间相关」的字段对齐到当前 res://venues/<id>/venue.json，
	## 让章节卡、导览目标与 HUD 小地图不在旧房间坐标上工作。
	if not has_story():
		return
	var venue_id := String(venue.get("venue_id", ""))
	if venue_id.is_empty():
		return
	var active_path := "res://venues/%s/venue.json" % venue_id
	if not FileAccess.file_exists(active_path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(active_path))
	if not parsed is Dictionary:
		return
	var rooms: Dictionary = {}
	for raw in (parsed as Dictionary).get("rooms", []):
		if raw is Dictionary:
			rooms[String((raw as Dictionary).get("id", ""))] = raw
	if rooms.is_empty():
		return
	for chapter in get_chapters():
		if not chapter is Dictionary:
			continue
		var room_id := String((chapter as Dictionary).get("room_id", ""))
		if not rooms.has(room_id):
			continue
		var room: Dictionary = rooms[room_id]
		(chapter as Dictionary)["room_name"] = String(room.get("name", (chapter as Dictionary).get("room_name", "")))
		(chapter as Dictionary)["room_name_en"] = String(room.get("name_en", (chapter as Dictionary).get("room_name_en", "")))
		if room.get("entry") is Dictionary:
			(chapter as Dictionary)["entry"] = (room["entry"] as Dictionary).duplicate(true)
		var next_id := String((chapter as Dictionary).get("next_room_id", ""))
		if rooms.has(next_id):
			(chapter as Dictionary)["next_room_name"] = String((rooms[next_id] as Dictionary).get("name", (chapter as Dictionary).get("next_room_name", "")))


func has_story() -> bool:
	return not (story.get("chapters", []) as Array).is_empty()


func get_story_thesis() -> String:
	return String(story.get("thesis", ""))


func get_chapters() -> Array:
	return story.get("chapters", [])


func chapter_for_room(room_id: String) -> Dictionary:
	for chapter in get_chapters():
		if chapter is Dictionary and String(chapter.get("room_id", "")) == room_id:
			return chapter
	return {}


func chapter_for_exhibit(exhibit_id: String) -> Dictionary:
	for chapter in get_chapters():
		if not chapter is Dictionary:
			continue
		if exhibit_id in (chapter.get("exhibit_ids", []) as Array):
			return chapter
	return {}


func _parse_exhibits() -> void:
	exhibits.clear()
	exhibits_by_id.clear()
	var raw_exhibits: Variant = manifest.get("exhibits", [])
	if not raw_exhibits is Array or (raw_exhibits as Array).is_empty():
		errors.append("bundle 没有 exhibits")
		return
	for item in raw_exhibits:
		if not item is Dictionary:
			errors.append("exhibits 中存在非对象条目")
			continue
		var exhibit: Dictionary = item
		var exhibit_id := String(exhibit.get("id", ""))
		if exhibit_id.is_empty():
			errors.append("展品缺少 id")
			continue
		if exhibits_by_id.has(exhibit_id):
			errors.append("展品 id 重复：%s" % exhibit_id)
			continue
		var label: Dictionary = exhibit.get("label", {})
		exhibit["_overview"] = String(label.get("overview", ""))
		exhibit["_introduction"] = String(label.get("introduction", ""))
		var chapter: Dictionary = exhibit.get("chapter", {})
		exhibit["_chapter"] = chapter if chapter is Dictionary else {}
		exhibits_by_id[exhibit_id] = exhibit
		exhibits.append(exhibit)


func _parse_placements() -> void:
	placements.clear()
	var raw_placements: Variant = manifest.get("placements", [])
	if not raw_placements is Array:
		errors.append("bundle.placements 不是数组")
		return
	var used_anchors: Dictionary = {}
	var used_exhibits: Dictionary = {}
	for item in raw_placements:
		if not item is Dictionary:
			continue
		var placement: Dictionary = item
		var anchor_id := String(placement.get("anchor_id", ""))
		var exhibit_id := String(placement.get("exhibit_id", ""))
		if not anchor_id in anchor_ids:
			errors.append("placement 引用了未知锚点：%s" % anchor_id)
			continue
		if not exhibits_by_id.has(exhibit_id):
			errors.append("placement 引用了未知展品：%s" % exhibit_id)
			continue
		# 一个锚点可以被多件展品复用：只要 placement 自带 position，
		# 锚点就只是展具类型的来源，不再是“唯一展位”。策展规划器会这样做。
		var has_position_override: bool = placement.get("position") is Array \
			and (placement.get("position") as Array).size() == 3
		if used_anchors.has(anchor_id) and not has_position_override:
			errors.append("一个锚点被重复分配：%s" % anchor_id)
			continue
		if used_exhibits.has(exhibit_id):
			errors.append("一个展品被重复放置：%s" % exhibit_id)
			continue
		var display := String(placement.get("display", "placeholder"))
		if not display in ["image", "model", "placeholder"]:
			display = "placeholder"
		# Optional position override: lets a placement sit anywhere in the hall
		# (slot budget relief and user-edited layouts). Invalid values fall back
		# to the slot transform with a warning.
		var copy := placement.duplicate(true)
		copy["display"] = display
		var override_position: Variant = placement.get("position", null)
		if override_position is Array:
			if (override_position as Array).size() == 3:
				var values: Array = override_position
				var numeric := true
				for value in values:
					if not (value is float or value is int):
						numeric = false
						break
				if numeric:
					copy["has_position_override"] = true
				else:
					warnings.append("placement 位置覆盖非法（需 3 个数字），已回落锚点：%s" % anchor_id)
					copy.erase("position")
			else:
				warnings.append("placement 位置覆盖非法（需 3 个数字），已回落锚点：%s" % anchor_id)
				copy.erase("position")
		var override_yaw: Variant = placement.get("rotation_y_deg", null)
		if override_yaw is float or override_yaw is int:
			copy["has_yaw_override"] = true
		elif placement.has("rotation_y_deg"):
			warnings.append("placement 朝向覆盖非法（需数字），已回落锚点：%s" % anchor_id)
			copy.erase("rotation_y_deg")
		placements.append(copy)
		used_anchors[anchor_id] = true
		used_exhibits[exhibit_id] = true
	for exhibit in exhibits:
		var exhibit_id := String(exhibit.get("id", ""))
		if not used_exhibits.has(exhibit_id):
			warnings.append("展品没有 placement：%s" % exhibit_id)
	if not errors.is_empty():
		return
	if placements.is_empty():
		errors.append("bundle 的 placements 为空")


func _validate_media() -> void:
	for exhibit in exhibits:
		var media: Dictionary = exhibit.get("media", {})
		for group in ["images", "models", "audio"]:
			var entries: Variant = media.get(group, [])
			if not entries is Array:
				warnings.append("展品 %s 的 media.%s 不是数组" % [exhibit.get("id", ""), group])
				continue
			for entry in entries:
				if not entry is Dictionary:
					continue
				var file := String(entry.get("file", ""))
				var resolved := Assets.safe_join(bundle_dir, file)
				if RemoteBundle.is_remote(resolved):
					# Web: media is fetched on demand, so "not in the byte cache"
					# is the normal state at load time (models are streamed in
					# after the hall is standing). Download failures are reported
					# by the streamer instead of flooding the warning list here.
					continue
				if resolved.is_empty() or not FileAccess.file_exists(resolved):
					warnings.append("媒体文件缺失：%s/%s" % [exhibit.get("id", ""), file])


func _validate_venue_anchors(museum: Node3D, scene_path: String = "") -> void:
	var anchors_root := museum.get_node_or_null("Anchors")
	if anchors_root == null:
		errors.append("场馆场景缺少 Anchors：%s" % scene_path)
		return
	# 1) Every anchor the bundle manifest refers to must still exist in the scene.
	# A manifest is a historical snapshot: a venue redesign may move, rotate or
	# extend its anchors, while old bundles keep their explicit placement
	# positions. Only the anchor IDs are a hard contract.
	for anchor in venue.get("anchors", []):
		if not anchor is Dictionary:
			continue
		var anchor_id := String(anchor.get("id", ""))
		if anchors_root.get_node_or_null(anchor_id) == null:
			errors.append("场馆场景缺少锚点：%s（%s）" % [anchor_id, scene_path])
	# 2) The scene must agree with the venue spec that is active right now
	# (museum.venue is freshly loaded from res://venues/<id>/venue.json), not with
	# the older copy embedded in the bundle.
	var spec: Variant = museum.get("venue")
	if not spec is Dictionary:
		return
	var current_anchors: Array = []
	current_anchors.append_array((spec as Dictionary).get("anchors", []))
	current_anchors.append_array((spec as Dictionary).get("extra_slots", []))
	for anchor in current_anchors:
		if not anchor is Dictionary:
			continue
		var anchor_id := String(anchor.get("id", ""))
		var marker := anchors_root.get_node_or_null(anchor_id) as Marker3D
		if marker == null:
			errors.append("场馆场景缺少当前 venue.json 的锚点：%s（%s）" % [anchor_id, scene_path])
			continue
		var position: Array = anchor.get("position", [])
		if position.size() != 3:
			errors.append("venue 锚点坐标非法：%s" % anchor_id)
			continue
		var expected := Vector3(float(position[0]), float(position[1]), float(position[2]))
		if marker.position.distance_to(expected) > 0.06:
			errors.append("场馆场景与当前 venue.json 的锚点位置不一致：%s" % anchor_id)
		var expected_yaw := deg_to_rad(float(anchor.get("rotation_y_deg", 0.0)))
		if absf(angle_difference(marker.rotation.y, expected_yaw)) > deg_to_rad(0.5):
			errors.append("场馆场景与当前 venue.json 的锚点旋转不一致：%s" % anchor_id)


func _json_available(path: String) -> bool:
	if RemoteBundle.is_remote(path):
		return RemoteBundle.json_cache.has(path)
	return FileAccess.file_exists(path)


func _read_json(path: String) -> Dictionary:
	if RemoteBundle.is_remote(path):
		var cached: Dictionary = RemoteBundle.json_cache.get(path, {})
		if cached.is_empty():
			errors.append("远程 JSON 未预取：%s" % path)
			return {}
		return cached
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		errors.append("无法打开 JSON：%s" % path)
		return {}
	var text := file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		errors.append("JSON 解析失败：%s" % path)
		return {}
	return parsed
