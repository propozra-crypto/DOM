class_name ArenaBuilder
extends RefCounted

const ARENA_HALF: float = 25.0


static func build_arena(root: Node3D) -> void:
	_setup_environment(root)
	_setup_lighting(root)
	_build_floor(root)
	_build_perimeter_walls(root)
	_build_cover_monoliths(root)


static func _setup_environment(root: Node3D) -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.015, 0.025, 0.065)
	sky_mat.sky_horizon_color = Color(0.04, 0.13, 0.26)
	sky_mat.ground_bottom_color = Color(0.01, 0.015, 0.03)
	sky_mat.ground_horizon_color = Color(0.03, 0.09, 0.19)
	sky_mat.sky_curve = 0.12

	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.11, 0.16, 0.28)
	env.ambient_light_energy = 0.85
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05

	# Neon Glow (optimized for Mobile renderer)
	env.glow_enabled = true
	env.glow_intensity = 1.15
	env.glow_strength = 1.08
	env.glow_bloom = 0.22
	env.glow_hdr_threshold = 0.82
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN

	# Atmospheric Cyber Fog
	env.fog_enabled = true
	env.fog_light_color = Color(0.035, 0.10, 0.22)
	env.fog_light_energy = 0.85
	env.fog_density = 0.014
	env.fog_sky_affect = 0.35

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	root.add_child(world_env)


static func _setup_lighting(root: Node3D) -> void:
	var dir_light := DirectionalLight3D.new()
	dir_light.light_color = Color(0.68, 0.86, 1.0)
	dir_light.light_energy = 0.95
	dir_light.shadow_enabled = false
	dir_light.rotation_degrees = Vector3(-52.0, 34.0, 0.0)
	root.add_child(dir_light)

	# Four atmospheric corner neon OmniLights for specular highlights
	var corner_colors: Array[Color] = [
		Color(0.0, 0.92, 1.0),
		Color(1.0, 0.14, 0.62),
		Color(0.0, 0.92, 1.0),
		Color(1.0, 0.14, 0.62),
	]
	var signs: Array[Vector2] = [
		Vector2(-1.0, -1.0),
		Vector2(1.0, -1.0),
		Vector2(1.0, 1.0),
		Vector2(-1.0, 1.0),
	]
	for i in range(4):
		var omni := OmniLight3D.new()
		omni.light_color = corner_colors[i]
		omni.light_energy = 2.4
		omni.omni_range = 24.0
		omni.omni_attenuation = 1.25
		omni.position = Vector3(signs[i].x * (ARENA_HALF - 3.5), 4.8, signs[i].y * (ARENA_HALF - 3.5))
		root.add_child(omni)


static func _create_procedural_grid_texture() -> ImageTexture:
	var tex_size: int = 256
	var img := Image.create_empty(tex_size, tex_size, false, Image.FORMAT_RGBA8)
	var bg := Color(0.022, 0.028, 0.052, 1.0)
	var sub_line := Color(0.035, 0.16, 0.26, 1.0)
	var main_glow := Color(0.0, 0.45, 0.65, 1.0)
	var main_core := Color(0.15, 0.95, 1.0, 1.0)
	var node_dot := Color(1.0, 0.25, 0.72, 1.0)

	img.fill(bg)

	# Sub-grid lines every 64 px
	for step_pos in [64, 128, 192]:
		for i in range(tex_size):
			img.set_pixel(step_pos, i, sub_line)
			img.set_pixel(i, step_pos, sub_line)

	# Soft outer halo around main border lines
	for band in [2, 3, 252, 253]:
		for i in range(tex_size):
			img.set_pixel(band, i, main_glow)
			img.set_pixel(i, band, main_glow)

	# Crisp bright neon cyan primary grid lines
	for edge in [0, 1, 254, 255]:
		for i in range(tex_size):
			img.set_pixel(edge, i, main_core)
			img.set_pixel(i, edge, main_core)

	# Glowing magenta corner intersection nodes
	for cx in [0, 1, 2, 3, 252, 253, 254, 255]:
		for cy in [0, 1, 2, 3, 252, 253, 254, 255]:
			img.set_pixel(cx, cy, node_dot)

	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _build_floor(root: Node3D) -> void:
	var grid_tex: ImageTexture = _create_procedural_grid_texture()

	var floor_body := StaticBody3D.new()
	floor_body.name = "CyberFloor"
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(ARENA_HALF * 2.0 + 4.0, 1.0, ARENA_HALF * 2.0 + 4.0)
	col.shape = shape
	col.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(col)

	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(ARENA_HALF * 2.0 + 2.0, 0.2, ARENA_HALF * 2.0 + 2.0)

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = grid_tex
	mat.metallic = 0.55
	mat.roughness = 0.26
	mat.emission_enabled = true
	mat.emission_texture = grid_tex
	mat.emission_energy_multiplier = 1.45
	mat.uv1_scale = Vector3(26.0, 26.0, 1.0)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	box.material = mat

	mesh_inst.mesh = box
	mesh_inst.position = Vector3(0.0, -0.1, 0.0)
	floor_body.add_child(mesh_inst)
	root.add_child(floor_body)


static func _make_monolith_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.045, 0.055, 0.09)
	m.metallic = 0.68
	m.roughness = 0.28
	return m


static func _make_neon_mat(col: Color, energy: float = 3.4) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	m.roughness = 0.15
	return m


static func _build_perimeter_walls(root: Node3D) -> void:
	var wall_mat: StandardMaterial3D = _make_monolith_mat()
	var cyan_mat: StandardMaterial3D = _make_neon_mat(Color(0.0, 0.92, 1.0), 3.4)
	var magenta_mat: StandardMaterial3D = _make_neon_mat(Color(1.0, 0.14, 0.62), 3.4)

	var wall_len: float = ARENA_HALF * 2.0 + 2.0
	var wall_h: float = 6.5
	var wall_thick: float = 1.4

	var configs: Array[Dictionary] = [
		{"pos": Vector3(0.0, wall_h * 0.5, -ARENA_HALF), "size": Vector3(wall_len, wall_h, wall_thick), "rot_y": 0.0},
		{"pos": Vector3(0.0, wall_h * 0.5, ARENA_HALF), "size": Vector3(wall_len, wall_h, wall_thick), "rot_y": PI},
		{"pos": Vector3(-ARENA_HALF, wall_h * 0.5, 0.0), "size": Vector3(wall_len, wall_h, wall_thick), "rot_y": -PI * 0.5},
		{"pos": Vector3(ARENA_HALF, wall_h * 0.5, 0.0), "size": Vector3(wall_len, wall_h, wall_thick), "rot_y": PI * 0.5},
	]

	for cfg in configs:
		var wall := StaticBody3D.new()
		wall.collision_layer = 1
		wall.collision_mask = 0
		wall.position = cfg["pos"]
		wall.rotation.y = cfg["rot_y"]

		var col := CollisionShape3D.new()
		var bshape := BoxShape3D.new()
		bshape.size = cfg["size"]
		col.shape = bshape
		wall.add_child(col)

		var mi := MeshInstance3D.new()
		var bmesh := BoxMesh.new()
		bmesh.size = cfg["size"]
		bmesh.material = wall_mat
		mi.mesh = bmesh
		wall.add_child(mi)

		# Lower cyan + upper magenta horizontal neon strips along inner wall face
		for strip_info in [
			{"y": -wall_h * 0.34, "mat": cyan_mat, "h": 0.14},
			{"y": 0.15, "mat": magenta_mat, "h": 0.11},
			{"y": wall_h * 0.36, "mat": cyan_mat, "h": 0.16},
		]:
			var strip := MeshInstance3D.new()
			var smesh := BoxMesh.new()
			smesh.size = Vector3(wall_len - 1.5, strip_info["h"], 0.12)
			smesh.material = strip_info["mat"]
			strip.mesh = smesh
			strip.position = Vector3(0.0, strip_info["y"], wall_thick * 0.5 + 0.04)
			wall.add_child(strip)

		# Vertical neon ribs along the wall
		for rib_idx in range(-4, 5):
			var rib := MeshInstance3D.new()
			var rmesh := BoxMesh.new()
			rmesh.size = Vector3(0.22, wall_h - 0.6, 0.24)
			rmesh.material = cyan_mat if (absi(rib_idx) % 2 == 0) else magenta_mat
			rib.mesh = rmesh
			rib.position = Vector3(float(rib_idx) * 5.2, 0.0, wall_thick * 0.5 + 0.05)
			wall.add_child(rib)

		root.add_child(wall)

	# Four towering corner cyber pylons + overhead sky-arches
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_add_monolith_block(
				root,
				Vector3(sx * (ARENA_HALF - 1.2), 4.5, sz * (ARENA_HALF - 1.2)),
				Vector3(3.2, 9.0, 3.2),
				wall_mat,
				magenta_mat,
				cyan_mat
			)

	# Overhead neon portal beams high above the arena for strong cyber silhouette
	for z_beam in [-12.0, 0.0, 12.0]:
		var arch := MeshInstance3D.new()
		var amesh := BoxMesh.new()
		amesh.size = Vector3(ARENA_HALF * 2.0, 0.32, 0.42)
		amesh.material = cyan_mat if z_beam != 0.0 else magenta_mat
		arch.mesh = amesh
		arch.position = Vector3(0.0, 9.2, z_beam)
		root.add_child(arch)


static func _build_cover_monoliths(root: Node3D) -> void:
	var base_mat: StandardMaterial3D = _make_monolith_mat()
	var cyan_mat: StandardMaterial3D = _make_neon_mat(Color(0.0, 0.95, 1.0), 3.6)
	var magenta_mat: StandardMaterial3D = _make_neon_mat(Color(1.0, 0.16, 0.64), 3.6)
	var amber_mat: StandardMaterial3D = _make_neon_mat(Color(1.0, 0.65, 0.08), 3.2)

	# Tactical cover blocks leaving center spawn (0, 0, 0) open with clear lanes
	var blocks: Array[Dictionary] = [
		{"pos": Vector3(-8.5, 1.6, -8.5), "size": Vector3(3.4, 3.2, 1.4), "accent": cyan_mat},
		{"pos": Vector3(-9.5, 1.6, -6.8), "size": Vector3(1.4, 3.2, 3.2), "accent": cyan_mat},
		{"pos": Vector3(8.5, 1.6, -8.5), "size": Vector3(3.4, 3.2, 1.4), "accent": magenta_mat},
		{"pos": Vector3(9.5, 1.6, -6.8), "size": Vector3(1.4, 3.2, 3.2), "accent": magenta_mat},
		{"pos": Vector3(-8.5, 1.6, 8.5), "size": Vector3(3.4, 3.2, 1.4), "accent": magenta_mat},
		{"pos": Vector3(-9.5, 1.6, 6.8), "size": Vector3(1.4, 3.2, 3.2), "accent": magenta_mat},
		{"pos": Vector3(8.5, 1.6, 8.5), "size": Vector3(3.4, 3.2, 1.4), "accent": cyan_mat},
		{"pos": Vector3(9.5, 1.6, 6.8), "size": Vector3(1.4, 3.2, 3.2), "accent": cyan_mat},
		# Mid-lane low tactical barriers and tall neon obelisks
		{"pos": Vector3(0.0, 1.15, -13.5), "size": Vector3(5.2, 2.3, 1.3), "accent": amber_mat},
		{"pos": Vector3(0.0, 1.15, 13.5), "size": Vector3(5.2, 2.3, 1.3), "accent": amber_mat},
		{"pos": Vector3(-14.5, 2.4, 0.0), "size": Vector3(2.2, 4.8, 2.2), "accent": cyan_mat},
		{"pos": Vector3(14.5, 2.4, 0.0), "size": Vector3(2.2, 4.8, 2.2), "accent": magenta_mat},
	]

	for blk in blocks:
		_add_monolith_block(root, blk["pos"], blk["size"], base_mat, blk["accent"], cyan_mat)


static func _add_monolith_block(
	root: Node3D,
	pos: Vector3,
	sz: Vector3,
	body_mat: StandardMaterial3D,
	primary_neon: StandardMaterial3D,
	secondary_neon: StandardMaterial3D
) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	sb.position = pos

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = sz
	col.shape = shape
	sb.add_child(col)

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = body_mat
	mi.mesh = bm
	sb.add_child(mi)

	# Glowing horizontal neon wrap bands (top & lower trim)
	for band_y in [sz.y * 0.36, -sz.y * 0.32]:
		var band := MeshInstance3D.new()
		var band_mesh := BoxMesh.new()
		band_mesh.size = Vector3(sz.x + 0.08, 0.11, sz.z + 0.08)
		band_mesh.material = primary_neon if band_y > 0.0 else secondary_neon
		band.mesh = band_mesh
		band.position = Vector3(0.0, band_y, 0.0)
		sb.add_child(band)

	# Vertical corner neon edge strips
	for cx in [-1.0, 1.0]:
		for cz in [-1.0, 1.0]:
			var edge := MeshInstance3D.new()
			var em := BoxMesh.new()
			em.size = Vector3(0.09, sz.y + 0.04, 0.09)
			em.material = primary_neon
			edge.mesh = em
			edge.position = Vector3(cx * sz.x * 0.5, 0.0, cz * sz.z * 0.5)
			sb.add_child(edge)

	root.add_child(sb)
