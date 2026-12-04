class_name CyberPlayer
extends CharacterBody3D

const DroneScript = preload("res://scripts/drone.gd")
const ProjectileScript = preload("res://scripts/projectile.gd")

signal hp_changed(current_hp: float, max_hp: float)
signal player_died
signal target_locked_changed(locked: bool)
signal shot_fired
signal dash_started
signal player_damaged

const MAX_HP: float = 100.0
const MOVE_SPEED: float = 8.6
const ACCEL: float = 16.0
const GRAVITY: float = 24.0

const DASH_SPEED: float = 25.0
const DASH_DURATION: float = 0.18
const DASH_COOLDOWN: float = 1.35

const FIRE_INTERVAL: float = 0.145
const AIM_RANGE: float = 55.0
const BASE_FOV: float = 76.0
const DASH_FOV: float = 88.0

var hp: float = MAX_HP
var is_dead: bool = false
var move_input: Vector2 = Vector2.ZERO # X = strafe, Y = forward/back (-1 forward, +1 back)
var projectile_parent: Node3D

var _camera: Camera3D
var _blaster_pivot: Node3D
var _blaster_mesh_root: Node3D
var _muzzle_marker: Marker3D
var _muzzle_flash: MeshInstance3D
var _muzzle_light: OmniLight3D

var _pitch: float = 0.0
var _bob_time: float = 0.0
var _recoil_offset: float = 0.0
var _recoil_pitch: float = 0.0
var _sway_vec: Vector2 = Vector2.ZERO
var _muzzle_flash_timer: float = 0.0

var _fire_cd: float = 0.0
var _dash_time_left: float = 0.0
var _dash_cd_left: float = 0.0
var _dash_dir: Vector3 = Vector3.FORWARD
var _knockback: Vector3 = Vector3.ZERO
var _locked_state: bool = false


func _ready() -> void:
	collision_layer = 2 # Player
	collision_mask = 1 | 4 # World + Enemies

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45
	cap.height = 1.8
	col.shape = cap
	col.position = Vector3(0.0, 0.9, 0.0)
	add_child(col)

	_camera = Camera3D.new()
	_camera.position = Vector3(0.0, 1.66, 0.0)
	_camera.fov = BASE_FOV
	_camera.near = 0.06
	_camera.far = 120.0
	_camera.current = true
	add_child(_camera)

	_build_blaster()


func reset_player() -> void:
	is_dead = false
	hp = MAX_HP
	global_position = Vector3(0.0, 0.05, 0.0)
	rotation = Vector3.ZERO
	_pitch = 0.0
	if _camera != null:
		_camera.rotation = Vector3.ZERO
		_camera.fov = BASE_FOV
	velocity = Vector3.ZERO
	_knockback = Vector3.ZERO
	_dash_time_left = 0.0
	_dash_cd_left = 0.0
	_fire_cd = 0.0
	_set_locked(false)
	hp_changed.emit(hp, MAX_HP)


func apply_look_delta(relative: Vector2, sensitivity: float = 0.0038) -> void:
	if is_dead:
		return
	rotate_y(-relative.x * sensitivity)
	_pitch = clampf(_pitch - relative.y * sensitivity, deg_to_rad(-76.0), deg_to_rad(76.0))
	if _camera != null:
		_camera.rotation.x = _pitch
	_sway_vec.x = clampf(_sway_vec.x - relative.x * 0.00045, -0.035, 0.035)
	_sway_vec.y = clampf(_sway_vec.y + relative.y * 0.00045, -0.035, 0.035)


func trigger_dash() -> bool:
	if is_dead or _dash_cd_left > 0.0 or _dash_time_left > 0.0:
		return false
	var input_vec: Vector2 = _get_combined_move_input()
	var wish_dir: Vector3 = (global_transform.basis * Vector3(input_vec.x, 0.0, input_vec.y))
	wish_dir.y = 0.0
	if wish_dir.length_squared() > 0.01:
		_dash_dir = wish_dir.normalized()
	else:
		_dash_dir = (-global_transform.basis.z)
		_dash_dir.y = 0.0
		_dash_dir = _dash_dir.normalized()

	_dash_time_left = DASH_DURATION
	_dash_cd_left = DASH_COOLDOWN
	dash_started.emit()
	return true


func get_dash_cooldown_ratio() -> float:
	if _dash_cd_left <= 0.0:
		return 0.0
	return clampf(_dash_cd_left / DASH_COOLDOWN, 0.0, 1.0)


func receive_enemy_hit(dmg: float, push_dir: Vector3) -> void:
	if is_dead or _dash_time_left > 0.0:
		return
	hp = maxf(0.0, hp - dmg)
	_knockback = Vector3(push_dir.x, 0.0, push_dir.z) * 7.5
	hp_changed.emit(hp, MAX_HP)
	player_damaged.emit()
	if hp <= 0.0:
		is_dead = true
		_set_locked(false)
		player_died.emit()


func _build_blaster() -> void:
	_blaster_pivot = Node3D.new()
	_blaster_pivot.position = Vector3(0.28, -0.24, -0.44)
	_camera.add_child(_blaster_pivot)

	_blaster_mesh_root = Node3D.new()
	_blaster_pivot.add_child(_blaster_mesh_root)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.075, 0.09, 0.14)
	body_mat.metallic = 0.82
	body_mat.roughness = 0.22

	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.03, 0.035, 0.06)
	dark_mat.metallic = 0.65
	dark_mat.roughness = 0.36

	var cyan_mat := StandardMaterial3D.new()
	cyan_mat.albedo_color = Color(0.1, 0.96, 1.0)
	cyan_mat.emission_enabled = true
	cyan_mat.emission = Color(0.0, 0.92, 1.0)
	cyan_mat.emission_energy_multiplier = 3.8

	var magenta_mat := StandardMaterial3D.new()
	magenta_mat.albedo_color = Color(1.0, 0.16, 0.66)
	magenta_mat.emission_enabled = true
	magenta_mat.emission = Color(1.0, 0.16, 0.66)
	magenta_mat.emission_energy_multiplier = 3.4

	# Main receiver body
	var receiver := MeshInstance3D.new()
	var rec_box := BoxMesh.new()
	rec_box.size = Vector3(0.11, 0.13, 0.42)
	rec_box.material = body_mat
	receiver.mesh = rec_box
	_blaster_mesh_root.add_child(receiver)

	# Angled pistol grip
	var grip := MeshInstance3D.new()
	var grip_box := BoxMesh.new()
	grip_box.size = Vector3(0.08, 0.17, 0.095)
	grip_box.material = dark_mat
	grip.mesh = grip_box
	grip.position = Vector3(0.0, -0.11, 0.10)
	grip.rotation.x = 0.26
	_blaster_mesh_root.add_child(grip)

	# Upper twin rail shroud
	for rx in [-0.038, 0.038]:
		var rail := MeshInstance3D.new()
		var rbox := BoxMesh.new()
		rbox.size = Vector3(0.024, 0.036, 0.48)
		rbox.material = dark_mat
		rail.mesh = rbox
		rail.position = Vector3(rx, 0.068, -0.06)
		_blaster_mesh_root.add_child(rail)

	# Glowing plasma core cylinder inside the rails
	var core := MeshInstance3D.new()
	var core_cyl := CylinderMesh.new()
	core_cyl.top_radius = 0.028
	core_cyl.bottom_radius = 0.028
	core_cyl.height = 0.36
	core_cyl.radial_segments = 12
	core_cyl.material = cyan_mat
	core.mesh = core_cyl
	core.rotation.x = PI * 0.5
	core.position = Vector3(0.0, 0.055, -0.06)
	_blaster_mesh_root.add_child(core)

	# Side neon energy strips
	for sx in [-0.058, 0.058]:
		var side_strip := MeshInstance3D.new()
		var sbox := BoxMesh.new()
		sbox.size = Vector3(0.008, 0.022, 0.34)
		sbox.material = cyan_mat
		side_strip.mesh = sbox
		side_strip.position = Vector3(sx, 0.01, -0.03)
		_blaster_mesh_root.add_child(side_strip)

	# Holographic rear sight fin
	var sight := MeshInstance3D.new()
	var sight_box := BoxMesh.new()
	sight_box.size = Vector3(0.075, 0.042, 0.014)
	sight_box.material = magenta_mat
	sight.mesh = sight_box
	sight.position = Vector3(0.0, 0.098, 0.11)
	_blaster_mesh_root.add_child(sight)

	# Forward barrel nozzle + glowing muzzle ring
	var barrel := MeshInstance3D.new()
	var bar_cyl := CylinderMesh.new()
	bar_cyl.top_radius = 0.034
	bar_cyl.bottom_radius = 0.040
	bar_cyl.height = 0.18
	bar_cyl.radial_segments = 12
	bar_cyl.material = body_mat
	barrel.mesh = bar_cyl
	barrel.rotation.x = PI * 0.5
	barrel.position = Vector3(0.0, 0.025, -0.29)
	_blaster_mesh_root.add_child(barrel)

	var muzzle_ring := MeshInstance3D.new()
	var m_torus := TorusMesh.new()
	m_torus.inner_radius = 0.028
	m_torus.outer_radius = 0.045
	m_torus.rings = 12
	m_torus.ring_segments = 8
	m_torus.material = cyan_mat
	muzzle_ring.mesh = m_torus
	muzzle_ring.rotation.x = PI * 0.5
	muzzle_ring.position = Vector3(0.0, 0.025, -0.38)
	_blaster_mesh_root.add_child(muzzle_ring)

	_muzzle_marker = Marker3D.new()
	_muzzle_marker.position = Vector3(0.0, 0.025, -0.44)
	_blaster_mesh_root.add_child(_muzzle_marker)

	# Muzzle flash sphere & light
	_muzzle_flash = MeshInstance3D.new()
	var mf_sph := SphereMesh.new()
	mf_sph.radius = 0.09
	mf_sph.height = 0.18
	var mf_mat := StandardMaterial3D.new()
	mf_mat.albedo_color = Color(0.65, 1.0, 1.0)
	mf_mat.emission_enabled = true
	mf_mat.emission = Color(0.1, 0.96, 1.0)
	mf_mat.emission_energy_multiplier = 5.5
	mf_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mf_sph.material = mf_mat
	_muzzle_flash.mesh = mf_sph
	_muzzle_flash.position = Vector3(0.0, 0.025, -0.43)
	_muzzle_flash.visible = false
	_blaster_mesh_root.add_child(_muzzle_flash)

	_muzzle_light = OmniLight3D.new()
	_muzzle_light.light_color = Color(0.0, 0.95, 1.0)
	_muzzle_light.light_energy = 0.0
	_muzzle_light.omni_range = 5.5
	_muzzle_light.position = Vector3(0.0, 0.04, -0.45)
	_blaster_mesh_root.add_child(_muzzle_light)


func _get_combined_move_input() -> Vector2:
	var kb := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		kb.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		kb.x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		kb.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		kb.y += 1.0
	var combined: Vector2 = move_input + kb
	if combined.length() > 1.0:
		combined = combined.normalized()
	return combined


func _physics_process(delta: float) -> void:
	if _dash_cd_left > 0.0:
		_dash_cd_left = maxf(0.0, _dash_cd_left - delta)
	if _fire_cd > 0.0:
		_fire_cd = maxf(0.0, _fire_cd - delta)
	if _muzzle_flash_timer > 0.0:
		_muzzle_flash_timer -= delta
		if _muzzle_flash_timer <= 0.0:
			_muzzle_flash.visible = false
			_muzzle_light.light_energy = 0.0

	if is_dead:
		return

	if Input.is_physical_key_pressed(KEY_SHIFT) or Input.is_physical_key_pressed(KEY_SPACE):
		trigger_dash()

	# Movement & Dash physics
	if _dash_time_left > 0.0:
		_dash_time_left -= delta
		velocity.x = _dash_dir.x * DASH_SPEED
		velocity.z = _dash_dir.z * DASH_SPEED
		_camera.fov = lerpf(_camera.fov, DASH_FOV, minf(1.0, delta * 18.0))
	else:
		_camera.fov = lerpf(_camera.fov, BASE_FOV, minf(1.0, delta * 12.0))
		var inp: Vector2 = _get_combined_move_input()
		var wish: Vector3 = (global_transform.basis * Vector3(inp.x, 0.0, inp.y))
		wish.y = 0.0
		if wish.length() > 1.0:
			wish = wish.normalized()
		var target_vel: Vector3 = wish * MOVE_SPEED + _knockback
		velocity.x = lerpf(velocity.x, target_vel.x, minf(1.0, ACCEL * delta))
		velocity.z = lerpf(velocity.z, target_vel.z, minf(1.0, ACCEL * delta))

	_knockback = _knockback.move_toward(Vector3.ZERO, 26.0 * delta)

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = -0.5

	move_and_slide()

	_update_blaster_animation(delta)
	_process_autofire()


func _update_blaster_animation(delta: float) -> void:
	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	var speed_ratio: float = clampf(horiz_speed / MOVE_SPEED, 0.0, 1.35)

	if speed_ratio > 0.05:
		_bob_time += delta * (8.5 + speed_ratio * 3.8)
	else:
		_bob_time += delta * 1.6

	var bob_x: float = sin(_bob_time) * 0.014 * speed_ratio
	var bob_y: float = -absf(cos(_bob_time)) * 0.016 * speed_ratio + sin(_bob_time * 0.5) * 0.003

	_recoil_offset = lerpf(_recoil_offset, 0.0, minf(1.0, delta * 18.0))
	_recoil_pitch = lerpf(_recoil_pitch, 0.0, minf(1.0, delta * 16.0))
	_sway_vec = _sway_vec.lerp(Vector2.ZERO, minf(1.0, delta * 10.0))

	_blaster_mesh_root.position = Vector3(
		bob_x + _sway_vec.x,
		bob_y + _sway_vec.y,
		_recoil_offset
	)
	_blaster_mesh_root.rotation = Vector3(
		_recoil_pitch,
		_sway_vec.x * 1.5,
		-bob_x * 1.8
	)


func _process_autofire() -> void:
	var space := get_world_3d().direct_space_state
	var cam_origin: Vector3 = _camera.global_position
	var cam_fwd: Vector3 = -_camera.global_transform.basis.z
	var cam_right: Vector3 = _camera.global_transform.basis.x
	var cam_up: Vector3 = _camera.global_transform.basis.y

	# Center ray + subtle 1.3-degree mobile aim-assist cross (never penetrates walls!)
	var offsets: Array[Vector2] = [
		Vector2.ZERO,
		Vector2(0.022, 0.0),
		Vector2(-0.022, 0.0),
		Vector2(0.0, 0.022),
		Vector2(0.0, -0.022),
	]

	var found_enemy: bool = false
	var aim_hit_point: Vector3 = cam_origin + cam_fwd * AIM_RANGE

	for off in offsets:
		var ray_dir: Vector3 = (cam_fwd + cam_right * off.x + cam_up * off.y).normalized()
		var query := PhysicsRayQueryParameters3D.create(cam_origin, cam_origin + ray_dir * AIM_RANGE, 1 | 4)
		query.collide_with_bodies = true
		query.collide_with_areas = false
		var hit: Dictionary = space.intersect_ray(query)
		if not hit.is_empty():
			var collider: Object = hit["collider"]
			if collider is DroneScript:
				found_enemy = true
				aim_hit_point = hit["position"]
				break

	_set_locked(found_enemy)

	if found_enemy and _fire_cd <= 0.0:
		_fire_cd = FIRE_INTERVAL
		_fire_projectile(aim_hit_point)


func _set_locked(val: bool) -> void:
	if _locked_state != val:
		_locked_state = val
		target_locked_changed.emit(_locked_state)


func _fire_projectile(target_pos: Vector3) -> void:
	if projectile_parent == null:
		return
	var muzzle_pos: Vector3 = _muzzle_marker.global_position
	var shoot_dir: Vector3 = (target_pos - muzzle_pos).normalized()
	if shoot_dir.length_squared() < 0.001:
		shoot_dir = -_camera.global_transform.basis.z

	var proj := ProjectileScript.new()
	projectile_parent.add_child(proj)
	proj.launch(muzzle_pos, shoot_dir)

	# Kick recoil + muzzle flash
	_recoil_offset = 0.088
	_recoil_pitch = 0.14
	_muzzle_flash.visible = true
	_muzzle_flash.scale = Vector3.ONE * randf_range(0.85, 1.3)
	_muzzle_light.light_energy = 2.6
	_muzzle_flash_timer = 0.045
	shot_fired.emit()
