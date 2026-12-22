extends CharacterBody3D
class_name MuseumPlayer
## First-person visitor controller for the museum.
##
## Movement is deliberately conservative: no jump, a grounded capsule, 0.6 m
## floor snap, a 48 degree slope limit and a hard respawn guard. The visible
## staircase is decorative; a single invisible ramp is the collision surface.
##
## Pointer lock is preferred but not required. If the platform rejects pointer
## lock, the player switches to a visible-cursor fallback: hold the left mouse
## button to look, release to click, and use the keyboard normally. The same
## fallback is used around the CanvasLayer exhibit labels.

signal mouse_capture_changed(captured: bool)
signal pointer_fallback_changed(active: bool)
signal primary_clicked
signal fell_from_height(from_y: float)
## 越过正门门线（走出大门）时发出一次，由 main 执行"退出展馆"。
signal venue_exit_requested

const WALK_SPEED := 3.2
const RUN_SPEED := 5.5
const GROUND_ACCELERATION := 16.0
const GROUND_FRICTION := 18.0
const GRAVITY := 22.0
const MOUSE_SENSITIVITY := 0.0021
const PITCH_LIMIT := 1.35
const FALL_GUARD_Y := -3.0
var safe_bounds := Rect2(-44.0, -34.0, 88.0, 72.0)
## 越过正门线多少米算"走出大门"（约一步出门口即触发）。
const EXIT_GATE_DEPTH := 1.2
const CAPTURE_TIMEOUT_MS := 1200
const DRAG_CLICK_THRESHOLD := 7.0

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D

var spawn_point := Vector3.ZERO
var spawn_yaw := 0.0
var started := false
var automation := false

var _captured := false
var _fallback_active := false
var _force_fallback := false
var _ui_locked := false
var _edit_walk := false
var _capture_pending := false
var _capture_started_ms := 0
## Web 指针锁定桥：真实锁定状态由浏览器 pointerlockchange/error 事件驱动，
## 不再用固定超时武断判定（超时只作为事件丢失时的兜底）。
var _web_bridge := false
var _web_pointer_state := ""
var _web_pointer_cb = null
var _web_lock_error := false
var _capture_deferred := false
var _pitch := 0.0
var _head_bob_phase := 0.0
var _drag_active := false
var _drag_moved := 0.0
var _autopilot_enabled := false
var _autopilot_target := Vector3.ZERO
var _autopilot_speed := WALK_SPEED
var _fall_guard_armed := true
## true 时走出正门/场馆边界触发"退出展馆"（正式参观）；false 保持旧行为
## （出界传回入口），供自动化测试与巡检工具使用。由 main.gd 按运行模式设置。
var exit_on_leave_bounds := false
## 正门门线判定数据：origin=门洞墙内侧点，outward=门外方向单位向量（ZERO=无效）。
var exit_gate_origin := Vector3.ZERO
var exit_gate_outward := Vector3.ZERO
var _exit_gate_inside := false
var _exit_requested := false


func _ready() -> void:
	spawn_point = global_position
	spawn_yaw = rotation.y
	floor_snap_length = 0.6
	floor_max_angle = deg_to_rad(48.0)
	up_direction = Vector3.UP
	motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	automation = "--gate-test" in OS.get_cmdline_user_args() \
		or "--benchmark" in OS.get_cmdline_user_args() \
		or "--benchmark-gate3" in OS.get_cmdline_user_args() \
		or "--capture-gate1" in OS.get_cmdline_user_args() \
		or "--capture-gate2" in OS.get_cmdline_user_args() \
		or "--capture-gate3" in OS.get_cmdline_user_args() \
		or "--gate2-test" in OS.get_cmdline_user_args() \
		or "--gate3-test" in OS.get_cmdline_user_args()
	_force_fallback = "--force-pointer-fallback" in OS.get_cmdline_user_args()
	camera.position = Vector3.ZERO
	if automation:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_fall_guard_armed = true
	if OS.has_feature("web"):
		_install_web_pointer_bridge()


func _install_web_pointer_bridge() -> void:
	## Track the real DOM pointer-lock state. Godot's Input.mouse_mode setter is
	## asynchronous on the Web and a rejected request leaves the game thinking it
	## is captured while the OS cursor is still visible (crosshair + cursor split).
	if not OS.has_feature("web"):
		return
	_web_pointer_cb = JavaScriptBridge.create_callback(Callable(self, "_on_web_pointer_event"))
	var window = JavaScriptBridge.get_interface("window")
	if window == null:
		return
	var initial: Variant = JavaScriptBridge.eval(
		"(function(){var st={state:(document.pointerLockElement?'locked':'unlocked'),errors:0};"
		+ "window.__museumPointerState=st;"
		+ "window.__museumInstallPointerBridge=function(cb){window.__museumPointerLockCb=cb;"
		+ "if(window.__museumPointerInstalled)return;window.__museumPointerInstalled=true;"
		+ "document.addEventListener('pointerlockchange',function(){var s=document.pointerLockElement?'locked':'unlocked';"
		+ "window.__museumPointerState.state=s;if(window.__museumPointerLockCb)window.__museumPointerLockCb(s);});"
		+ "document.addEventListener('pointerlockerror',function(){window.__museumPointerState.errors++;"
		+ "if(window.__museumPointerLockCb)window.__museumPointerLockCb('error');});};"
		+ "return st.state;})()",
		true
	)
	window.__museumInstallPointerBridge(_web_pointer_cb)
	_web_pointer_state = String(initial) if initial != null else "unlocked"
	_web_bridge = true


func _on_web_pointer_event(args: Array) -> void:
	if args.is_empty():
		return
	var event_name := String(args[0])
	if event_name == "error":
		_web_pointer_state = "error"
		_web_lock_error = true
	else:
		_web_pointer_state = event_name


func _sync_web_pointer_state() -> void:
	if automation:
		return
	if _web_pointer_state == "locked":
		_web_lock_error = false
		if not _captured:
			_capture_pending = false
			_capture_deferred = false
			_drag_active = false
			_mark_captured()
		return
	if _captured:
		# Browser released pointer lock without our release_mouse() (focus
		# loss, browser-level Esc, tab switch). Show the click-to-continue hint
		# and let the visitor recapture with a real click.
		_captured = false
		_drag_active = false
		mouse_capture_changed.emit(false)
	if _capture_deferred and _capture_pending and started and not _ui_locked:
		_capture_deferred = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if _capture_pending:
		if _web_lock_error:
			_web_lock_error = false
			_capture_pending = false
			_activate_fallback()
		elif Time.get_ticks_msec() - _capture_started_ms > CAPTURE_TIMEOUT_MS:
			_capture_pending = false
			_activate_fallback()


func _process(_delta: float) -> void:
	if _web_bridge:
		_sync_web_pointer_state()
		return
	if _capture_pending:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			_capture_pending = false
			_mark_captured()
		elif Time.get_ticks_msec() - _capture_started_ms > CAPTURE_TIMEOUT_MS:
			_capture_pending = false
			_activate_fallback()
	if _captured and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		# Alt+Tab / OS-level release. Keep the exhibition running and show the
		# release hint; the visitor can click to recapture.
		_captured = false
		mouse_capture_changed.emit(false)


func _unhandled_input(event: InputEvent) -> void:
	if automation:
		return
	if event.is_action_pressed("release_mouse"):
		if _edit_walk:
			return  # exhibit edit mode owns Esc (cancel drag / exit editing)
		if _captured:
			release_mouse()
			get_viewport().set_input_as_handled()
			return
		if _fallback_active:
			_exit_fallback()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if _ui_locked:
				return
			if _fallback_active:
				_drag_active = true
				_drag_moved = 0.0
			elif not _captured:
				capture_mouse()
			else:
				primary_clicked.emit()
			get_viewport().set_input_as_handled()
		else:
			if _fallback_active and _drag_active:
				var was_click := _drag_moved < DRAG_CLICK_THRESHOLD
				_drag_active = false
				if was_click and not _ui_locked:
					primary_clicked.emit()
				get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion:
		if _ui_locked:
			return
		if _captured:
			_apply_look(event.relative)
			get_viewport().set_input_as_handled()
		elif _fallback_active and _drag_active:
			_drag_moved += absf(event.relative.x) + absf(event.relative.y)
			_apply_look(event.relative)
			get_viewport().set_input_as_handled()


func _apply_look(relative: Vector2) -> void:
	rotate_y(-relative.x * MOUSE_SENSITIVITY)
	_pitch = clampf(_pitch - relative.y * MOUSE_SENSITIVITY, -PITCH_LIMIT, PITCH_LIMIT)
	head.rotation.x = _pitch


func start_visit(capture: bool = true) -> void:
	started = true
	if capture and not automation:
		capture_mouse()


func set_spawn(point: Vector3, yaw: float) -> void:
	spawn_point = point
	spawn_yaw = yaw


func set_safe_bounds(bounds: Rect2) -> void:
	safe_bounds = bounds


func set_exit_gate(gate: Dictionary) -> void:
	exit_gate_origin = gate.get("origin", Vector3.ZERO)
	exit_gate_outward = gate.get("outward", Vector3.ZERO)
	_exit_gate_inside = false


func _past_exit_gate() -> bool:
	## 是否已走出正门门线。方向性判定：现代各馆（modern/tech/chinese/campus）
	## 的出生点在门外，必须先进过馆（门内侧）再越过门外 1.2 m 才算出馆，
	## 避免开局出生即触发。
	if exit_gate_outward.length_squared() < 0.5:
		return false
	var rel := global_position - exit_gate_origin
	if rel.dot(-exit_gate_outward) > 0.0:
		_exit_gate_inside = true
		return false
	return _exit_gate_inside and rel.dot(exit_gate_outward) > EXIT_GATE_DEPTH


func set_automation_mode(enabled: bool) -> void:
	automation = enabled
	if enabled:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_captured = false
		_fallback_active = false
		_ui_locked = false
		_drag_active = false


func capture_mouse() -> void:
	if not started or automation or _ui_locked:
		return
	if _force_fallback:
		_activate_fallback()
		return
	if _web_bridge:
		if _web_pointer_state == "locked":
			_capture_pending = false
			_mark_captured()
			return
		_web_lock_error = false
		_capture_pending = true
		_capture_started_ms = Time.get_ticks_msec()
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			# Godot thinks it is captured although the browser is not: toggle
			# visible first, then request the lock on the next frame.
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			_capture_deferred = true
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_capture_pending = false
		_mark_captured()
	else:
		_capture_pending = true
		_capture_started_ms = Time.get_ticks_msec()


func release_mouse() -> void:
	if automation:
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_capture_pending = false
	_capture_deferred = false
	_web_lock_error = false
	if _captured:
		_captured = false
		mouse_capture_changed.emit(false)
	_drag_active = false


func set_ui_locked(locked: bool) -> void:
	_ui_locked = locked
	_drag_active = false
	_autopilot_enabled = false
	if locked:
		_slow_horizontal(999.0, 1.0)
		_capture_pending = false
		_capture_deferred = false
		if _captured:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			_captured = false
			mouse_capture_changed.emit(false)
	else:
		if started and not automation:
			capture_mouse()


func is_ui_locked() -> bool:
	return _ui_locked


func set_edit_walk(enabled: bool) -> void:
	## Exhibit-editing keeps the cursor visible for picking stands but still
	## allows WASD walking. This flag re-enables movement while _ui_locked.
	_edit_walk = enabled


func is_edit_walk() -> bool:
	return _edit_walk


func is_mouse_captured() -> bool:
	return _captured


func is_pointer_fallback_active() -> bool:
	return _fallback_active


func is_pointer_pending() -> bool:
	return _capture_pending or _capture_deferred


func is_pointer_active() -> bool:
	return started and not _ui_locked and (_captured or _fallback_active)


func set_force_pointer_fallback(enabled: bool) -> void:
	_force_fallback = enabled
	if not enabled:
		return
	_capture_pending = false
	_capture_deferred = false
	_activate_fallback()


func reset_to_spawn(keep_yaw: bool = false) -> void:
	global_position = spawn_point
	velocity = Vector3.ZERO
	_pitch = 0.0
	head.rotation.x = 0.0
	if not keep_yaw:
		rotation.y = spawn_yaw
	_autopilot_enabled = false


func teleport_for_capture(position: Vector3, yaw_degrees: float, pitch_degrees: float) -> void:
	global_position = position
	rotation.y = deg_to_rad(yaw_degrees)
	_pitch = deg_to_rad(pitch_degrees)
	head.rotation.x = _pitch
	velocity = Vector3.ZERO


func set_autopilot_target(target: Vector3, speed: float = WALK_SPEED) -> void:
	_autopilot_target = target
	_autopilot_speed = speed
	_autopilot_enabled = true


func clear_autopilot() -> void:
	_autopilot_enabled = false


func is_autopilot_active() -> bool:
	return _autopilot_enabled


func get_eye_position() -> Vector3:
	return camera.global_position


func get_look_direction() -> Vector3:
	return -camera.global_transform.basis.z


func _mark_captured() -> void:
	var was_fallback := _fallback_active
	_captured = true
	_fallback_active = false
	mouse_capture_changed.emit(true)
	if was_fallback:
		pointer_fallback_changed.emit(false)


func _activate_fallback() -> void:
	if _fallback_active:
		return
	_captured = false
	_capture_deferred = false
	_fallback_active = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	mouse_capture_changed.emit(false)
	pointer_fallback_changed.emit(true)


func _exit_fallback() -> void:
	if not _fallback_active:
		return
	_fallback_active = false
	_drag_active = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	pointer_fallback_changed.emit(false)
	mouse_capture_changed.emit(false)


func _physics_process(delta: float) -> void:
	if _autopilot_enabled:
		_autopilot_step(delta)
	else:
		_manual_step(delta)
	_check_fall_guard()


func _manual_step(delta: float) -> void:
	if not started:
		# 开馆前（Web 版正在下载展览包）不做物理：否则观众会在展馆落地之前
		# 一直自由落体到 FALL_GUARD_Y 以下，白白跑几十上百次重置。
		velocity = Vector3.ZERO
		return
	var controls_active := started and not automation \
			and (_edit_walk or (not _ui_locked and (_captured or _fallback_active)))
	if not controls_active:
		_slow_horizontal(GROUND_FRICTION, delta)
		_apply_gravity(delta)
		move_and_slide()
		_update_head_bob(delta, false)
		return

	var forward := Input.get_axis("move_back", "move_forward")
	var strafe := Input.get_axis("move_left", "move_right")
	var input_vector := Vector2(strafe, forward)
	if input_vector.length_squared() > 1.0:
		input_vector = input_vector.normalized()

	var direction := global_transform.basis * Vector3(input_vector.x, 0.0, -input_vector.y)
	direction.y = 0.0
	if direction.length_squared() > 0.0001:
		direction = direction.normalized()
		var speed := RUN_SPEED if Input.is_action_pressed("sprint") else WALK_SPEED
		velocity.x = move_toward(velocity.x, direction.x * speed, GROUND_ACCELERATION * delta)
		velocity.z = move_toward(velocity.z, direction.z * speed, GROUND_ACCELERATION * delta)
	else:
		_slow_horizontal(GROUND_FRICTION, delta)

	_apply_gravity(delta)
	move_and_slide()
	_update_head_bob(delta, direction.length_squared() > 0.01 and is_on_floor())


func _autopilot_step(delta: float) -> void:
	var offset := _autopilot_target - global_position
	offset.y = 0.0
	var distance := offset.length()
	if distance < 0.08:
		_slow_horizontal(GROUND_FRICTION, delta)
		clear_autopilot()
	elif distance > 0.001:
		var direction := offset / distance
		var speed := _autopilot_speed
		if distance < 1.0:
			speed = maxf(0.4, speed * distance)
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
		var target_yaw := atan2(-direction.x, -direction.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, minf(1.0, delta * 7.0))
	_apply_gravity(delta)
	move_and_slide()
	_update_head_bob(delta, velocity.length() > 0.4 and is_on_floor())


func _apply_gravity(delta: float) -> void:
	if is_on_floor():
		if velocity.y < 0.0:
			velocity.y = -0.05
	else:
		velocity.y -= GRAVITY * delta
		velocity.y = maxf(velocity.y, -32.0)


func _slow_horizontal(friction: float, delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, friction * delta)
	velocity.z = move_toward(velocity.z, 0.0, friction * delta)


func _update_head_bob(delta: float, moving: bool) -> void:
	if moving and is_on_floor():
		_head_bob_phase += velocity.length() * delta * 2.35
		camera.position.y = sin(_head_bob_phase) * 0.016
	else:
		camera.position.y = lerpf(camera.position.y, 0.0, minf(1.0, delta * 8.0))


func _check_fall_guard() -> void:
	if not _fall_guard_armed:
		return
	# 展馆还没建好（Web 版正在下载展览包）时 safe_bounds 还是空矩形，任何坐标
	# 都不在其中；此时每帧都会"坠落到 -3.01 再重置"，白白跑上百次物理重置并把
	# 日志刷满。参观真正开始、且有场馆边界之后才开始判定。
	if not started:
		return
	if safe_bounds.size.x <= 0.0 or safe_bounds.size.y <= 0.0:
		return
	# 真正的坠落（穿地板/掉出竖直范围）仍是安全网：拉回入口。
	if global_position.y < FALL_GUARD_Y:
		fell_from_height.emit(global_position.y)
		reset_to_spawn()
		return
	var out_of_bounds := not safe_bounds.has_point(Vector2(global_position.x, global_position.z))
	if exit_on_leave_bounds and not automation:
		# 正式参观：走出正门门线（或兜底走出场馆边界）= 离馆，立即退出。
		if not _exit_requested and (_past_exit_gate() or out_of_bounds):
			_exit_requested = true
			venue_exit_requested.emit()
		return
	# 自动化/巡检运行保持旧行为：出界传回入口。
	if out_of_bounds:
		fell_from_height.emit(global_position.y)
		reset_to_spawn()
