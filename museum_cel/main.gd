extends Node3D

# ─────────────────────────────────────────────────────────────
#  Museum of Quiet Forms — procedural cel-shaded courtyard
#  Standalone study. No external assets, no imported artwork.
# ─────────────────────────────────────────────────────────────

const INK := Color("#0a2023")
const CREAM := Color("#edd8b3")
const CREAM_LIGHT := Color("#f7e5c5")
const SAND := Color("#d9bd96")
const TERRACOTTA := Color("#c85d3b")
const TERRACOTTA_DEEP := Color("#8f382b")
const TEAL := Color("#17545a")
const TEAL_DEEP := Color("#0c353b")
const TEAL_LIGHT := Color("#2a8080")
const GOLD := Color("#e4a83c")
const GOLD_LIGHT := Color("#f4cb72")
const CORAL := Color("#e78a72")
const LEAF := Color("#2f6b57")
const LEAF_LIGHT := Color("#4b8b63")

const CAM_BASE := Vector3(3.2, 5.8, 18.4)
const CAM_TARGET := Vector3(0.15, 2.85, 0.1)

# ── shaders ───────────────────────────────────────────────────

const SKY_SHADER := """
shader_type sky;
uniform vec3 sky_top : source_color = vec3(0.08, 0.30, 0.34);
uniform vec3 sky_horizon : source_color = vec3(0.95, 0.63, 0.42);
uniform float band = 0.32;
void sky() {
	vec3 d = normalize(EYEDIR);
	float h = clamp(d.y, 0.0, 1.0);
	float hn = clamp(h / 0.115, 0.0, 1.0);
	float hq = floor(hn * 12.0) / 12.0;
	float t = smoothstep(0.0, 1.0, mix(hn, hq, band));
	vec3 c = mix(sky_horizon, sky_top, t);
	c = mix(c, sky_horizon, (1.0 - smoothstep(0.0, 0.14, h)) * 0.22);
	COLOR = c;
}
"""

const TILE_SHADER := """
shader_type spatial;
render_mode diffuse_toon, specular_toon;
uniform vec3 tile_a : source_color = vec3(0.93, 0.85, 0.71);
uniform vec3 tile_b : source_color = vec3(0.87, 0.77, 0.62);
uniform vec3 grout : source_color = vec3(0.42, 0.27, 0.21);
uniform float tile_size = 1.15;
uniform float grout_width = 0.016;
varying vec2 local_xz;
void vertex() {
	local_xz = VERTEX.xz;
}
void fragment() {
	vec2 p = local_xz / tile_size;
	vec2 cell = floor(p);
	vec2 f = fract(p);
	vec2 d = min(f, 1.0 - f);
	float line = max(step(d.x, grout_width), step(d.y, grout_width));
	float checker = mod(cell.x + cell.y, 2.0);
	vec3 c = mix(tile_a, tile_b, checker);
	ALBEDO = mix(c, grout, line);
	ROUGHNESS = 0.95;
	SPECULAR = 0.0;
}
"""

const RUG_SHADER := """
shader_type spatial;
render_mode diffuse_toon, specular_toon;
uniform vec3 rug_base : source_color = vec3(0.06, 0.24, 0.26);
uniform vec3 rug_accent : source_color = vec3(0.89, 0.66, 0.25);
uniform vec3 rug_light : source_color = vec3(0.96, 0.84, 0.60);
uniform float rug_radius = 4.25;
varying vec3 local_pos;
void vertex() { local_pos = VERTEX; }
void fragment() {
	vec2 p = local_pos.xz / rug_radius;
	float r = length(p);
	float a = atan(p.y, p.x);
	vec3 c = rug_base;
	float outer = step(0.94, r);
	float ring_a = step(0.80, r) * step(r, 0.83);
	float ring_b = step(0.57, r) * step(r, 0.585);
	float ring_c = step(0.28, r) * step(r, 0.292);
	c = mix(c, rug_accent, clamp(outer + ring_a + ring_b + ring_c, 0.0, 1.0));
	float spokes = step(0.975, abs(cos(a * 20.0))) * step(0.60, r) * step(r, 0.79);
	float rays = step(0.84, r) * step(r, 0.93) * step(0.7, abs(cos(a * 20.0 + 0.31)));
	c = mix(c, rug_light, clamp(spokes + rays * 0.8, 0.0, 1.0));
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
"""

const WATER_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 water_deep : source_color = vec3(0.03, 0.23, 0.27);
uniform vec3 water_mid : source_color = vec3(0.08, 0.43, 0.46);
uniform vec3 water_light : source_color = vec3(0.70, 0.90, 0.80);
varying vec2 local_xz;
void vertex() { local_xz = VERTEX.xz; }
void fragment() {
	vec2 p = local_xz * vec2(0.8, 2.0);
	float t = TIME * 0.55;
	float a = sin(p.y * 3.0 + sin(p.x * 1.4 + t * 0.7) * 1.2 + t);
	float b = sin((p.x * 0.8 + p.y) * 3.6 - t * 1.4 + sin(p.x * 2.2) * 0.5);
	float v = a * 0.62 + b * 0.38;
	float band1 = step(0.05, v);
	float band2 = step(0.48, v);
	vec3 c = mix(water_deep, water_mid, band1);
	c = mix(c, water_light, band2);
	float glint = step(0.92, sin(v * 18.0 + p.x * 2.5 + t * 2.0) * 0.5 + 0.5);
	c = mix(c, vec3(1.0, 0.9, 0.7), glint * 0.7);
	ALBEDO = c;
}
"""

const BANNER_SHADER := """
shader_type spatial;
render_mode cull_disabled, diffuse_toon, specular_toon;
uniform vec3 cloth_a : source_color = vec3(0.85, 0.35, 0.22);
uniform vec3 cloth_b : source_color = vec3(0.95, 0.88, 0.75);
uniform vec3 emblem : source_color = vec3(0.07, 0.25, 0.27);
uniform vec2 banner_size = vec2(0.92, 2.75);
uniform float phase = 0.0;
varying vec2 uv;
void vertex() {
	uv = UV;
	float w = smoothstep(0.0, 1.0, UV.y);
	float wave = sin(VERTEX.y * 2.7 + TIME * 1.45 + phase);
	VERTEX.z += (wave * 0.09 + sin(VERTEX.y * 4.1 + TIME * 0.9 + phase * 1.7) * 0.035) * w;
	VERTEX.x += sin(VERTEX.y * 1.8 + TIME * 1.1 + phase) * 0.025 * w;
}
void fragment() {
	vec2 p = uv;
	vec3 c = cloth_a;
	c = mix(c, cloth_b, step(p.y, 0.06));
	c = mix(c, emblem, step(0.06, p.y) * step(p.y, 0.09));
	c = mix(c, cloth_b, step(0.82, p.y) * step(p.y, 0.85));
	c = mix(c, emblem, step(0.85, p.y) * step(p.y, 0.88));
	float sides = max(step(p.x, 0.055), step(0.945, p.x));
	c = mix(c, emblem, sides * step(0.09, p.y) * step(p.y, 0.82));
	vec2 dp = vec2((p.x - 0.5) * banner_size.x, (p.y - 0.60) * banner_size.y);
	float rr = length(dp);
	float disc = 1.0 - smoothstep(0.25, 0.26, rr);
	float ring = smoothstep(0.31, 0.32, rr) * (1.0 - smoothstep(0.36, 0.37, rr));
	c = mix(c, cloth_b, disc);
	c = mix(c, emblem, ring);
	c = mix(c, emblem, 1.0 - smoothstep(0.10, 0.11, rr));
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
"""

const UI_SHADER := """
shader_type canvas_item;
uniform vec3 ink : source_color = vec3(0.02, 0.075, 0.08);
void fragment() {
	vec2 uv = UV;
	float left = smoothstep(0.54, 0.0, uv.x) * smoothstep(0.82, 0.0, uv.y);
	float bottom = smoothstep(0.80, 1.0, uv.y) * 0.20;
	float top = smoothstep(0.26, 0.0, uv.y) * 0.07;
	float edge = smoothstep(0.50, 1.0, length((uv - 0.5) * vec2(1.0, 0.92)));
	float a = clamp(left * 0.52 + bottom + top + edge * 0.20, 0.0, 0.72);
	COLOR = vec4(ink, a);
}
"""

# ── state ─────────────────────────────────────────────────────

var _outline_cache: Dictionary = {}
var _cam: Camera3D
var _sun: DirectionalLight3D
var _fill: DirectionalLight3D
var _env: Environment
var _sky_mat: ShaderMaterial
var _phase_label: Label
var _ui_root: Control
var _orrery: Node3D
var _orrery_base_rot: float = 0.45
var _orbiters: Array = []
var _core_sphere: MeshInstance3D
var _time: float = 0.0
var _preset: int = 0

var _m_wall: StandardMaterial3D
var _m_wall_deep: StandardMaterial3D
var _m_cream: StandardMaterial3D
var _m_cream_shape: StandardMaterial3D
var _m_cream_light: StandardMaterial3D
var _m_teal: StandardMaterial3D
var _m_teal_deep: StandardMaterial3D
var _m_teal_shape: StandardMaterial3D
var _m_gold: StandardMaterial3D
var _m_gold_shape: StandardMaterial3D
var _m_gold_light: StandardMaterial3D
var _m_coral: StandardMaterial3D
var _m_coral_shape: StandardMaterial3D
var _m_terracotta_shape: StandardMaterial3D
var _m_leaf: StandardMaterial3D
var _m_leaf_light: StandardMaterial3D
var _m_trunk: StandardMaterial3D
var _m_ground: StandardMaterial3D
var _m_cloud: StandardMaterial3D
var _m_floor: ShaderMaterial
var _m_rug: ShaderMaterial
var _m_dust: StandardMaterial3D

# ── lifecycle ─────────────────────────────────────────────────

func _ready() -> void:
	get_viewport().msaa_3d = Viewport.MSAA_4X
	_build_environment()
	_build_lights()
	_build_world()
	_build_camera()
	_build_ui()
	var startup_preset := 0
	if FileAccess.file_exists("res://preset.txt"):
		startup_preset = int(FileAccess.get_file_as_string("res://preset.txt").strip_edges())
	_apply_preset(clampi(startup_preset, 0, 2))
	_ui_root.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_ui_root, "modulate:a", 1.0, 1.2).set_delay(0.3)

func _process(delta: float) -> void:
	_time += delta
	if _cam:
		var drift := Vector3(sin(_time * 0.11) * 0.28, sin(_time * 0.17) * 0.08, cos(_time * 0.09) * 0.22)
		_cam.position = CAM_BASE + drift
		_cam.look_at(CAM_TARGET + Vector3(sin(_time * 0.13) * 0.12, 0.0, 0.0), Vector3.UP)
	if _orrery:
		_orrery.rotation.y = _orrery_base_rot + sin(_time * 0.3) * 0.12
		for o in _orbiters:
			o["angle"] = float(o["angle"]) + delta * float(o["speed"])
			var a: float = float(o["angle"])
			var rr: float = float(o["radius"])
			(o["node"] as Node3D).position = Vector3(cos(a) * rr, 0.0, sin(a) * rr)
	if _core_sphere:
		_core_sphere.position.y = sin(_time * 0.9) * 0.06

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE:
			_apply_preset((_preset + 1) % 3)
		elif event.keycode == KEY_1:
			_apply_preset(0)
		elif event.keycode == KEY_2:
			_apply_preset(1)
		elif event.keycode == KEY_3:
			_apply_preset(2)

func _unused_key(keycode: Key) -> bool:
	return keycode == KEY_SPACE

# ── environment / lights / camera ─────────────────────────────

func _build_environment() -> void:
	_sky_mat = _shader_mat(SKY_SHADER)
	var sky := Sky.new()
	sky.sky_material = _sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color("#9bb8b4")
	_env.ambient_light_energy = 0.5
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.tonemap_exposure = 0.95
	_env.tonemap_white = 1.15
	_env.ssao_enabled = true
	_env.ssao_radius = 1.4
	_env.ssao_intensity = 1.5
	_env.ssao_power = 1.2
	_env.ssao_light_affect = 0.15
	_env.glow_enabled = true
	_env.glow_intensity = 0.3
	_env.glow_strength = 1.0
	_env.glow_bloom = 0.06
	_env.glow_hdr_threshold = 1.0
	_env.fog_enabled = true
	_env.fog_light_color = Color("#e3b48c")
	_env.fog_light_energy = 0.7
	_env.fog_density = 0.0022
	_env.fog_sky_affect = 0.0
	_env.adjustment_enabled = true
	_env.adjustment_brightness = 1.0
	_env.adjustment_contrast = 1.06
	_env.adjustment_saturation = 1.08
	var we := WorldEnvironment.new()
	we.name = "GalleryEnvironment"
	we.environment = _env
	add_child(we)

func _build_lights() -> void:
	_sun = DirectionalLight3D.new()
	_sun.name = "KeySun"
	_sun.light_color = Color("#ffd2a0")
	_sun.light_energy = 1.8
	_sun.shadow_enabled = true
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	_sun.directional_shadow_max_distance = 46.0
	_sun.directional_shadow_split_1 = 0.28
	_sun.shadow_bias = 0.04
	_sun.shadow_normal_bias = 1.2
	_sun.shadow_blur = 1.3
	_sun.shadow_opacity = 0.86
	_sun.light_angular_distance = 0.4
	add_child(_sun)
	_fill = DirectionalLight3D.new()
	_fill.name = "SkyFill"
	_fill.light_color = Color("#8ec7cf")
	_fill.light_energy = 0.32
	_fill.shadow_enabled = false
	add_child(_fill)
	_fill.look_at_from_position(Vector3(8, 6, -6), Vector3(0, 2, 0), Vector3.UP)

func _build_camera() -> void:
	_cam = Camera3D.new()
	_cam.name = "CourtyardCamera"
	_cam.fov = 40.0
	_cam.near = 0.1
	_cam.far = 160.0
	_cam.current = true
	add_child(_cam)
	_cam.look_at_from_position(CAM_BASE, CAM_TARGET, Vector3.UP)

func _apply_preset(idx: int) -> void:
	_preset = idx
	var presets: Array = [
		{
			"name": "GOLDEN HOUR",
			"sun_pos": Vector3(-7, 13, 9), "sun_color": Color("#ffd2a0"), "sun_energy": 1.8,
			"fill_color": Color("#8ec7cf"), "fill_energy": 0.32,
			"ambient": Color("#9bb8b4"), "ambient_energy": 0.5,
			"sky_top": Color("#154b53"), "sky_horizon": Color("#f0a673"),
			"fog": Color("#e4ad82"), "fog_density": 0.0022
		},
		{
			"name": "HIGH NOON",
			"sun_pos": Vector3(-4, 19, 5), "sun_color": Color("#fff1d2"), "sun_energy": 1.95,
			"fill_color": Color("#b8d9e0"), "fill_energy": 0.35,
			"ambient": Color("#b7d2d4"), "ambient_energy": 0.55,
			"sky_top": Color("#1c6c88"), "sky_horizon": Color("#c9ded5"),
			"fog": Color("#c7dad3"), "fog_density": 0.0018
		},
		{
			"name": "BLUE HOUR",
			"sun_pos": Vector3(-9, 6.5, 8), "sun_color": Color("#ffb392"), "sun_energy": 1.35,
			"fill_color": Color("#7689c8"), "fill_energy": 0.45,
			"ambient": Color("#6e80aa"), "ambient_energy": 0.5,
			"sky_top": Color("#1b2c4c"), "sky_horizon": Color("#d7776a"),
			"fog": Color("#8d7fa4"), "fog_density": 0.0038
		}
	]
	var p: Dictionary = presets[idx]
	_sun.light_color = p["sun_color"]
	_sun.light_energy = float(p["sun_energy"]) * 0.66
	_sun.look_at_from_position(p["sun_pos"], Vector3(0, 2, 0), Vector3.UP)
	_fill.light_color = p["fill_color"]
	_fill.light_energy = float(p["fill_energy"]) * 0.7
	_env.ambient_light_color = p["ambient"]
	_env.ambient_light_energy = float(p["ambient_energy"]) * 0.75
	_env.fog_light_color = p["fog"]
	_env.fog_density = float(p["fog_density"])
	_sky_mat.set_shader_parameter("sky_top", p["sky_top"])
	_sky_mat.set_shader_parameter("sky_horizon", p["sky_horizon"])
	if _phase_label:
		_phase_label.text = str(p["name"])

# ── materials ─────────────────────────────────────────────────

func _shader_mat(code: String, params: Dictionary = {}) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m

func _outline_mat(width: float) -> StandardMaterial3D:
	var key := "%.3f" % width
	if _outline_cache.has(key):
		return _outline_cache[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = INK
	m.cull_mode = BaseMaterial3D.CULL_FRONT
	m.grow = true
	m.grow_amount = width
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	_outline_cache[key] = m
	return m

func _toon(color: Color, outline: float = 0.0, metallic: float = 0.0, emission: float = 0.0, rim: float = 0.35, roughness: float = 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	m.roughness = roughness
	m.metallic = metallic
	m.metallic_specular = 0.5
	m.rim_enabled = rim > 0.0
	m.rim = rim
	m.rim_tint = 0.55
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	if outline > 0.0:
		m.next_pass = _outline_mat(outline)
	return m

func _build_materials() -> void:
	_m_wall = _toon(TERRACOTTA, 0.0, 0.0, 0.0, 0.12)
	_m_wall_deep = _toon(TERRACOTTA_DEEP, 0.0, 0.0, 0.0, 0.12)
	_m_cream = _toon(CREAM, 0.0, 0.0, 0.0, 0.14)
	_m_cream_shape = _toon(CREAM, 0.036, 0.0, 0.0, 0.42)
	_m_cream_light = _toon(CREAM_LIGHT, 0.0, 0.0, 0.0, 0.22)
	_m_teal = _toon(TEAL, 0.0, 0.0, 0.0, 0.2)
	_m_teal_deep = _toon(TEAL_DEEP, 0.0, 0.0, 0.0, 0.26)
	_m_teal_shape = _toon(TEAL, 0.036, 0.0, 0.0, 0.42)
	_m_gold = _toon(GOLD, 0.0, 0.6, 0.06, 0.45, 0.34)
	_m_gold_shape = _toon(GOLD, 0.036, 0.65, 0.07, 0.5, 0.32)
	_m_gold_light = _toon(GOLD_LIGHT, 0.0, 0.4, 0.10, 0.4, 0.3)
	_m_coral = _toon(CORAL, 0.0, 0.0, 0.0, 0.2)
	_m_coral_shape = _toon(CORAL, 0.036, 0.0, 0.0, 0.4)
	_m_terracotta_shape = _toon(TERRACOTTA, 0.036, 0.0, 0.0, 0.4)
	_m_leaf = _toon(LEAF, 0.042, 0.0, 0.0, 0.3)
	_m_leaf_light = _toon(LEAF_LIGHT, 0.042, 0.0, 0.0, 0.3)
	_m_trunk = _toon(Color("#5a3e31"), 0.028, 0.0, 0.0, 0.2)
	_m_ground = _toon(Color("#46665c"), 0.0, 0.0, 0.0, 0.0, 1.0)
	_m_cloud = _toon(Color("#ffe8cd"), 0.0, 0.0, 0.22, 0.22, 1.0)
	_m_floor = _shader_mat(TILE_SHADER, {
		"tile_a": Color("#f1e2c7"),
		"tile_b": Color("#e6d0ae"),
		"grout": Color("#a16a53"),
		"tile_size": 1.15,
		"grout_width": 0.016
	})
	_m_rug = _shader_mat(RUG_SHADER, {
		"rug_base": Color("#0c3b42"),
		"rug_accent": Color("#e1a63a"),
		"rug_light": Color("#f6dfb2"),
		"rug_radius": 4.25
	})
	var dust := StandardMaterial3D.new()
	dust.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust.albedo_color = Color("#ffe0a8")
	dust.emission_enabled = true
	dust.emission = Color("#ffd08a")
	dust.emission_energy_multiplier = 1.8
	_m_dust = dust

# ── geometry helpers ─────────────────────────────────────────

func _place(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, node_name: String = "", cast_shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	if node_name != "":
		mi.name = node_name
	mi.position = pos
	mi.rotation_degrees = rot_deg
	if not cast_shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, node_name: String = "", cast_shadow: bool = true) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _place(parent, mesh, pos, mat, rot_deg, node_name, cast_shadow)

func _add_cylinder(parent: Node3D, bottom_radius: float, top_radius: float, height: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, radial: int = 32, cast_shadow: bool = true, node_name: String = "") -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bottom_radius
	mesh.top_radius = top_radius
	mesh.height = height
	mesh.radial_segments = radial
	mesh.rings = 1
	return _place(parent, mesh, pos, mat, rot_deg, node_name, cast_shadow)

func _add_sphere(parent: Node3D, radius: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, scale_vec: Vector3 = Vector3.ONE, radial: int = 24, rings: int = 12, cast_shadow: bool = true, node_name: String = "") -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = radial
	mesh.rings = rings
	var mi := _place(parent, mesh, pos, mat, rot_deg, node_name, cast_shadow)
	mi.scale = scale_vec
	return mi

func _add_torus(parent: Node3D, inner: float, outer: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, rings: int = 48, ring_segments: int = 12, cast_shadow: bool = true, node_name: String = "") -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = rings
	mesh.ring_segments = ring_segments
	return _place(parent, mesh, pos, mat, rot_deg, node_name, cast_shadow)

func _add_plane(parent: Node3D, size: Vector2, pos: Vector3, mat: Material, node_name: String = "") -> MeshInstance3D:
	var mesh := PlaneMesh.new()
	mesh.size = size
	return _place(parent, mesh, pos, mat, Vector3.ZERO, node_name, false)

func _add_quad(parent: Node3D, size: Vector2, pos: Vector3, mat: Material, node_name: String = "") -> MeshInstance3D:
	var mesh := QuadMesh.new()
	mesh.size = size
	return _place(parent, mesh, pos, mat, Vector3.ZERO, node_name, true)

# ── world ─────────────────────────────────────────────────────

func _build_world() -> void:
	_build_materials()
	_build_ground()
	_build_backdrop()
	_build_wall()
	_build_colonnade()
	_build_rug_and_hero()
	_build_pool()
	_build_props()
	_build_trees()
	_build_dust()

func _build_ground() -> void:
	_add_plane(self, Vector2(200, 200), Vector3(0, -0.83, 0), _m_ground, "LandscapeGround")
	_add_box(self, Vector3(22.0, 0.6, 16.4), Vector3(0, -0.3, 0.5), _m_wall_deep, Vector3.ZERO, "DioramaPlinth")
	_add_plane(self, Vector2(20.8, 15.0), Vector3(0, 0.021, 0.5), _m_floor, "InlaidFloor")
	_add_box(self, Vector3(20.8, 0.025, 0.10), Vector3(0, 0.04, -6.95), _m_gold_light, Vector3.ZERO, "InlayNorth", false)
	_add_box(self, Vector3(20.8, 0.025, 0.10), Vector3(0, 0.04, 7.95), _m_gold_light, Vector3.ZERO, "InlaySouth", false)
	_add_box(self, Vector3(0.10, 0.025, 15.0), Vector3(-10.35, 0.04, 0.5), _m_gold_light, Vector3.ZERO, "InlayWest", false)
	_add_box(self, Vector3(0.10, 0.025, 15.0), Vector3(10.35, 0.04, 0.5), _m_gold_light, Vector3.ZERO, "InlayEast", false)
	_add_box(self, Vector3(8.2, 0.30, 0.9), Vector3(0, -0.15, 8.65), _m_cream, Vector3.ZERO, "EntryStep", false)
	_add_box(self, Vector3(9.2, 0.28, 0.6), Vector3(0, -0.44, 9.25), _m_cream, Vector3.ZERO, "EntryStepLow", false)

func _build_backdrop() -> void:
	# layered low-poly hills behind the courtyard
	var hill_a := _toon(Color("#4d7773"), 0.0, 0.0, 0.0, 0.0, 1.0)
	var hill_b := _toon(Color("#6a8c84"), 0.0, 0.0, 0.0, 0.0, 1.0)
	var hill_c := _toon(Color("#3f6a66"), 0.0, 0.0, 0.0, 0.0, 1.0)
	_add_sphere(self, 1.0, Vector3(-16, -3.0, -42), hill_a, Vector3.ZERO, Vector3(20, 12, 10), 16, 8, false, "DistantHillA")
	_add_sphere(self, 1.0, Vector3(17, -4.0, -50), hill_b, Vector3.ZERO, Vector3(24, 14, 11), 16, 8, false, "DistantHillB")
	_add_sphere(self, 1.0, Vector3(0, -5.0, -48), hill_c, Vector3.ZERO, Vector3(14, 9, 7), 16, 8, false, "DistantHillC")
	# stylised cumulus clusters
	var cloud_blobs_a := [
		[Vector3(-13.2, 12.4, -36.0), Vector3(3.6, 1.5, 2.0)],
		[Vector3(-10.1, 13.1, -36.6), Vector3(4.2, 2.0, 2.2)],
		[Vector3(-7.4, 12.4, -37.0), Vector3(2.8, 1.3, 1.8)]
	]
	var cloud_blobs_b := [
		[Vector3(2.8, 11.2, -39.0), Vector3(3.2, 1.3, 1.8)],
		[Vector3(5.4, 11.9, -39.5), Vector3(4.2, 1.8, 2.0)],
		[Vector3(8.2, 11.3, -40.0), Vector3(2.8, 1.2, 1.6)]
	]
	var cloud_blobs_c := [
		[Vector3(-1.5, 15.2, -46.0), Vector3(3.8, 1.5, 2.0)],
		[Vector3(1.8, 15.7, -47.0), Vector3(4.2, 1.9, 2.2)],
		[Vector3(5.0, 15.1, -47.5), Vector3(3.0, 1.3, 1.8)]
	]
	for cluster in [cloud_blobs_a, cloud_blobs_b, cloud_blobs_c]:
		for blob in cluster:
			_add_sphere(self, 1.0, blob[0], _m_cloud, Vector3.ZERO, blob[1], 20, 10, false, "Cloud")

func _build_wall() -> void:
	_add_box(self, Vector3(12.4, 6.4, 0.7), Vector3(0, 3.2, -4.85), _m_wall, Vector3.ZERO, "TerracottaWall")
	_add_box(self, Vector3(12.6, 0.38, 0.82), Vector3(0, 0.19, -4.80), _m_cream, Vector3.ZERO, "WallSkirting")
	_add_box(self, Vector3(12.9, 0.34, 0.95), Vector3(0, 6.57, -4.80), _m_cream, Vector3.ZERO, "WallCornice")
	_add_box(self, Vector3(12.7, 0.08, 0.85), Vector3(0, 6.37, -4.77), _m_gold, Vector3.ZERO, "CorniceGoldLine", false)
	_add_box(self, Vector3(12.7, 0.08, 0.85), Vector3(0, 0.43, -4.77), _m_gold, Vector3.ZERO, "SkirtingGoldLine", false)
	# tall cream pilasters, left and right
	for px in [-5.72, 5.72]:
		_add_box(self, Vector3(0.30, 5.5, 0.20), Vector3(px, 3.4, -4.44), _m_cream, Vector3.ZERO, "Pilaster")
		_add_box(self, Vector3(0.48, 0.22, 0.28), Vector3(px, 6.08, -4.40), _m_cream, Vector3.ZERO, "PilasterCap")
		_add_box(self, Vector3(0.48, 0.22, 0.28), Vector3(px, 0.63, -4.40), _m_cream, Vector3.ZERO, "PilasterFoot")
	# narrow slit windows
	for sx in [-3.95, 3.95]:
		_add_box(self, Vector3(0.62, 2.5, 0.07), Vector3(sx, 3.8, -4.44), _m_cream, Vector3.ZERO, "SlitFrame")
		_add_box(self, Vector3(0.38, 2.2, 0.09), Vector3(sx, 3.8, -4.40), _m_teal_deep, Vector3.ZERO, "SlitOpening")
		_add_box(self, Vector3(0.50, 0.07, 0.12), Vector3(sx, 5.02, -4.38), _m_gold, Vector3.ZERO, "SlitCap", false)
		_add_box(self, Vector3(0.50, 0.07, 0.12), Vector3(sx, 2.58, -4.38), _m_gold, Vector3.ZERO, "SlitSill", false)
	_build_medallion()

func _build_medallion() -> void:
	var cy := 3.15
	var ox := -0.75
	_add_cylinder(self, 2.26, 2.26, 0.12, Vector3(ox, cy, -4.34), _m_teal_deep, Vector3(90, 0, 0), 72, false, "SunDisc")
	_add_cylinder(self, 1.34, 1.34, 0.07, Vector3(ox, cy, -4.27), _m_coral, Vector3(90, 0, 0), 72, false, "CoralDisc")
	_add_cylinder(self, 0.94, 0.94, 0.07, Vector3(ox, cy, -4.21), _m_cream, Vector3(90, 0, 0), 72, false, "CreamDisc")
	_add_torus(self, 1.94, 2.26, Vector3(ox, cy, -4.26), _m_gold_shape, Vector3(90, 0, 0), 72, 16, false, "SunRingOuter")
	_add_torus(self, 1.22, 1.34, Vector3(ox, cy, -4.17), _m_gold, Vector3(90, 0, 0), 64, 12, false, "SunRingInner")
	var rays := Node3D.new()
	rays.name = "SunRays"
	rays.position = Vector3(ox, cy, -4.17)
	add_child(rays)
	for i in 12:
		var rn := Node3D.new()
		rn.rotation_degrees.z = i * 30.0
		rays.add_child(rn)
		_add_box(rn, Vector3(0.055, 0.40, 0.03), Vector3(0, 0.58, 0), _m_gold, Vector3.ZERO, "", false)
	# a few raised gold studs around the teal field
	for i in 16:
		var a := TAU * float(i) / 16.0 + 0.1
		_add_sphere(self, 0.065, Vector3(ox + cos(a) * 1.78, cy + sin(a) * 1.78, -4.17), _m_gold, Vector3.ZERO, Vector3.ONE, 12, 6, false, "SunStud")

func _build_colonnade() -> void:
	var col_z := [-2.8, -0.2, 2.4, 5.0]
	for side in [-1.0, 1.0]:
		var x: float = side * 6.5
		for z in col_z:
			_add_box(self, Vector3(1.05, 0.26, 1.05), Vector3(x, 0.13, z), _m_cream, Vector3.ZERO, "ColumnBase")
			_add_cylinder(self, 0.33, 0.345, 4.15, Vector3(x, 2.33, z), _m_cream_shape, Vector3.ZERO, 24, true, "ColumnShaft")
			_add_box(self, Vector3(0.92, 0.24, 0.92), Vector3(x, 4.525, z), _m_cream, Vector3.ZERO, "ColumnCapital")
			_add_box(self, Vector3(1.02, 0.10, 1.02), Vector3(x, 4.695, z), _m_cream, Vector3.ZERO, "ColumnAbacus")
			_add_torus(self, 0.34, 0.40, Vector3(x, 4.40, z), _m_gold, Vector3.ZERO, 32, 8, true, "ColumnCollar")
		var zc := 1.1
		_add_box(self, Vector3(0.62, 0.36, 9.3), Vector3(x, 4.945, zc), _m_cream, Vector3.ZERO, "ArcadeBeam")
		_add_box(self, Vector3(0.82, 0.24, 9.6), Vector3(x, 5.245, zc), _m_wall, Vector3.ZERO, "ArcadeFrieze")
		_add_box(self, Vector3(0.86, 0.06, 9.64), Vector3(x, 5.225, zc), _m_gold, Vector3.ZERO, "ArcadeFriezeGold", false)
		_add_box(self, Vector3(0.92, 0.10, 9.75), Vector3(x, 5.415, zc), _m_cream, Vector3.ZERO, "ArcadeCap")
	# pergola cross beams
	for z in col_z:
		_add_box(self, Vector3(13.7, 0.28, 0.40), Vector3(0, 5.57, z), _m_cream, Vector3.ZERO, "PergolaBeam")
		_add_box(self, Vector3(13.7, 0.05, 0.46), Vector3(0, 5.415, z), _m_gold, Vector3.ZERO, "PergolaGoldLine", false)
	# banners + rods
	var banner_defs := [
		[Vector3(-4.95, 4.04, 2.4), GOLD, TEAL, CREAM, 0.4],
		[Vector3(-4.95, 4.04, -0.2), TEAL, GOLD, CREAM, 1.7],
		[Vector3(4.95, 4.04, 2.4), CORAL, CREAM, TEAL, 2.9],
		[Vector3(4.95, 4.04, -0.2), CREAM, TEAL, CORAL, 4.1]
	]
	for b in banner_defs:
		var bm := _shader_mat(BANNER_SHADER, {
			"cloth_a": b[1], "cloth_b": b[2], "emblem": b[3],
			"banner_size": Vector2(0.92, 2.75), "phase": float(b[4])
		})
		_add_quad(self, Vector2(0.92, 2.75), b[0], bm, "Banner")
		_add_cylinder(self, 0.028, 0.028, 1.04, Vector3((b[0] as Vector3).x, 5.425, (b[0] as Vector3).z), _m_gold, Vector3(0, 0, 90), 12, true, "BannerRod")

func _build_rug_and_hero() -> void:
	_add_cylinder(self, 4.25, 4.25, 0.02, Vector3(0, 0.04, 0.3), _m_rug, Vector3.ZERO, 96, false, "SunburstRug")
	# stepped circular plinth
	_add_cylinder(self, 2.55, 2.55, 0.24, Vector3(0, 0.17, 0.3), _m_wall_deep, Vector3.ZERO, 72, true, "PlinthBase")
	_add_cylinder(self, 2.18, 2.18, 0.24, Vector3(0, 0.41, 0.3), _m_cream_shape, Vector3.ZERO, 72, true, "PlinthCream")
	_add_cylinder(self, 1.72, 1.72, 0.32, Vector3(0, 0.69, 0.3), _m_teal_shape, Vector3.ZERO, 72, true, "PlinthTeal")
	_add_cylinder(self, 1.45, 1.45, 0.04, Vector3(0, 0.87, 0.3), _m_gold_shape, Vector3.ZERO, 72, true, "PlinthGold")
	_add_torus(self, 2.13, 2.23, Vector3(0, 0.53, 0.3), _m_gold, Vector3.ZERO, 72, 10, true, "PlinthGoldBand")
	# stem
	_add_cylinder(self, 0.16, 0.16, 0.16, Vector3(0, 0.97, 0.3), _m_gold_shape, Vector3.ZERO, 24, true, "SculptureCollar")
	_add_cylinder(self, 0.07, 0.07, 1.12, Vector3(0, 1.55, 0.3), _m_gold_shape, Vector3.ZERO, 24, true, "SculptureStem")
	# orrery pivot
	_orrery = Node3D.new()
	_orrery.name = "SunOrrery"
	_orrery.position = Vector3(0, 2.68, 0.3)
	_orrery.rotation.y = _orrery_base_rot
	add_child(_orrery)
	# primary gold ring
	var ring_a := Node3D.new()
	ring_a.name = "GoldRing"
	ring_a.rotation_degrees = Vector3(90, 0, 12)
	_orrery.add_child(ring_a)
	_add_torus(ring_a, 1.02, 1.28, Vector3.ZERO, _m_gold_shape, Vector3.ZERO, 72, 16, true, "GoldRingMesh")
	var gold_planet := _add_sphere(ring_a, 0.15, Vector3(1.15, 0.0, 0.0), _m_gold_shape, Vector3.ZERO, Vector3.ONE, 20, 10, true, "GoldPlanet")
	# secondary coral ring
	var ring_b := Node3D.new()
	ring_b.name = "CoralRing"
	ring_b.rotation_degrees = Vector3(90, 35, -48)
	_orrery.add_child(ring_b)
	_add_torus(ring_b, 0.74, 0.92, Vector3.ZERO, _m_coral_shape, Vector3.ZERO, 56, 14, true, "CoralRingMesh")
	var teal_planet := _add_sphere(ring_b, 0.12, Vector3(0.83, 0.0, 0.0), _m_teal_shape, Vector3.ZERO, Vector3.ONE, 20, 10, true, "TealPlanet")
	_orbiters.append({"node": gold_planet, "radius": 1.15, "angle": 0.5, "speed": 0.42})
	_orbiters.append({"node": teal_planet, "radius": 0.83, "angle": 2.2, "speed": 0.62})
	_core_sphere = _add_sphere(_orrery, 0.52, Vector3.ZERO, _m_cream_shape, Vector3.ZERO, Vector3.ONE, 40, 20, true, "CoreSphere")
	# a few little orbiting beads on the gold ring for richness
	_add_sphere(ring_a, 0.065, Vector3(-1.15, 0.0, 0.0), _m_cream_shape, Vector3.ZERO, Vector3.ONE, 12, 6, true, "Bead")

func _build_pool() -> void:
	# outer curbs
	_add_box(self, Vector3(0.50, 0.24, 2.70), Vector3(-3.65, 0.12, 6.0), _m_cream, Vector3.ZERO, "PoolCurbL")
	_add_box(self, Vector3(0.50, 0.24, 2.70), Vector3(3.65, 0.12, 6.0), _m_cream, Vector3.ZERO, "PoolCurbR")
	_add_box(self, Vector3(6.80, 0.24, 0.50), Vector3(0, 0.12, 4.90), _m_cream, Vector3.ZERO, "PoolCurbBack")
	_add_box(self, Vector3(6.80, 0.24, 0.50), Vector3(0, 0.12, 7.10), _m_cream, Vector3.ZERO, "PoolCurbFront")
	# gold inner trim
	_add_box(self, Vector3(0.05, 0.02, 1.76), Vector3(-3.43, 0.247, 6.0), _m_gold, Vector3.ZERO, "PoolTrimL", false)
	_add_box(self, Vector3(0.05, 0.02, 1.76), Vector3(3.43, 0.247, 6.0), _m_gold, Vector3.ZERO, "PoolTrimR", false)
	_add_box(self, Vector3(6.86, 0.02, 0.05), Vector3(0, 0.247, 5.17), _m_gold, Vector3.ZERO, "PoolTrimBack", false)
	_add_box(self, Vector3(6.86, 0.02, 0.05), Vector3(0, 0.247, 6.83), _m_gold, Vector3.ZERO, "PoolTrimFront", false)
	var water_mat := _shader_mat(WATER_SHADER, {
		"water_deep": Color("#083b45"),
		"water_mid": Color("#17707a"),
		"water_light": Color("#a8d4c2")
	})
	_add_plane(self, Vector2(6.8, 1.7), Vector3(0, 0.15, 6.0), water_mat, "StillPool")
	# lily pads
	_add_cylinder(self, 0.34, 0.34, 0.02, Vector3(-1.5, 0.17, 6.0), _m_leaf, Vector3.ZERO, 24, false, "LilyPad")
	_add_cylinder(self, 0.25, 0.25, 0.02, Vector3(0.5, 0.17, 5.7), _m_leaf_light, Vector3.ZERO, 24, false, "LilyPad")
	_add_cylinder(self, 0.19, 0.19, 0.02, Vector3(1.75, 0.17, 6.25), _m_leaf, Vector3.ZERO, 24, false, "LilyPad")
	_add_sphere(self, 0.085, Vector3(-1.42, 0.20, 6.05), _m_coral_shape, Vector3.ZERO, Vector3(1.0, 0.7, 1.0), 12, 6, false, "Lotus")
	_add_sphere(self, 0.06, Vector3(-1.62, 0.20, 5.93), _m_cream_shape, Vector3.ZERO, Vector3(1.0, 0.7, 1.0), 12, 6, false, "Lotus")
	# benches facing the pool
	for side in [-1.0, 1.0]:
		var bx: float = side * 5.45
		_add_box(self, Vector3(0.62, 0.12, 2.05), Vector3(bx, 0.54, 6.0), _m_teal, Vector3.ZERO, "BenchSeat")
		_add_box(self, Vector3(0.12, 0.78, 2.05), Vector3(bx + side * 0.31, 0.94, 6.0), _m_teal, Vector3.ZERO, "BenchBack")
		_add_box(self, Vector3(0.16, 0.07, 2.05), Vector3(bx + side * 0.31, 1.36, 6.0), _m_gold, Vector3.ZERO, "BenchCrest")
		_add_box(self, Vector3(0.48, 0.46, 0.10), Vector3(bx, 0.23, 5.25), _m_cream, Vector3.ZERO, "BenchLeg")
		_add_box(self, Vector3(0.48, 0.46, 0.10), Vector3(bx, 0.23, 6.75), _m_cream, Vector3.ZERO, "BenchLeg")

func _build_props() -> void:
	# left exhibit — terracotta vase
	var px := -4.2
	var pz := 1.9
	_add_box(self, Vector3(1.35, 0.16, 1.35), Vector3(px, 0.08, pz), _m_cream, Vector3.ZERO, "VasePlinthFoot")
	_add_box(self, Vector3(1.05, 1.15, 1.05), Vector3(px, 0.735, pz), _m_wall, Vector3.ZERO, "VasePlinthBody")
	_add_box(self, Vector3(0.74, 0.82, 0.035), Vector3(px, 0.345 + 0.41, pz + 0.535), _m_cream_light, Vector3.ZERO, "VasePlinthPanel")
	_add_box(self, Vector3(1.22, 0.10, 1.22), Vector3(px, 1.36, pz), _m_cream, Vector3.ZERO, "VasePlinthCap")
	_add_box(self, Vector3(1.02, 0.035, 1.02), Vector3(px, 1.418, pz), _m_gold, Vector3.ZERO, "VasePlinthGold", false)
	_add_cylinder(self, 0.32, 0.28, 0.08, Vector3(px, 1.46, pz), _m_cream_shape, Vector3.ZERO, 28, true, "VaseFoot")
	_add_sphere(self, 0.52, Vector3(px, 2.03, pz), _m_coral_shape, Vector3.ZERO, Vector3(1.0, 1.12, 1.0), 36, 18, true, "VaseBelly")
	_add_cylinder(self, 0.22, 0.20, 0.42, Vector3(px, 2.78, pz), _m_cream_shape, Vector3.ZERO, 28, true, "VaseNeck")
	_add_torus(self, 0.195, 0.285, Vector3(px, 2.97, pz), _m_gold_shape, Vector3.ZERO, 32, 10, true, "VaseRim")
	_add_torus(self, 0.495, 0.57, Vector3(px, 2.12, pz), _m_gold, Vector3.ZERO, 40, 8, true, "VaseBand")
	# right exhibit — halo sphere
	px = 4.2
	_add_box(self, Vector3(1.35, 0.16, 1.35), Vector3(px, 0.08, pz), _m_cream, Vector3.ZERO, "HaloPlinthFoot")
	_add_box(self, Vector3(1.05, 1.15, 1.05), Vector3(px, 0.735, pz), _m_cream, Vector3.ZERO, "HaloPlinthBody")
	_add_box(self, Vector3(0.74, 0.82, 0.035), Vector3(px, 0.755, pz + 0.535), _m_teal, Vector3.ZERO, "HaloPlinthPanel")
	_add_box(self, Vector3(1.22, 0.10, 1.22), Vector3(px, 1.36, pz), _m_cream, Vector3.ZERO, "HaloPlinthCap")
	_add_box(self, Vector3(1.02, 0.035, 1.02), Vector3(px, 1.418, pz), _m_gold, Vector3.ZERO, "HaloPlinthGold", false)
	_add_box(self, Vector3(0.86, 0.20, 0.86), Vector3(px, 1.52, pz), _m_teal, Vector3.ZERO, "HaloBase")
	_add_cylinder(self, 0.16, 0.08, 0.36, Vector3(px, 1.80, pz), _m_cream_shape, Vector3.ZERO, 24, true, "HaloStem")
	_add_sphere(self, 0.43, Vector3(px, 2.27, pz), _m_cream_shape, Vector3.ZERO, Vector3(1.0, 1.08, 1.0), 36, 18, true, "HaloSphere")
	_add_torus(self, 0.55, 0.67, Vector3(px, 2.27, pz), _m_gold_shape, Vector3(90, 18, 0), 56, 12, true, "HaloRing")
	_add_sphere(self, 0.16, Vector3(px, 2.93, pz), _m_teal_shape, Vector3.ZERO, Vector3.ONE, 24, 12, true, "HaloFinial")
	# small exhibit labels on posts
	for lx in [-3.05, 3.05]:
		_add_cylinder(self, 0.025, 0.025, 0.86, Vector3(lx, 0.46, 2.75), _m_gold, Vector3.ZERO, 12, true, "LabelPost")
		_add_box(self, Vector3(0.44, 0.28, 0.035), Vector3(lx, 0.97, 2.75), _m_cream_light, Vector3(-28, lx * 6.0, 0), "LabelPlaque")

func _build_trees() -> void:
	var tree_pos := [Vector3(-8.35, 0, -3.05), Vector3(8.35, 0, -3.05), Vector3(-8.35, 0, 4.55), Vector3(8.35, 0, 4.55)]
	var idx := 0
	for tp in tree_pos:
		var root := Node3D.new()
		root.name = "TopiaryTree"
		root.position = tp
		root.rotation_degrees.y = fmod(idx * 67.0, 360.0)
		add_child(root)
		_add_cylinder(root, 0.48, 0.62, 0.80, Vector3(0, 0.40, 0), _m_cream_shape, Vector3.ZERO, 28, true, "Pot")
		_add_cylinder(root, 0.65, 0.65, 0.11, Vector3(0, 0.845, 0), _m_cream_shape, Vector3.ZERO, 28, true, "PotRim")
		_add_torus(root, 0.61, 0.68, Vector3(0, 0.80, 0), _m_gold, Vector3.ZERO, 36, 8, true, "PotBand")
		_add_cylinder(root, 0.11, 0.085, 2.25, Vector3(0, 1.95, 0), _m_trunk, Vector3.ZERO, 16, true, "Trunk")
		_add_sphere(root, 1.12, Vector3(0.0, 3.55, 0.0), _m_leaf, Vector3.ZERO, Vector3(1.0, 0.86, 1.0), 24, 12, true, "Crown")
		_add_sphere(root, 0.82, Vector3(0.62, 3.18, 0.25), _m_leaf_light, Vector3.ZERO, Vector3.ONE, 24, 12, true, "Crown")
		_add_sphere(root, 0.72, Vector3(-0.58, 3.95, -0.10), _m_leaf_light, Vector3.ZERO, Vector3.ONE, 24, 12, true, "Crown")
		_add_sphere(root, 0.62, Vector3(0.10, 4.42, -0.18), _m_leaf, Vector3.ZERO, Vector3.ONE, 24, 12, true, "Crown")
		for fpos in [Vector3(0.55, 4.0, 0.85), Vector3(-0.75, 3.45, 0.62), Vector3(0.9, 3.3, -0.45)]:
			_add_sphere(root, 0.075, fpos, _m_gold_shape, Vector3.ZERO, Vector3.ONE, 12, 6, true, "Fruit")
		idx += 1

func _build_dust() -> void:
	var p := CPUParticles3D.new()
	p.name = "SunDust"
	p.amount = 30
	p.lifetime = 10.0
	p.preprocess = 10.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(4.5, 2.6, 3.5)
	p.position = Vector3(0.0, 3.2, 0.6)
	p.direction = Vector3(0.25, 0.05, 0.0)
	p.spread = 40.0
	p.gravity = Vector3(0.01, -0.015, 0.0)
	p.initial_velocity_min = 0.02
	p.initial_velocity_max = 0.12
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	p.mesh = _make_dust_mesh()
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)

func _make_dust_mesh() -> SphereMesh:
	var sm := SphereMesh.new()
	sm.radius = 0.018
	sm.height = 0.036
	sm.radial_segments = 6
	sm.rings = 3
	sm.material = _m_dust
	return sm

# ── UI ───────────────────────────────────────────────────────

func _alpha(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, a)

func _label(parent: Control, text: String, pos: Vector2, font_size: int, color: Color, font: Font, node_name: String = "") -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if node_name != "":
		l.name = node_name
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", _alpha(INK, 0.5))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 3)
	l.add_theme_constant_override("shadow_outline_size", 5)
	parent.add_child(l)
	return l

func _line(parent: Control, pos: Vector2, size: Vector2, color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.position = pos
	r.size = size
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r

func _build_ui() -> void:
	var serif := SystemFont.new()
	serif.font_names = PackedStringArray(["Georgia", "Times New Roman", "Noto Serif"])
	serif.font_italic = false
	serif.allow_system_fallback = true
	var serif_italic := SystemFont.new()
	serif_italic.font_names = PackedStringArray(["Georgia", "Times New Roman", "Noto Serif"])
	serif_italic.font_italic = true
	serif_italic.allow_system_fallback = true
	var sans := SystemFont.new()
	sans.font_names = PackedStringArray(["Segoe UI", "Arial", "Noto Sans"])
	sans.allow_system_fallback = true

	var layer := CanvasLayer.new()
	layer.name = "GalleryOverlay"
	layer.layer = 5
	add_child(layer)
	var root := Control.new()
	root.name = "OverlayRoot"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui_root = root

	var shade := ColorRect.new()
	shade.name = "Vignette"
	shade.color = Color.WHITE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.material = _shader_mat(UI_SHADER, {"ink": Color("#07282c")})
	root.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# top-left editorial title block
	_label(root, "M U S E O   D E   L A   L U Z", Vector2(60, 44), 12, _alpha(CREAM, 0.92), sans, "MuseumName")
	var title := _label(root, "Quiet\nForms", Vector2(50, 68), 88, Color("#f8e8cf"), serif, "Title")
	title.add_theme_constant_override("line_spacing", -22)
	_line(root, Vector2(60, 286), Vector2(96, 2), GOLD_LIGHT)
	_line(root, Vector2(166, 286), Vector2(240, 1), _alpha(CREAM, 0.28))
	_label(root, "A courtyard in sunlight and shadow", Vector2(60, 300), 21, _alpha(CREAM, 0.9), serif_italic, "Subtitle")

	# top-right folio
	var folio := _label(root, "GALLERY I  ·  2026", Vector2(1076, 46), 12, _alpha(CREAM, 0.86), sans, "Folio")
	folio.size = Vector2(304, 22)
	folio.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var folio2 := _label(root, "CEL-SHADED STUDY", Vector2(1076, 68), 12, _alpha(GOLD_LIGHT, 0.86), sans, "Folio2")
	folio2.size = Vector2(304, 22)
	folio2.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	# bottom captions
	_label(root, "PROCEDURAL COURTYARD  ·  FORWARD+  ·  60 FPS TARGET", Vector2(60, 842), 10, _alpha(CREAM, 0.72), sans, "TechnicalCaption")
	_phase_label = _label(root, "GOLDEN HOUR", Vector2(1076, 800), 13, GOLD_LIGHT, sans, "LightName")
	_phase_label.size = Vector2(304, 22)
	_phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var hint := _label(root, "SPACE  —  CHANGE LIGHT", Vector2(1076, 824), 10, _alpha(CREAM, 0.75), sans, "Hint")
	hint.size = Vector2(304, 22)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
