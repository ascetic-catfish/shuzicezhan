extends Node
class_name MuseumExhibitEditMode
## In-hall exhibit stand editing.
##
## Activated from the HUD (or the G key). The pointer stays captured, so the
## view rotates with the mouse and the fixed center crosshair is the grab
## cursor: aim it at a stand, click to grab, aim somewhere else and click to
## drop. Every exhibit — models, images and placeholders — is now a freestanding
## stand (a framed picture stands on a plinth), so all displays travel across
## real floors only (center ray must hit walkable ground); nothing hangs on a
## wall any more. The mouse wheel rotates a grabbed stand in 15° steps.
## Validity = floor hit + minimum spacing to the other stands; a ring under the
## grabbed stand turns green (valid) / red (invalid). Esc or right-click cancels
## the current drag; Esc while idle exits editing.

signal layout_changed(exhibit_id: String, position: Vector3, yaw_degrees: float)

const INTERACT_LAYER := 1 << 2
const WORLD_MASK := 1
const PICK_DISTANCE := 32.0
const WALL_PICK_DISTANCE := 128.0
const RING_Y_OFFSET := 0.06
const STAND_FOOTPRINT := 1.5
const SPACING_STANDING := 2.7
const SPACING_WALL_WALL := 2.8
const SPACING_MIXED := 1.6
const ROTATE_STEP_DEG := 15.0
const FLOOR_MIN_NORMAL_Y := 0.55

const COLOR_HOVER := Color(0.55, 0.78, 1.0, 0.9)
const COLOR_VALID := Color(0.45, 0.9, 0.5, 0.9)
const COLOR_INVALID := Color(1.0, 0.35, 0.28, 0.9)

var main: MuseumMain
var is_active := false

var _dragging: Node3D
var _drag_kind := ""
var _drag_origin := Transform3D()
var _drag_normal := Vector3.UP
var _drag_exclude: Array[RID] = []
var _hovered: Node3D
var _ring: MeshInstance3D
var _ring_material: StandardMaterial3D
var _status_valid := true


func setup(museum_main: MuseumMain) -> void:
	main = museum_main
	_ring_material = StandardMaterial3D.new()
	_ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_material.albedo_color = COLOR_HOVER
	_ring_material.no_depth_test = true
	var torus := TorusMesh.new()
	torus.inner_radius = 0.72
	torus.outer_radius = 0.88
	torus.rings = 48
	torus.ring_segments = 12
	_ring = MeshInstance3D.new()
	_ring.name = "EditRing"
	_ring.mesh = torus
	_ring.material_override = _ring_material
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.visible = false


func toggle() -> void:
	if is_active:
		deactivate()
	else:
		activate()


func activate() -> void:
	if is_active or main == null or main.museum == null:
		return
	if main.bundle_loader == null:
		return
	if not main.player.started:
		return
	is_active = true
	# Captured-pointer mode: the view rotates with the mouse exactly like
	# normal visiting; the center crosshair is the grab cursor.
	main.player.set_edit_walk(true)
	if not main.player.is_mouse_captured() and not main.player.is_pointer_fallback_active():
		main.player.capture_mouse()
	main.hud.set_edit_mode(true)
	main.hud.set_pointer_state(main.player.is_mouse_captured(), false, false)
	main.hud.set_interact_prompt("")
	main.hud.set_edit_hint("编辑模式：准星对准展台点击抓取 · 滚轮旋转朝向 · WASD 走动 · 展台须放在地面上 · 左键放下 · Esc 退出")
	if _ring.get_parent() == null:
		main.museum_root.add_child(_ring)
	_ring.visible = false


func deactivate() -> void:
	if not is_active:
		return
	if _dragging != null:
		_cancel_drag()
	is_active = false
	_hovered = null
	_ring.visible = false
	main.player.set_edit_walk(false)
	main.hud.set_edit_mode(false)
	main.refocus_if_started()
	main.sync_pointer_state()


func _display_root() -> Node3D:
	if main == null or main.museum == null:
		return null
	return main.museum.get_node_or_null("BoundExhibits")


func _display_groups() -> Array[Node3D]:
	var groups: Array[Node3D] = []
	var root := _display_root()
	if root == null:
		return groups
	for child in root.get_children():
		if child is Node3D and (child as Node3D).is_in_group("exhibit_displays"):
			groups.append(child as Node3D)
	return groups


func _kind_of(_group: Node3D) -> String:
	## 2026-11-29：图片展品也改成独立台座（画框摆在台面上），墙面不再挂画。
	## 所有展品统一按台座处理：地面拖动 + 滚轮旋转，不再沿墙面滑动。
	return "plinth"


func _camera() -> Camera3D:
	return main.player.camera


func _center_position() -> Vector2:
	## The grab cursor is the fixed center crosshair, not the OS pointer.
	return get_viewport().get_visible_rect().size * 0.5


func _pick_display(mouse_position: Vector2) -> Node3D:
	var camera := _camera()
	if camera == null:
		return null
	var from := camera.project_ray_origin(mouse_position)
	var to := from + camera.project_ray_normal(mouse_position) * PICK_DISTANCE
	var query := PhysicsRayQueryParameters3D.create(from, to, INTERACT_LAYER)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var hit := main.player.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return null
	var collider: Object = hit.get("collider")
	while collider != null and collider is Node:
		var node := collider as Node
		if node is Node3D and (node as Node3D).is_in_group("exhibit_displays") \
				and node.has_meta("exhibit_id"):
			return node as Node3D
		collider = node.get_parent()
	return null


func _unhandled_input(event: InputEvent) -> void:
	if not is_active:
		return
	if event is InputEventMouseButton and event.pressed:
		var mouse := event as InputEventMouseButton
		if mouse.button_index == MOUSE_BUTTON_RIGHT:
			if _dragging != null:
				_cancel_drag()
			else:
				deactivate()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		var wheel := event as InputEventMouseButton
		if wheel.button_index == MOUSE_BUTTON_WHEEL_UP:
			_rotate_drag(-ROTATE_STEP_DEG)
			get_viewport().set_input_as_handled()
		elif wheel.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_rotate_drag(ROTATE_STEP_DEG)
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		if _dragging != null:
			_cancel_drag()
		else:
			deactivate()
		get_viewport().set_input_as_handled()


func handle_primary_click() -> void:
	## Called by Main when the visitor clicks while edit mode is active and the
	## pointer is captured: the center crosshair grabs or drops a display.
	if not is_active:
		return
	if _dragging != null:
		_confirm_drag()
	else:
		_try_grab()


func _process(_delta: float) -> void:
	if not is_active:
		return
	var center := _center_position()
	if _dragging != null:
		_update_drag(center)
	else:
		_update_hover(center)


func _try_grab() -> void:
	var group := _pick_display(_center_position())
	if group == null:
		return
	_dragging = group
	_drag_kind = _kind_of(group)
	_drag_origin = group.global_transform
	_drag_exclude = _display_collision_rids()
	if _drag_kind == "wall":
		_drag_normal = Vector3.UP
	else:
		_drag_normal = Vector3.UP
	main.hud.set_edit_hint("%s：转动视角选位置，滚轮旋转朝向，左键放下，右键/Esc 取消" % String(group.get_meta("exhibit_title", "展台")))
	_update_drag(_center_position())


func _display_collision_rids() -> Array[RID]:
	## Exhibit collision bodies and the player body are excluded from the wall
	## picking ray so dragging a painting never snaps to another display (or to
	## the visitor) instead of the architecture behind it.
	var out: Array[RID] = []
	for group in _display_groups():
		if not is_instance_valid(group):
			continue
		for child in group.get_children():
			if child is StaticBody3D:
				out.append((child as StaticBody3D).get_rid())
	if main != null and main.player != null:
		out.append(main.player.get_rid())
	return out


func _rotate_drag(step_degrees: float) -> void:
	## Mouse wheel rotates the grabbed stand around its own origin. Wall
	## paintings always face their wall, so rotation only applies to standing
	## displays.
	if _dragging == null or _drag_kind == "wall":
		return
	_dragging.rotation.y += deg_to_rad(step_degrees)
	_status_valid = _is_position_valid(_dragging, _dragging.global_position, _drag_kind)
	_show_ring(_dragging.global_position, COLOR_VALID if _status_valid else COLOR_INVALID)


func _floor_surface_point(mouse_position: Vector2) -> Variant:
	## Standing displays may only sit on real floors: the center ray must hit
	## walkable ground (not a wall side face) before the display moves. Returns
	## the surface point or null to keep the last position.
	var camera := _camera()
	if camera == null:
		return null
	var from := camera.project_ray_origin(mouse_position)
	var direction := camera.project_ray_normal(mouse_position)
	var query := PhysicsRayQueryParameters3D.create(
		from, from + direction * WALL_PICK_DISTANCE, WORLD_MASK, _drag_exclude
	)
	var hit := main.player.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return null
	var normal: Vector3 = hit.get("normal", Vector3.UP)
	if normal.y < FLOOR_MIN_NORMAL_Y:
		return null  # wall side / ramp hit — not walkable ground
	return hit.get("position", Vector3.ZERO)


func _wall_surface_point(mouse_position: Vector2) -> Variant:
	## Wall paintings may only sit on real wall faces: the cursor ray must hit
	## architecture (not floor/ceiling, not another display) before the display
	## moves. Returns {point, normal} or null to keep the last position.
	var camera := _camera()
	if camera == null:
		return null
	var from := camera.project_ray_origin(mouse_position)
	var direction := camera.project_ray_normal(mouse_position)
	var query := PhysicsRayQueryParameters3D.create(
		from, from + direction * WALL_PICK_DISTANCE, WORLD_MASK, _drag_exclude
	)
	var hit := main.player.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return null
	var normal: Vector3 = hit.get("normal", Vector3.UP)
	if absf(normal.y) > 0.45:
		return null  # floor or ceiling hit — not a wall face
	return {"point": hit.get("position", Vector3.ZERO), "normal": normal}


func _update_drag(mouse_position: Vector2) -> void:
	if _drag_kind == "wall":
		var wall: Variant = _wall_surface_point(mouse_position)
		if wall == null:
			return  # sticky: keep the painting on its last valid wall spot
		var point: Vector3 = wall["point"]
		var normal: Vector3 = wall["normal"]
		# Align the display's art-facing axis (-Z) with the wall face normal.
		var yaw := atan2(-normal.x, -normal.z)
		var target := Vector3(point.x, _drag_origin.origin.y, point.z)
		_dragging.global_position = target
		_dragging.rotation.y = yaw
		_status_valid = _is_position_valid(_dragging, target, _drag_kind)
		_show_ring(target, COLOR_VALID if _status_valid else COLOR_INVALID)
		return
	# Standing displays follow the center ray but only across real floors, so
	# they can never be dropped through walls, outside the hall or in mid-air.
	var floor_hit: Variant = _floor_surface_point(mouse_position)
	if floor_hit == null:
		return  # sticky: keep the stand on its last valid ground spot
	var target := floor_hit as Vector3
	_dragging.global_position = target
	_status_valid = _is_position_valid(_dragging, target, _drag_kind)
	_show_ring(target, COLOR_VALID if _status_valid else COLOR_INVALID)


func _confirm_drag() -> void:
	if _dragging == null:
		return
	var target := _dragging.global_position
	if not _is_position_valid(_dragging, target, _drag_kind):
		main.hud.set_edit_hint("位置无效：须放在地面上且不与其他展台太近（红环）")
		return
	var exhibit_id := String(_dragging.get_meta("exhibit_id", ""))
	var yaw := rad_to_deg(_dragging.global_rotation.y)
	layout_changed.emit(exhibit_id, target, yaw)
	_dragging = null
	_ring.visible = false
	main.hud.set_edit_hint("已放下：%s（编辑中，Esc 退出）" % exhibit_id)


func _cancel_drag() -> void:
	if _dragging == null:
		return
	_dragging.global_transform = _drag_origin
	_dragging = null
	_ring.visible = false
	main.hud.set_edit_hint("已取消移动")


func _update_hover(mouse_position: Vector2) -> void:
	var group := _pick_display(mouse_position)
	if group == _hovered:
		return
	_hovered = group
	if group == null:
		_ring.visible = false
		main.hud.set_edit_hint("")
		return
	var title := String(group.get_meta("exhibit_title", "展台"))
	var kind_label := "展台"
	main.hud.set_edit_hint("点击抓取%s「%s」" % [kind_label, title])
	_show_ring(group.global_position, COLOR_HOVER)


func _is_position_valid(moving: Node3D, candidate: Vector3, kind: String) -> bool:
	var bounds := _safe_bounds()
	if bounds.size.x > 0.0 and bounds.size.y > 0.0:
		if not bounds.has_point(Vector2(candidate.x, candidate.z)):
			return false
	for other in _display_groups():
		if other == moving or not is_instance_valid(other):
			continue
		var other_position := other.global_position
		if absf(other_position.y - candidate.y) > 1.0:
			continue  # other floor / level
		var distance := Vector2(
			candidate.x - other_position.x,
			candidate.z - other_position.z
		).length()
		var other_kind := _kind_of(other)
		var limit: float
		if kind == "wall" and other_kind == "wall":
			# Snapped wall positions share one coordinate with their wall
			# line; compare against the candidate so a painting relocated to
			# another wall is judged against that wall's neighbours.
			var same_plane: bool = (
				absf(other_position.x - candidate.x) < 0.4
				or absf(other_position.z - candidate.z) < 0.4
			)
			limit = SPACING_WALL_WALL if same_plane else SPACING_MIXED
		elif kind == "wall" or other_kind == "wall":
			limit = SPACING_MIXED
		else:
			limit = SPACING_STANDING
		if distance < limit:
			return false
	return true


func _safe_bounds() -> Rect2:
	if main == null or main.museum == null:
		return Rect2()
	if main.museum.has_method("get_safe_bounds"):
		return main.museum.get_safe_bounds()
	return Rect2()


func _show_ring(at: Vector3, color: Color) -> void:
	_ring_material.albedo_color = color
	_ring.global_position = Vector3(at.x, at.y + RING_Y_OFFSET, at.z)
	_ring.visible = true
