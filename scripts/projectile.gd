class_name PlasmaProjectile
extends Area3D

const SPEED: float = 52.0
const MAX_LIFETIME: float = 1.6
const DAMAGE: float = 26.0

var velocity_vec: Vector3 = Vector3.FORWARD * SPEED
var _life: float = 0.0
var _hit_done: bool = false


func _ready() -> void:
	collision_layer = 8
	collision_mask = 1 | 4 # World (1) + Enemies (4)
	monitoring = true
	monitorable = false

	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.22
	col.shape = sph
	add_child(col)

	# Glowing plasma bolt mesh
	var bolt := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.065
	cap.height = 0.52
	cap.radial_segments = 10
	cap.rings = 4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.98, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.0, 0.92, 1.0)
	mat.emission_energy_multiplier = 4.6
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cap.material = mat
	bolt.mesh = cap
	bolt.rotation.x = PI * 0.5
	add_child(bolt)

	# Outer neon halo
	var halo := MeshInstance3D.new()
	var halo_sph := SphereMesh.new()
	halo_sph.radius = 0.13
	halo_sph.height = 0.26
	halo_sph.radial_segments = 10
	halo_sph.rings = 6
	var halo_mat := StandardMaterial3D.new()
	halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_mat.albedo_color = Color(0.0, 0.9, 1.0, 0.35)
	halo_mat.emission_enabled = true
	halo_mat.emission = Color(0.0, 0.85, 1.0)
	halo_mat.emission_energy_multiplier = 3.0
	halo_sph.material = halo_mat
	halo.mesh = halo_sph
	add_child(halo)

	body_entered.connect(_on_body_entered)


func launch(origin_pos: Vector3, dir: Vector3) -> void:
	global_position = origin_pos
	var norm_dir: Vector3 = dir.normalized()
	if norm_dir.length_squared() < 0.001:
		norm_dir = Vector3.FORWARD
	velocity_vec = norm_dir * SPEED
	if absf(norm_dir.dot(Vector3.UP)) < 0.98:
		look_at(origin_pos + norm_dir, Vector3.UP)


func _physics_process(delta: float) -> void:
	if _hit_done:
		return
	_life += delta
	if _life >= MAX_LIFETIME:
		queue_free()
		return

	var next_pos: Vector3 = global_position + velocity_vec * delta
	# Continuous ray sweep to prevent tunneling at high speed
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(global_position, next_pos, 1 | 4)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var hit: Dictionary = space.intersect_ray(query)
	if not hit.is_empty():
		global_position = hit["position"]
		_impact(hit["collider"])
		return

	global_position = next_pos


func _on_body_entered(body: Node3D) -> void:
	if _hit_done:
		return
	_impact(body)


func _impact(target: Object) -> void:
	if _hit_done:
		return
	_hit_done = true
	set_deferred("monitoring", false)
	if target != null and target.has_method("take_damage"):
		target.call("take_damage", DAMAGE, velocity_vec.normalized())
	_spawn_spark_hit()
	queue_free()


func _spawn_spark_hit() -> void:
	var parent_node := get_parent()
	if parent_node == null:
		return
	var spark_holder := Node3D.new()
	spark_holder.position = global_position
	parent_node.add_child(spark_holder)

	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.amount = 8
	p.lifetime = 0.24
	p.explosiveness = 0.95
	var m := BoxMesh.new()
	m.size = Vector3(0.06, 0.06, 0.06)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.2, 0.98, 1.0)
	sm.emission_enabled = true
	sm.emission = Color(0.0, 0.95, 1.0)
	sm.emission_energy_multiplier = 4.0
	m.material = sm
	p.mesh = m
	p.spread = 180.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 7.5
	p.gravity = Vector3(0.0, -10.0, 0.0)
	spark_holder.add_child(p)
	p.emitting = true

	var timer := spark_holder.get_tree().create_timer(0.32)
	timer.timeout.connect(spark_holder.queue_free)
