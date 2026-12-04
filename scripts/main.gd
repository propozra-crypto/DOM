extends Node3D

const ArenaBuilderScript = preload("res://scripts/arena_builder.gd")
const SfxSynthScript = preload("res://scripts/sfx_synth.gd")
const PlayerScript = preload("res://scripts/player.gd")
const HudScript = preload("res://scripts/hud.gd")
const DroneScript = preload("res://scripts/drone.gd")
const ExplosionFxScript = preload("res://scripts/explosion_fx.gd")

const SPAWN_PADS: Array[Vector3] = [
	Vector3(-19.5, 0.0, -19.5),
	Vector3(19.5, 0.0, -19.5),
	Vector3(19.5, 0.0, 19.5),
	Vector3(-19.5, 0.0, 19.5),
	Vector3(0.0, 0.0, -20.5),
	Vector3(0.0, 0.0, 20.5),
	Vector3(-20.5, 0.0, 0.0),
	Vector3(20.5, 0.0, 0.0),
	Vector3(-19.5, 0.0, -9.5),
	Vector3(19.5, 0.0, -9.5),
	Vector3(-19.5, 0.0, 9.5),
	Vector3(19.5, 0.0, 9.5),
]

var _arena_root: Node3D
var _enemies_root: Node3D
var _projectiles_root: Node3D
var _fx_root: Node3D

var _player
var _hud
var _sfx

var _current_wave: int = 1
var _score: int = 0
var _drones_to_spawn: int = 0
var _drones_alive: int = 0
var _spawn_timer: float = 0.0
var _wave_break_timer: float = 0.0
var _waiting_next_wave: bool = false


func _ready() -> void:
	randomize()

	_arena_root = Node3D.new()
	_arena_root.name = "Arena"
	add_child(_arena_root)
	ArenaBuilderScript.build_arena(_arena_root)

	_enemies_root = Node3D.new()
	_enemies_root.name = "Enemies"
	add_child(_enemies_root)

	_projectiles_root = Node3D.new()
	_projectiles_root.name = "Projectiles"
	add_child(_projectiles_root)

	_fx_root = Node3D.new()
	_fx_root.name = "Effects"
	add_child(_fx_root)

	_sfx = SfxSynthScript.new()
	_sfx.name = "SfxSynth"
	add_child(_sfx)

	_player = PlayerScript.new()
	_player.name = "CyberPlayer"
	_player.projectile_parent = _projectiles_root
	add_child(_player)

	_hud = HudScript.new()
	_hud.name = "CyberHud"
	add_child(_hud)

	# Wire player <-> HUD <-> SFX signals
	_hud.joystick_changed.connect(func(v: Vector2) -> void: _player.move_input = v)
	_hud.look_dragged.connect(func(rel: Vector2) -> void: _player.apply_look_delta(rel))
	_hud.dash_requested.connect(func() -> void: _player.trigger_dash())
	_hud.restart_requested.connect(_start_new_game)

	_player.hp_changed.connect(_hud.update_hp)
	_player.target_locked_changed.connect(_hud.set_target_locked)
	_player.shot_fired.connect(_sfx.play_laser)
	_player.dash_started.connect(func() -> void:
		_sfx.play_dash()
		_hud.flash_dash()
	)
	_player.player_damaged.connect(func() -> void:
		_sfx.play_hurt()
		_hud.flash_damage()
	)
	_player.player_died.connect(func() -> void:
		_hud.show_game_over(_current_wave, _score)
	)

	_start_new_game()


func _start_new_game() -> void:
	for child in _enemies_root.get_children():
		child.queue_free()
	for child in _projectiles_root.get_children():
		child.queue_free()
	for child in _fx_root.get_children():
		child.queue_free()

	_current_wave = 1
	_score = 0
	_drones_to_spawn = 0
	_drones_alive = 0
	_waiting_next_wave = false

	_hud.hide_game_over()
	_player.reset_player()
	_begin_wave(_current_wave)


func _begin_wave(wave_num: int) -> void:
	_current_wave = wave_num
	_drones_to_spawn = 3 + wave_num * 2
	_drones_alive = _drones_to_spawn
	_spawn_timer = 0.25
	_waiting_next_wave = false

	_sfx.play_wave()
	_hud.update_wave_and_score(_current_wave, _drones_alive, _score)
	_hud.show_wave_banner("ВОЛНА %d  —  КИБЕР-АТАКА (%d ДРОНОВ)" % [_current_wave, _drones_to_spawn], 2.3)


func _process(delta: float) -> void:
	_hud.update_dash_cooldown(_player.get_dash_cooldown_ratio())

	if _player.is_dead:
		return

	if _drones_to_spawn > 0:
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			_spawn_timer = maxf(0.28, 0.58 - float(_current_wave) * 0.03)
			_spawn_one_drone()

	elif _waiting_next_wave:
		_wave_break_timer -= delta
		if _wave_break_timer <= 0.0:
			_waiting_next_wave = false
			if _player.hp < PlayerScript.MAX_HP:
				_player.hp = minf(PlayerScript.MAX_HP, _player.hp + 18.0)
				_hud.update_hp(_player.hp, PlayerScript.MAX_HP)
			_begin_wave(_current_wave + 1)


func _spawn_one_drone() -> void:
	_drones_to_spawn -= 1

	# Pick a perimeter spawn pad far from the player
	var valid_pads: Array[Vector3] = []
	for pad in SPAWN_PADS:
		if pad.distance_to(_player.global_position) >= 11.5:
			valid_pads.append(pad)
	var chosen_pos: Vector3 = SPAWN_PADS[randi() % SPAWN_PADS.size()]
	if not valid_pads.is_empty():
		chosen_pos = valid_pads[randi() % valid_pads.size()]
	chosen_pos += Vector3(randf_range(-1.2, 1.2), 0.0, randf_range(-1.2, 1.2))

	var is_elite: bool = (_current_wave >= 2) and (_drones_to_spawn % 4 == 0)
	var drone := DroneScript.new()
	drone.setup(_player, _current_wave, is_elite)
	drone.position = chosen_pos
	drone.hit_confirmed.connect(func() -> void:
		_sfx.play_hit()
		_hud.show_hitmarker()
	)
	drone.died.connect(_on_drone_died)
	_enemies_root.add_child(drone)


func _on_drone_died(world_pos: Vector3, pts: int, fx_color: Color) -> void:
	_score += pts
	_drones_alive = maxi(0, _drones_alive - 1)
	_hud.update_wave_and_score(_current_wave, _drones_alive, _score)
	_sfx.play_explosion()

	var fx := ExplosionFxScript.new()
	fx.accent_color = fx_color
	fx.position = world_pos
	_fx_root.add_child(fx)

	if _drones_alive == 0 and _drones_to_spawn == 0 and not _player.is_dead:
		_waiting_next_wave = true
		_wave_break_timer = 1.75
		_hud.show_wave_banner("ВОЛНА %d ЗАЧИЩЕНА!  +18 БРОНЯ" % _current_wave, 1.65)
