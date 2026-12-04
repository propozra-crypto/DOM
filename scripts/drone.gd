class_name CyberDrone
extends CharacterBody3D

signal died(world_pos: Vector3, score_points: int, fx_color: Color)
signal hit_confirmed

var target_player: Node3D
var max_hp: float = 65.0
var hp: float = 65.0
var move_speed: float = 4.8
var contact_damage: float = 14.0
var score_value: int = 100
var is_elite: bool = false

var _eye_color: Color = Color(1.0, 0.12, 0.26)
var _chassis_mat: StandardMaterial3D
var _eye_mat: StandardMaterial3D
var _visual_root: Node3D
var _halo_ring: MeshInstance3D

var _hover_phase: float = 0.0
var _flash_timer: float = 0.0
var _attack_cd: float = 0.0
var _knockback: Vector3 = Vector3.ZERO
var _dead: bool = false


func setup(player_ref: Node3D, wave_num: int, elite_flag: bool) -> void:
	target_player = player_ref
	is_elite = elite_flag
	if is_elite:
		max_hp = 120.0 + float(wave_num - 1) * 22.0
		move_speed = minf(5.6 + float(wave_num) * 0.28, 8.4)
		contact_damage = 20.0
		score_value = 250
		_eye_color = Color(1.0, 0.55, 0.05)
	else:
		max_hp = 52.0 + float(wave_num - 1) * 12.0
		move_speed = minf(4.4 + float(wave_num) * 0.30, 7.8)
		contact_damage = 12.0
		score_value = 100
		_eye_color = Color(1.0, 0.10, 0.32)
	hp = max_hp


func _ready() -> void:
	collision_layer = 4 # Enemies layer
	collision_mask = 1 | 2 | 4 # World + Player + Enemies
	_hover_phase = randf() * TAU

	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.78 if is_elite else 0.66
	col.shape = sph
	col.position = Vector3(0.0, 1.45, 0.0)
	add_child(col)

	_build_drone_mesh()


func _build_drone_mesh() -> void:
	_visual_root = Node3D.new()
	_visual_root.position = Vector3(0.0, 1.45, 0.0)
	if is_elite:
		_visual_root.scale = Vector3.ONE * 1.24
	add_child(_visual_root)

	_chassis_mat = StandardMaterial3D.new()
	_chassis_mat.albedo_color = Color(0.09, 0.11, 0.17)
	_chassis_mat.metallic = 0.78
	_chassis_mat.roughness = 0.24

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color(0.0, 0.85, 1.0) if not is_elite else Color(0.95, 0.15, 0.85)
	trim_mat.emission_enabled = true
	trim_mat.emission = trim_mat.albedo_color
	trim_mat.emission_energy_multiplier = 2.8

	_eye_mat = StandardMaterial3D.new()
	_eye_mat.albedo_color = _eye_color
	_eye_mat.emission_enabled = true
	_eye_mat.emission = _eye_color
	_eye_mat.emission_energy_multiplier = 5.0
	_eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# Armored spherical core
	var core := MeshInstance3D.new()
	var core_mesh := SphereMesh.new()
	core_mesh.radius = 0.46
	core_mesh.height = 0.84
	core_mesh.radial_segments = 16
	core_mesh.rings = 10
	core_mesh.material = _chassis_mat
	core.mesh = core_mesh
	_visual_root.add_child(core)

	# Armored brow visor hood
	var visor_frame := MeshInstance3D.new()
	var vf_mesh := BoxMesh.new()
	vf_mesh.size = Vector3(0.68, 0.24, 0.34)
	vf_mesh.material = _chassis_mat
	visor_frame.mesh = vf_mesh
	visor_frame.position = Vector3(0.0, 0.06, -0.32)
	_visual_root.add_child(visor_frame)

	# Glowing Cyber Eyes (twin intense neon eyes + central scanner slit!)
	for ex in [-0.17, 0.17]:
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = 0.095
		em.height = 0.15
		em.radial_segments = 10
		em.rings = 6
		em.material = _eye_mat
		eye.mesh = em
		eye.position = Vector3(ex, 0.06, -0.47)
		_visual_root.add_child(eye)

	var slit := MeshInstance3D.new()
	var slit_mesh := BoxMesh.new()
	slit_mesh.size = Vector3(0.48, 0.055, 0.06)
	slit_mesh.material = _eye_mat
	slit.mesh = slit_mesh
	slit.position = Vector3(0.0, 0.06, -0.49)
	_visual_root.add_child(slit)

	# Twin side hover-thruster pods
	for sx in [-1.0, 1.0]:
		var wing := MeshInstance3D.new()
		var wmesh := BoxMesh.new()
		wmesh.size = Vector3(0.24, 0.36, 0.56)
		wmesh.material = _chassis_mat
		wing.mesh = wmesh
		wing.position = Vector3(sx * 0.56, -0.02, 0.04)
		wing.rotation.z = sx * 0.25
		_visual_root.add_child(wing)

		var thruster_glow := MeshInstance3D.new()
		var tg_mesh := CylinderMesh.new()
		tg_mesh.top_radius = 0.09
		tg_mesh.bottom_radius = 0.12
		tg_mesh.height = 0.08
		tg_mesh.radial_segments = 10
		tg_mesh.material = trim_mat
		thruster_glow.mesh = tg_mesh
		thruster_glow.position = Vector3(sx * 0.58, -0.22, 0.04)
		_visual_root.add_child(thruster_glow)

	# Orbiting neon stabilizer ring
	_halo_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.58
	torus.outer_radius = 0.64
	torus.rings = 16
	torus.ring_segments = 8
	torus.material = trim_mat
	_halo_ring.mesh = torus
	_halo_ring.rotation.x = 0.28
	_visual_root.add_child(_halo_ring)


func _physics_process(delta: float) -> void:
	if _dead:
		return

	_hover_phase += delta * 4.2
	if _visual_root != null:
		_visual_root.position.y = 1.45 + sin(_hover_phase) * 0.14
	if _halo_ring != null:
		_halo_ring.rotation.y += delta * 2.6

	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0 and _chassis_mat != null:
			_chassis_mat.emission_enabled = false

	if _attack_cd > 0.0:
		_attack_cd -= delta

	_knockback = _knockback.move_toward(Vector3.ZERO, 24.0 * delta)

	if target_player == null or not is_instance_valid(target_player):
		return

	var to_player: Vector3 = target_player.global_position - global_position
	to_player.y = 0.0
	var dist: float = to_player.length()

	var move_dir := Vector3.ZERO
	if dist > 0.05:
		var forward_dir: Vector3 = to_player / dist
		# Smoothly face the player so glowing eyes stare directly at them
		var target_yaw: float = atan2(-forward_dir.x, -forward_dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, minf(1.0, delta * 8.5))

		move_dir = _compute_steered_dir(forward_dir)

	if dist > 1.35:
		velocity = move_dir * move_speed + _knockback
	else:
		velocity = _knockback
		if _attack_cd <= 0.0 and target_player.has_method("receive_enemy_hit"):
			_attack_cd = 0.85
			target_player.call("receive_enemy_hit", contact_damage, forward_or_zero(to_player))

	velocity.y = 0.0
	move_and_slide()
	global_position.y = 0.0


func forward_or_zero(v: Vector3) -> Vector3:
	if v.length_squared() < 0.001:
		return Vector3.FORWARD
	return v.normalized()


func _compute_steered_dir(desired: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var origin: Vector3 = global_position + Vector3(0.0, 1.2, 0.0)
	var probe_dist: float = 2.1

	var q_center := PhysicsRayQueryParameters3D.create(origin, origin + desired * probe_dist, 1)
	if space.intersect_ray(q_center).is_empty():
		return desired

	# Obstacle ahead: test left and right 48-degree feelers to glide around monoliths
	var left_dir: Vector3 = desired.rotated(Vector3.UP, 0.84)
	var right_dir: Vector3 = desired.rotated(Vector3.UP, -0.84)
	var q_left := PhysicsRayQueryParameters3D.create(origin, origin + left_dir * (probe_dist + 0.6), 1)
	var q_right := PhysicsRayQueryParameters3D.create(origin, origin + right_dir * (probe_dist + 0.6), 1)

	var hit_l: bool = not space.intersect_ray(q_left).is_empty()
	var hit_r: bool = not space.intersect_ray(q_right).is_empty()

	if not hit_l and hit_r:
		return left_dir
	if not hit_r and hit_l:
		return right_dir
	if not hit_l and not hit_r:
		return left_dir if (get_instance_id() % 2 == 0) else right_dir
	return desired.rotated(Vector3.UP, PI * 0.5)


func take_damage(amount: float, hit_dir: Vector3) -> void:
	if _dead:
		return
	hp -= amount
	_knockback = Vector3(hit_dir.x, 0.0, hit_dir.z) * 5.8
	if _chassis_mat != null:
		_chassis_mat.emission_enabled = true
		_chassis_mat.emission = Color(0.5, 0.95, 1.0)
		_chassis_mat.emission_energy_multiplier = 2.6
		_flash_timer = 0.08
	hit_confirmed.emit()

	if hp <= 0.0:
		_dead = true
		set_physics_process(false)
		died.emit(global_position + Vector3(0.0, 1.45, 0.0), score_value, _eye_color)
		queue_free()
