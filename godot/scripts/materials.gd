extends RefCounted
## Gate 3 / Gate 7 PBR material library for the Museum of Memory.
##
## Textures are real CC0 Poly Haven JPG maps downloaded by
## scripts/fetch_gate3_assets.py. Architecture uses world-space triplanar
## mapping (world_pos / world_size) so a box wall/floor gets the same
## real-world texel density regardless of mesh UVs. Since Gate 7 the PBR
## materials are ShaderMaterial instances running shaders/architecture.gdshader,
## which adds macro value-noise variation, wall-base grime and 1.2 m panel
## joints on top of the standard albedo/normal/roughness/AO set. Material world
## sizes are recorded in metadata and in the asset ledger. No system fonts,
## textures or network access are needed at runtime.

const TEXTURE_ROOT := "res://assets/gate3/materials/"
const ARCHITECTURE_SHADER_PATH := "res://shaders/architecture.gdshader"
const LENS_SHADER_PATH := "res://shaders/lens.gdshader"

static var _architecture_shader: Shader = null
static var _lens_shader: Shader = null
static var _white_texture_cache: ImageTexture = null
static var _flat_normal_texture_cache: ImageTexture = null


static func release_exit_cache() -> void:
	## 退出时清空静态缓存：静态变量默认会活到渲染服务器关闭之后，
	## 会让导出模板退出时挂起十几秒并堆损坏崩溃（泄漏的 Shader RID
	## 就是这里的 architecture.gdshader）。
	_architecture_shader = null
	_lens_shader = null
	_white_texture_cache = null
	_flat_normal_texture_cache = null


static func get_library() -> Dictionary:
	var library := {
		"stone_floor": _pbr("floor_marble", 2.6, Color(0.78, 0.73, 0.65), 0.82, 0.0),
		"stone_floor_dark": _pbr("floor_marble", 1.7, Color(0.40, 0.37, 0.33), 0.86, 0.0),
		"wood_floor": _pbr("floor_parquet", 2.8, Color(0.57, 0.46, 0.36), 0.62, 0.0),
		"plaster": _pbr("wall_plaster", 3.6, Color(0.69, 0.63, 0.54), 0.92, 0.0),
		"plaster_warm": _pbr("wall_plaster", 2.8, Color(0.64, 0.57, 0.47), 0.94, 0.0),
		"plaster_deep": _pbr("wall_plaster", 2.6, Color(0.36, 0.31, 0.26), 0.94, 0.0),
		"special_wall": _pbr("wool_acoustic", 1.2, Color(0.36, 0.32, 0.28), 0.9, 0.0),
		"foliage": _flat(Color(0.085, 0.20, 0.085), 0.82, 0.0),
		"foliage_light": _flat(Color(0.14, 0.28, 0.11), 0.8, 0.0),
		"bark": _flat(Color(0.13, 0.09, 0.06), 0.9, 0.0),
		"courtyard": _pbr("paving_courtyard", 2.6, Color(0.75, 0.69, 0.60), 0.88, 0.0),
		"runner": _pbr("velvet_runner", 0.9, Color(0.42, 0.15, 0.14), 0.86, 0.0),
		"ceiling": _pbr("wall_plaster", 4.0, Color(0.77, 0.73, 0.65), 0.94, 0.0),
		"ceiling_dark": _pbr("wool_acoustic", 1.4, Color(0.34, 0.315, 0.28), 0.92, 0.0),
		"limestone": _pbr("floor_marble", 2.2, Color(0.74, 0.70, 0.63), 0.66, 0.0),
		"limestone_light": _pbr("floor_marble", 2.0, Color(0.88, 0.84, 0.76), 0.58, 0.0),
		"stone_dark": _pbr("floor_marble", 1.6, Color(0.31, 0.29, 0.26), 0.74, 0.0),
		"walnut": _pbr("wood_walnut", 1.2, Color(0.43, 0.32, 0.24), 0.42, 0.0, true, 0.15),
		"walnut_light": _pbr("wood_walnut", 1.0, Color(0.60, 0.47, 0.35), 0.48, 0.0, true, 0.12),
		"brass": _pbr("metal_worn", 0.8, Color(0.79, 0.58, 0.30), 0.28, 0.72, false),
		"brass_dark": _pbr("metal_worn", 0.8, Color(0.43, 0.31, 0.16), 0.42, 0.68, false),
		"black_steel": _pbr("metal_worn", 0.7, Color(0.10, 0.096, 0.088), 0.42, 0.55, false),
		"cast_iron": _pbr("metal_worn", 0.9, Color(0.13, 0.122, 0.108), 0.55, 0.42, false),
		"canvas": _pbr("wall_plaster", 1.0, Color(0.68, 0.62, 0.54), 0.9, 0.0),
		"canvas_light": _pbr("wall_plaster", 1.0, Color(0.82, 0.77, 0.68), 0.9, 0.0),
		"display_wall": _pbr("wool_acoustic", 0.7, Color(0.30, 0.27, 0.235), 0.92, 0.0),
		"plinth_white": _pbr("floor_marble", 0.9, Color(0.82, 0.78, 0.71), 0.48, 0.0),
		"plinth_dark": _pbr("wood_walnut", 0.8, Color(0.22, 0.17, 0.13), 0.46, 0.02),
		"leather": _pbr("leather_bench", 0.8, Color(0.57, 0.44, 0.33), 0.60, 0.0),
		"terrazzo": _pbr("paving_courtyard", 1.6, Color(0.65, 0.60, 0.53), 0.55, 0.0),
		"stone_limestone": _pbr("stone_limestone", 2.4, Color(0.58, 0.50, 0.40), 0.8, 0.0),
		"accent_teal": _flat(Color(0.16, 0.31, 0.30), 0.5, 0.08),
		"accent_rust": _flat(Color(0.44, 0.19, 0.09), 0.55, 0.04),
		"accent_ochre": _flat(Color(0.53, 0.41, 0.22), 0.6, 0.02),
		"accent_slate": _flat(Color(0.22, 0.28, 0.32), 0.45, 0.06),
		"emissive_warm": _emissive(Color(1.0, 0.70, 0.40), 2.0),
		"emissive_soft": _emissive(Color(1.0, 0.83, 0.61), 0.6),
		"exterior_glass": _glass(0.075),
		"glass": _glass(0.045),
		# Gate 4 theme materials. All derive from the same CC0 PBR sets; tints
		# carry the theme identity instead of downloading one texture per room.
		"red_lacquer": _pbr("wood_walnut", 1.0, Color(0.38, 0.075, 0.052), 0.28, 0.0, true, 0.08),
		"dark_timber": _pbr("wood_walnut", 1.3, Color(0.15, 0.105, 0.07), 0.52, 0.0, true, 0.12),
		"cinnabar": _pbr("wall_plaster", 2.7, Color(0.31, 0.055, 0.042), 0.78, 0.0),
		"jade_tile": _flat(Color(0.075, 0.205, 0.155), 0.56, 0.06),
		# Roof tiles stay on StandardMaterial3D: venue_build_kit._roof_material()
		# duplicates the material and sets cull_disabled, and the roof is a thin
		# unclosed shell.
		"roof_tile": _pbr_standard("stone_limestone", 0.9, Color(0.145, 0.235, 0.19), 0.56, 0.02, true, 1.2),
		"charcoal_tile": _flat(Color(0.105, 0.102, 0.095), 0.48, 0.05),
		"stone_court": _pbr("paving_courtyard", 2.0, Color(0.56, 0.53, 0.48), 0.88, 0.0),
		"paper_lantern": _emissive(Color(1.0, 0.46, 0.24), 2.2),
		"bronze_green": _pbr("metal_worn", 0.8, Color(0.22, 0.31, 0.24), 0.58, 0.45, false),
		"white_concrete": _pbr("wall_plaster", 3.2, Color(0.82, 0.80, 0.75), 0.90, 0.0, true, 1.0, 1.2, 0.35, 0.16),
		"bright_concrete": _pbr("wall_plaster", 3.8, Color(0.91, 0.89, 0.84), 0.86, 0.0, true, 1.0, 1.2, 0.30, 0.16, 0.09),
		"microcement": _pbr("floor_marble", 2.2, Color(0.56, 0.55, 0.52), 0.52, 0.0, true, 1.0, 0.0, 0.35),
		"oak": _pbr("wood_walnut", 1.1, Color(0.64, 0.48, 0.32), 0.52, 0.0, true, 0.1),
		"oak_light": _pbr("floor_parquet", 2.1, Color(0.70, 0.56, 0.40), 0.62, 0.0),
		"black_metal": _pbr("metal_worn", 0.8, Color(0.13, 0.134, 0.142), 0.44, 0.35, false),
		"gallery_white": _pbr("wall_plaster", 3.6, Color(0.89, 0.875, 0.845), 0.92, 0.0, true, 1.0, 1.2, 0.26, 0.16, 0.09),
		# Gallery floor: large polished slab grid plus a little foot-traffic grime.
		"gallery_floor": _pbr("floor_marble", 2.4, Color(0.61, 0.60, 0.58), 0.44, 0.0, true, 1.0, 1.2, 0.35, 0.12, 0.08),
		"gallery_concrete": _pbr("wall_plaster", 3.4, Color(0.70, 0.69, 0.66), 0.88, 0.0, true, 1.0, 1.2, 0.26, 0.12, 0.08),
		"accent_blue": _flat(Color(0.13, 0.22, 0.34), 0.55, 0.02),
		"tech_panel": _pbr("metal_worn", 0.9, Color(0.10, 0.112, 0.128), 0.46, 0.40, false),
		"tech_floor": _pbr("floor_marble", 2.6, Color(0.10, 0.108, 0.118), 0.24, 0.4),
		"led_cyan": _emissive(Color(0.10, 0.74, 1.0), 4.0),
		"led_magenta": _emissive(Color(0.90, 0.13, 0.58), 3.2),
		"led_white": _emissive(Color(0.74, 0.86, 1.0), 2.6),
		"screen_dark": _emissive(Color(0.05, 0.085, 0.14), 1.1),
		"brick_red": _pbr("stone_limestone", 2.2, Color(0.46, 0.19, 0.13), 0.86, 0.0, true, 1.0),
		"school_wood": _pbr("wood_walnut", 1.3, Color(0.52, 0.36, 0.23), 0.55, 0.0, true, 0.12),
		"school_green": _flat(Color(0.18, 0.29, 0.22), 0.5, 0.08),
		"chalkboard": _flat(Color(0.075, 0.125, 0.105), 0.78, 0.0),
		"terrazzo_warm": _pbr("paving_courtyard", 1.6, Color(0.69, 0.63, 0.54), 0.46, 0.0),
		"paper": _flat(Color(0.80, 0.74, 0.62), 0.9, 0.0),
		"water": _water(),
		"bamboo_culm": _flat(Color(0.22, 0.31, 0.13), 0.58, 0.0),
		"black": _flat(Color(0.012, 0.011, 0.01), 0.9, 0.0),
		# Gate 5 foliage / interior materials. Leaf cards use a generated
		# silhouette texture so close-up trees no longer read as giant spheres.
		"leaf_card": _leaf_material(Color(0.16, 0.30, 0.12)),
		"leaf_card_light": _leaf_material(Color(0.29, 0.45, 0.17)),
		"leaf_card_dark": _leaf_material(Color(0.075, 0.16, 0.065)),
		"leaf_card_gold": _leaf_material(Color(0.45, 0.33, 0.10)),
		"tree_bark": _pbr("wood_walnut", 0.55, Color(0.19, 0.12, 0.075), 0.82, 0.0, true, 1.6),
		"tree_bark_light": _pbr("wood_walnut", 0.55, Color(0.31, 0.22, 0.13), 0.78, 0.0, true, 1.4),
		"soil": _pbr("paving_courtyard", 0.52, Color(0.095, 0.070, 0.048), 0.98, 0.0),
		"soil_light": _pbr("paving_courtyard", 0.52, Color(0.19, 0.15, 0.10), 0.96, 0.0),
		"theater_seat": _pbr("leather_bench", 0.62, Color(0.34, 0.075, 0.055), 0.66, 0.0),
		"theater_seat_light": _pbr("velvet_runner", 0.58, Color(0.46, 0.12, 0.085), 0.72, 0.0),
		"tech_wall": _pbr("metal_worn", 0.9, Color(0.13, 0.15, 0.175), 0.42, 0.40, false),
		"tech_wall_warm": _pbr("metal_worn", 0.8, Color(0.17, 0.163, 0.15), 0.40, 0.30, false),
		# Gate 7 detail palette. The shared geometry kit references these keys for
		# skirting, casings, furniture, slats and light fixtures; they are additive
		# and do not replace any Gate 3-5 key above.
		"stone_base": _pbr("stone_limestone", 0.9, Color(0.37, 0.345, 0.31), 0.72, 0.0, true, 0.8),
		"stone_trim": _pbr("stone_limestone", 0.8, Color(0.66, 0.62, 0.55), 0.58, 0.0, true, 0.55),
		"white_paint": _pbr("wall_plaster", 3.4, Color(0.90, 0.888, 0.862), 0.66, 0.0, true, 0.35, 1.2, 0.24, 0.12, 0.07),
		"warm_paint": _pbr("wall_plaster", 3.6, Color(0.86, 0.82, 0.74), 0.72, 0.0, true, 0.4, 0.0, 0.20, 0.16, 0.07),
		"dark_steel": _pbr("metal_worn", 0.8, Color(0.16, 0.168, 0.18), 0.42, 0.35, false),
		"brushed_brass": _pbr("metal_worn", 0.7, Color(0.72, 0.54, 0.28), 0.30, 0.9, false),
		"patina_bronze": _pbr("metal_worn", 0.8, Color(0.30, 0.40, 0.33), 0.55, 0.55, false),
		"acoustic_felt": _pbr("wool_acoustic", 0.7, Color(0.30, 0.285, 0.265), 0.95, 0.0),
		"acoustic_slat": _pbr("wood_walnut", 1.0, Color(0.32, 0.24, 0.18), 0.60, 0.0, true, 0.6),
		"dark_concrete": _pbr("paving_courtyard", 2.2, Color(0.30, 0.30, 0.29), 0.88, 0.0, true, 1.0, 1.2, 0.0, 0.10),
		"terrazzo_fine": _pbr("paving_courtyard", 2.4, Color(0.66, 0.64, 0.60), 0.44, 0.0, true, 0.3),
		# Gate 8 (restrained emissive pass only): fixture lenses and diffusers were
		# clipping to flat white shapes at gate7 energies — tech facade media
		# heroes and media-wall content strips (diffuser) read as bare white
		# rectangles, and lens_warm fixture discs lost their warm tint. Energies
		# go down 2.4 -> 1.9 (lens_warm, -21%) and 1.2 -> 0.9 (diffuser, -25%).
		# No albedo, texture, world-scale or shader contract is touched, and the
		# museum (Gate 3 lightmap baseline) does not use either key.
		"lens_warm": _emissive(Color(1.0, 0.78, 0.52), 1.9),
		"diffuser": _emissive(Color(1.0, 0.92, 0.82), 0.9),
		"ink_paper": _flat(Color(0.86, 0.81, 0.71), 0.92, 0.0),
		"bamboo_green": _flat(Color(0.235, 0.33, 0.16), 0.62, 0.0),
		"display_glass": _display_glass(),
	}
	return library


static func with_tint(base: Material, tint: Color, roughness_value: float, metallic_value: float = -1.0) -> Material:
	## Theme variant helper. Works for both material types so venue scripts do not
	## need to know whether a library key is a shader or a StandardMaterial3D.
	if base == null:
		var fallback := StandardMaterial3D.new()
		fallback.albedo_color = tint
		fallback.roughness = clampf(roughness_value, 0.0, 1.0)
		if metallic_value >= 0.0:
			fallback.metallic = clampf(metallic_value, 0.0, 1.0)
		return fallback
	var copy := base.duplicate() as Material
	if copy is ShaderMaterial:
		var shader_material := copy as ShaderMaterial
		shader_material.set_shader_parameter("tint", tint)
		shader_material.set_shader_parameter("roughness_base", clampf(roughness_value, 0.0, 1.0))
		if metallic_value >= 0.0:
			shader_material.set_shader_parameter("metallic_base", clampf(metallic_value, 0.0, 1.0))
	elif copy is StandardMaterial3D:
		var standard := copy as StandardMaterial3D
		standard.albedo_color = tint
		standard.roughness = clampf(roughness_value, 0.0, 1.0)
		if metallic_value >= 0.0:
			standard.metallic = clampf(metallic_value, 0.0, 1.0)
	return copy


static func apply_world_size(material: Material, world_size: float) -> void:
	## Theme hook for retuning texel density without knowing the material type.
	if material == null:
		return
	var safe_size := maxf(world_size, 0.05)
	if material is ShaderMaterial:
		(material as ShaderMaterial).set_shader_parameter("world_size", safe_size)
	elif material is StandardMaterial3D:
		(material as StandardMaterial3D).uv1_scale = Vector3.ONE / safe_size
	material.set_meta("texel_world_size_m", safe_size)


static func lens_material() -> ShaderMaterial:
	## Full-screen photographic lens pass for Main.tscn (canvas_item shader).
	var shader := _get_lens_shader()
	if shader == null:
		return null
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("vignette_strength", 0.25)
	material.set_shader_parameter("vignette_softness", 0.55)
	material.set_shader_parameter("grain_strength", 0.006)
	material.set_shader_parameter("chromatic_aberration", 0.0006)
	material.set_shader_parameter("time", 0.0)
	return material


static func _get_architecture_shader() -> Shader:
	if _architecture_shader == null and ResourceLoader.exists(ARCHITECTURE_SHADER_PATH):
		_architecture_shader = load(ARCHITECTURE_SHADER_PATH) as Shader
	return _architecture_shader


static func _get_lens_shader() -> Shader:
	if _lens_shader == null and ResourceLoader.exists(LENS_SHADER_PATH):
		_lens_shader = load(LENS_SHADER_PATH) as Shader
	return _lens_shader


static func library_pbr(
	set_name: String,
	world_size: float,
	tint: Color,
	roughness: float,
	metallic: float = 0.0,
	use_albedo: bool = true,
	normal_strength: float = 1.0,
	macro_variation: float = 0.06
) -> Material:
	## Gate 9 material-library set using the same world-space shader as Gate 3.
	## This keeps campus architecture on one PBR path while allowing the more
	## specific brick / paving / timber sets already shipped under library/.
	var base := "res://assets/library/materials/%s/" % set_name
	return pbr_from_texture_root(
		set_name, base, world_size, tint, roughness, metallic,
		use_albedo, normal_strength, macro_variation
	)


static func pbr_from_texture_root(
	set_name: String,
	texture_root: String,
	world_size: float,
	tint: Color,
	roughness: float,
	metallic: float = 0.0,
	use_albedo: bool = true,
	normal_strength: float = 1.0,
	macro_variation: float = 0.06
) -> Material:
	## Explicit source path for project-authored materials such as the campus
	## lawn; the built-in shader, mipmaps, and material metadata stay consistent.
	return _pbr(
		set_name, world_size, tint, roughness, metallic, use_albedo,
		normal_strength, 0.0, 0.0, 0.16, macro_variation, texture_root
	)


static func _pbr(
	set_name: String,
	world_size: float,
	tint: Color,
	roughness: float,
	metallic: float,
	use_albedo: bool = true,
	normal_strength: float = 1.0,
	panel_size: float = 0.0,
	grime: float = 0.0,
	panel_darken: float = 0.16,
	macro_variation: float = 0.06,
	texture_root_override: String = ""
) -> Material:
	## World-space triplanar architecture material. Trailing arguments are the
	## Gate 7 detail knobs: panel joints, wall-base grime, macro variation.
	var shader := _get_architecture_shader()
	if shader == null:
		return _pbr_standard(set_name, world_size, tint, roughness, metallic, use_albedo, normal_strength, texture_root_override)
	var base := texture_root_override if not texture_root_override.is_empty() else TEXTURE_ROOT + set_name + "/"
	var material := ShaderMaterial.new()
	material.shader = shader
	# 写入资源名：审计工具按 resource_name 报告材质，排查 z-fighting 时可读。
	material.resource_name = set_name
	var albedo := _load_texture(base + "albedo.jpg") if use_albedo else null
	material.set_shader_parameter("albedo_tex", albedo if albedo != null else _white_texture())
	var normal := _load_texture(base + "normal.jpg")
	material.set_shader_parameter("normal_tex", normal if normal != null else _flat_normal_texture())
	var rough := _load_texture(base + "roughness.jpg")
	material.set_shader_parameter("roughness_tex", rough if rough != null else _white_texture())
	var ao := _load_texture(base + "ao.jpg")
	material.set_shader_parameter("ao_tex", ao if ao != null else _white_texture())
	material.set_shader_parameter("tint", tint)
	material.set_shader_parameter("world_size", maxf(world_size, 0.05))
	material.set_shader_parameter("roughness_base", clampf(roughness, 0.0, 1.0))
	material.set_shader_parameter("metallic_base", clampf(metallic, 0.0, 1.0))
	material.set_shader_parameter("specular_base", 0.5)
	material.set_shader_parameter("normal_strength", normal_strength)
	material.set_shader_parameter("ao_strength", 1.0)
	material.set_shader_parameter("ao_light_affect", 0.18)
	material.set_shader_parameter("macro_variation", macro_variation)
	material.set_shader_parameter("macro_roughness", 0.10)
	material.set_shader_parameter("macro_scale", 0.20)
	material.set_shader_parameter("grime_amount", grime)
	material.set_shader_parameter("grime_height", 0.9)
	material.set_shader_parameter("grime_color", Color(0.185, 0.160, 0.135))
	material.set_shader_parameter("grime_roughness", 0.14)
	material.set_shader_parameter("panel_size", maxf(panel_size, 0.0))
	material.set_shader_parameter("panel_seam", 0.006)
	material.set_shader_parameter("panel_darken", panel_darken)
	material.set_shader_parameter("panel_roughness", 0.10)
	material.set_shader_parameter("panel_normal", 0.22)
	material.set_shader_parameter("panel_wall_aspect", 2.0)
	material.set_meta("texel_world_size_m", world_size)
	material.set_meta("pbr_set", set_name)
	return material


static func _pbr_standard(
	set_name: String,
	world_size: float,
	tint: Color,
	roughness: float,
	metallic: float,
	use_albedo: bool = true,
	normal_strength: float = 1.0,
	texture_root_override: String = ""
) -> StandardMaterial3D:
	## Legacy StandardMaterial3D path: used by roof_tile (duplicated by
	## venue_build_kit._roof_material) and as a fallback if the shader is missing.
	var base := texture_root_override if not texture_root_override.is_empty() else TEXTURE_ROOT + set_name + "/"
	var material := StandardMaterial3D.new()
	material.resource_name = set_name
	material.albedo_color = tint
	var albedo := _load_texture(base + "albedo.jpg")
	if use_albedo and albedo != null:
		material.albedo_texture = albedo
	var normal := _load_texture(base + "normal.jpg")
	if normal != null:
		material.normal_enabled = true
		material.normal_texture = normal
		material.normal_scale = normal_strength
	var rough := _load_texture(base + "roughness.jpg")
	if rough != null:
		material.roughness_texture = rough
	var ao := _load_texture(base + "ao.jpg")
	if ao != null:
		material.ao_enabled = true
		material.ao_texture = ao
		material.ao_light_affect = 0.4
	material.roughness = roughness
	material.metallic = metallic
	material.metallic_specular = 0.5
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.texture_repeat = true
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	# uv1_scale is inverse world size: a 2 m stone pattern repeats every 2 m.
	material.uv1_scale = Vector3.ONE / maxf(world_size, 0.05)
	material.uv1_triplanar_sharpness = 0.55
	material.cull_mode = BaseMaterial3D.CULL_BACK
	material.set_meta("texel_world_size_m", world_size)
	material.set_meta("pbr_set", set_name)
	return material


static func _load_texture(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


static func _white_texture() -> ImageTexture:
	if _white_texture_cache == null:
		var image := Image.create(2, 2, false, Image.FORMAT_RGBA8)
		image.fill(Color.WHITE)
		_white_texture_cache = ImageTexture.create_from_image(image)
	return _white_texture_cache


static func _flat_normal_texture() -> ImageTexture:
	if _flat_normal_texture_cache == null:
		var image := Image.create(2, 2, false, Image.FORMAT_RGBA8)
		image.fill(Color(0.5, 0.5, 1.0))
		_flat_normal_texture_cache = ImageTexture.create_from_image(image)
	return _flat_normal_texture_cache


static func _leaf_material(tint: Color) -> StandardMaterial3D:
	var image := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.0, 0.0, 0.0, 0.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(tint.r * 10000.0 + tint.g * 777.0 + tint.b * 131.0)
	var leaf_angles: Array[float] = []
	var leaf_scales: Array[float] = []
	for leaf_index in range(5):
		leaf_angles.append(-1.1 + 0.55 * float(leaf_index) + rng.randf_range(-0.10, 0.10))
		leaf_scales.append(rng.randf_range(0.86, 1.10))
	# One card holds a small spray of lanceolate leaves instead of a single
	# disc. At tree distance this gives a much more organic canopy silhouette
	# while still being one alpha-scissored MultiMesh draw call.
	for y in range(128):
		for x in range(128):
			var dx := (float(x) - 63.5) / 63.5
			var dy := (float(y) - 63.5) / 63.5
			var best_alpha := 0.0
			var best_color := Color(0.0, 0.0, 0.0, 0.0)
			for leaf_index in range(5):
				var angle := leaf_angles[leaf_index]
				var ca := cos(angle)
				var sa := sin(angle)
				var lx := ca * dx + sa * dy
				var ly := -sa * dx + ca * dy
				var t := clampf((ly + 1.0) * 0.5, 0.0, 1.0)
				if t < 0.03 or t > 0.98:
					continue
				var half_width := 0.33 * pow(sin(PI * t), 0.62) * leaf_scales[leaf_index]
				var edge := absf(lx) / maxf(half_width, 0.001)
				if edge >= 1.0:
					continue
				var alpha := smoothstep(1.0, 0.80, edge) * smoothstep(0.0, 0.035, t) * smoothstep(1.0, 0.965, t)
				if alpha <= best_alpha:
					continue
				var vein := exp(-pow(lx / maxf(0.008 + half_width * 0.10, 0.001), 2.0)) * 0.12
				var shade := 0.62 + 0.38 * (1.0 - t) + vein
				best_color = Color(tint.r * shade, tint.g * shade, tint.b * shade, alpha)
				best_alpha = alpha
			if best_alpha > 0.0:
				image.set_pixel(x, y, best_color)
	image.generate_mipmaps()
	var material := StandardMaterial3D.new()
	material.albedo_texture = ImageTexture.create_from_image(image)
	material.albedo_color = Color.WHITE
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.alpha_scissor_threshold = 0.32
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.68
	material.metallic = 0.0
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	material.backlight_enabled = true
	material.backlight = Color(0.22, 0.34, 0.14)
	return material


static func _flat(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return material


static func _emissive(color: Color, energy: float) -> StandardMaterial3D:
	var material := _flat(color, 0.35, 0.0)
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material


static func _water() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.075, 0.16, 0.15, 0.72)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 0.08
	material.metallic = 0.18
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return material


static func _glass(alpha: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.78, 0.87, 0.90, alpha)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 0.018
	material.metallic = 0.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.disable_receive_shadows = true
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return material


static func _display_glass() -> StandardMaterial3D:
	## Cleaner than the visitor-facing `glass`: near-zero roughness and a very
	## low alpha so display cases do not veil the exhibits behind them. The box
	## has culling disabled, so the visitor looks through two faces stacked;
	## keep the per-face alpha around 1% so the pane reads as barely there.
	var material := _glass(0.01)
	material.albedo_color = Color(0.9, 0.94, 0.95, 0.01)
	material.roughness = 0.003
	return material
