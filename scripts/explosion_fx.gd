class_name ExplosionFx
extends Node3D

var accent_color: Color = Color(1.0, 0.16, 0.45)
var _ring_mesh: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _elapsed: float = 0.0
const DURATION: float = 0.85


func _ready() -> void:
	# 1. Primary glowing 3D cyber-cube shards
	var shards := CPUParticles3D.new()
	shards.emitting = false
	shards.one_shot = true
	shards.amount = 26
	shards.lifetime = 0.72
	shards.explosiveness = 0.95
	shards.local_coords = false

	var shard_mat := StandardMaterial3D.new()
	shard_mat.albedo_color = accent_color
	shard_mat.emission_enabled = true
	shard_mat.emission = accent_color
	shard_mat.emission_energy_multiplier = 4.0
	shard_mat.roughness = 0.2

	var box := BoxMesh.new()
	box.size = Vector3(0.16, 0.16, 0.16)
	box.material = shard_mat
	shards.mesh = box

	shards.direction = Vector3(0.0, 1.0, 0.0)
	shards.spread = 180.0
	shards.initial_velocity_min = 5.5
	shards.initial_velocity_max = 13.5
	shards.gravity = Vector3(0.0, -18.0, 0.0)
	shards.damping_min = 2.0
	shards.damping_max = 4.5
	shards.angular_velocity_min = -360.0
	shards.angular_velocity_max = 360.0
	shards.scale_amount_min = 0.55
	shards.scale_amount_max = 1.4

	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(0.7, 0.7))
	curve.add_point(Vector2(1.0, 0.0))
	shards.scale_amount_curve = curve
	add_child(shards)
	shards.emitting = true

	# 2. Secondary cyan core sparks
	var sparks := CPUParticles3D.new()
	sparks.emitting = false
	sparks.one_shot = true
	sparks.amount = 14
	sparks.lifetime = 0.48
	sparks.explosiveness = 0.96
	sparks.local_coords = false

	var spark_mat := StandardMaterial3D.new()
	spark_mat.albedo_color = Color(0.0, 0.95, 1.0)
	spark_mat.emission_enabled = true
	spark_mat.emission = Color(0.0, 0.95, 1.0)
	spark_mat.emission_energy_multiplier = 4.5

	var spark_box := BoxMesh.new()
	spark_box.size = Vector3(0.09, 0.09, 0.24)
	spark_box.material = spark_mat
	sparks.mesh = spark_box

	sparks.spread = 180.0
	sparks.initial_velocity_min = 8.0
	sparks.initial_velocity_max = 16.0
	sparks.gravity = Vector3(0.0, -9.0, 0.0)
	sparks.scale_amount_curve = curve
	add_child(sparks)
	sparks.emitting = true

	# 3. Expanding neon shockwave ring
	_ring_mesh = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.42
	torus.outer_radius = 0.52
	torus.rings = 20
	torus.ring_segments = 12
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.albedo_color = Color(accent_color.r, accent_color.g, accent_color.b, 0.85)
	_ring_mat.emission_enabled = true
	_ring_mat.emission = accent_color
	_ring_mat.emission_energy_multiplier = 3.8
	_ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	torus.material = _ring_mat
	_ring_mesh.mesh = torus
	add_child(_ring_mesh)


func _process(delta: float) -> void:
	_elapsed += delta
	var t: float = clampf(_elapsed / DURATION, 0.0, 1.0)
	if _ring_mesh != null:
		var s: float = lerpf(0.35, 3.8, pow(t, 0.45))
		_ring_mesh.scale = Vector3(s, 1.0, s)
		_ring_mat.albedo_color.a = clampf((1.0 - t * 1.45) * 0.85, 0.0, 1.0)
	if _elapsed >= DURATION:
		queue_free()
