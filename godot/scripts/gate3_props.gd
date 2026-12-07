extends RefCounted
class_name Gate3Props
## Small low-poly museum props: potted plants.
## Plants are rendered with MultiMeshInstance3D (one draw per material family)
## and receive a single box collider per pot. Baseboards, door casings, benches
## and room signs already exist in the venue builder; they inherit the new PBR
## materials and do not need duplicates here.
##
## Gate 8: the Gate 3 wayfinding plates ("参观动线 / 西翼展厅 / 东翼展厅") and
## their `_add_wall_sign` helpers are deleted. The museum keeps only one
## in-world text node, the identity plate built by museum_builder.gd.

var museum: MuseumVenue
var materials: Dictionary
var root: Node3D
var kit
var _plant_seed := 20261114


func _init(venue: MuseumVenue, material_library: Dictionary) -> void:
	museum = venue
	materials = material_library
	kit = venue.kit


func build() -> Node3D:
	root = Node3D.new()
	root.name = "Gate3Props"
	museum.add_child(root)
	_build_plants()
	return root


# ---------------------------------------------------------------------------
# Plants
# ---------------------------------------------------------------------------


func _build_plants() -> void:
	# Corner plants stay out of the main walking route. Each base is on the
	# actual floor (upper gallery plants use y = 6.6).
	var plants := [
		{"position": Vector3(-6.10, 0.0, 20.15), "scale": 1.12, "yaw": 18.0},
		{"position": Vector3(6.10, 0.0, 20.15), "scale": 1.12, "yaw": -22.0},
		{"position": Vector3(-11.65, 0.0, 16.65), "scale": 1.18, "yaw": 35.0},
		{"position": Vector3(11.65, 0.0, 16.65), "scale": 1.18, "yaw": -35.0},
		{"position": Vector3(-11.65, 0.0, 0.65), "scale": 1.05, "yaw": -12.0},
		{"position": Vector3(11.65, 0.0, 0.65), "scale": 1.05, "yaw": 12.0},
		{"position": Vector3(-28.55, 0.0, 4.0), "scale": 1.0, "yaw": 8.0},
		{"position": Vector3(28.55, 0.0, 4.0), "scale": 1.0, "yaw": -8.0},
		{"position": Vector3(-11.65, 0.0, -14.7), "scale": 1.05, "yaw": 20.0},
		{"position": Vector3(11.65, 0.0, -14.7), "scale": 1.05, "yaw": -20.0},
		{"position": Vector3(-11.65, MuseumVenue.UPPER, -14.8), "scale": 1.0, "yaw": 15.0},
		{"position": Vector3(11.65, MuseumVenue.UPPER, -14.8), "scale": 1.0, "yaw": -15.0},
	]

	var pot_mesh := CylinderMesh.new()
	pot_mesh.top_radius = 0.84
	pot_mesh.bottom_radius = 0.64
	pot_mesh.height = 1.0
	pot_mesh.radial_segments = 12
	pot_mesh.rings = 1
	var rim_mesh := CylinderMesh.new()
	rim_mesh.top_radius = 0.90
	rim_mesh.bottom_radius = 0.90
	rim_mesh.height = 0.08
	rim_mesh.radial_segments = 12
	var soil_mesh := CylinderMesh.new()
	soil_mesh.top_radius = 0.78
	soil_mesh.bottom_radius = 0.78
	soil_mesh.height = 0.035
	soil_mesh.radial_segments = 12
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.72
	trunk_mesh.bottom_radius = 1.0
	trunk_mesh.height = 1.0
	trunk_mesh.radial_segments = 8
	trunk_mesh.rings = 1
	var leaf_mesh := SphereMesh.new()
	leaf_mesh.radius = 1.0
	leaf_mesh.height = 1.55
	leaf_mesh.radial_segments = 8
	leaf_mesh.rings = 4

	var pot_transforms: Array[Transform3D] = []
	var rim_transforms: Array[Transform3D] = []
	var soil_transforms: Array[Transform3D] = []
	var trunk_transforms: Array[Transform3D] = []
	var dark_leaf_transforms: Array[Transform3D] = []
	var light_leaf_transforms: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = _plant_seed

	for plant in plants:
		var base: Vector3 = plant["position"]
		var unit: float = plant["scale"]
		var yaw: float = deg_to_rad(float(plant["yaw"]))
		var pot_height := 0.56 * unit
		pot_transforms.append(_xform(base + Vector3.UP * pot_height * 0.5, Vector3(0.48 * unit, pot_height, 0.48 * unit), yaw))
		rim_transforms.append(_xform(base + Vector3.UP * (pot_height + 0.02), Vector3(0.49 * unit, 0.07, 0.49 * unit), yaw))
		soil_transforms.append(_xform(base + Vector3.UP * (pot_height + 0.005), Vector3(0.44 * unit, 0.035, 0.44 * unit), yaw))
		var trunk_height := 1.15 * unit
		trunk_transforms.append(_xform(base + Vector3.UP * (pot_height + trunk_height * 0.5), Vector3(0.045 * unit, trunk_height, 0.045 * unit), yaw + 0.25))

		# Olive/fiddle-leaf style low-poly canopy: overlapping flattened spheres.
		for index in range(10):
			var angle := rng.randf_range(0.0, TAU)
			var radius := rng.randf_range(0.1, 0.55) * unit
			var center := base + Vector3(
				cos(angle) * radius,
				pot_height + trunk_height + rng.randf_range(0.05, 0.78) * unit,
				sin(angle) * radius
			)
			var cluster_scale := Vector3(
				rng.randf_range(0.30, 0.50) * unit,
				rng.randf_range(0.22, 0.40) * unit,
				rng.randf_range(0.30, 0.50) * unit
			)
			var transform := _xform(center, cluster_scale, rng.randf_range(0.0, TAU))
			if index % 3 == 0:
				light_leaf_transforms.append(transform)
			else:
				dark_leaf_transforms.append(transform)

		# Pot collision only; foliage is allowed to overlap the room visually.
		kit.add_collision_box(
			base + Vector3(0, pot_height * 0.5, 0),
			Vector3(0.98 * unit, pot_height, 0.98 * unit),
			Vector3.ZERO,
			"plant_pot"
		)

	_add_multimesh("PlantPots", pot_mesh, materials["stone_dark"], pot_transforms)
	_add_multimesh("PlantRims", rim_mesh, materials["brass_dark"], rim_transforms)
	_add_multimesh("PlantSoil", soil_mesh, materials["bark"], soil_transforms)
	_add_multimesh("PlantTrunks", trunk_mesh, materials["bark"], trunk_transforms)
	_add_multimesh("PlantLeavesDark", leaf_mesh, materials["foliage"], dark_leaf_transforms, false)
	_add_multimesh("PlantLeavesLight", leaf_mesh, materials["foliage_light"], light_leaf_transforms, false)


func _xform(position: Vector3, scale: Vector3, yaw: float) -> Transform3D:
	var basis := Basis(Vector3.UP, yaw) * Basis.from_scale(scale)
	return Transform3D(basis, position)


func _add_multimesh(
	node_name: String,
	mesh: Mesh,
	material: Material,
	transforms: Array[Transform3D],
	cast_shadow: bool = true
) -> void:
	if transforms.is_empty():
		return
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = transforms.size()
	multi.visible_instance_count = transforms.size()
	for index in range(transforms.size()):
		multi.set_instance_transform(index, transforms[index])
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = multi
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(instance)
