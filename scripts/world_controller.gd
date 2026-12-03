class_name WorldController
extends Node2D

@export var initial_room_id: StringName = &"room_test_a"
@export var transition_cooldown_sec: float = 0.22
@export var respawn_delay_sec: float = 0.6

@onready var _rooms_container: Node2D = $Rooms
@onready var _player: Player = $Player
@onready var _camera: RoomCamera = $RoomCamera
@onready var _debug_label: Label = $DebugCanvas/DebugLabel

var _rooms: Dictionary = {}
var _active_room: BaseRoom = null
var _transition_cooldown: float = 0.0
var _latest_hp: float = 100.0
var _latest_max_hp: float = 100.0
var _latest_stamina: float = 100.0
var _latest_max_stamina: float = 100.0


func _ready() -> void:
	_build_block1_sandbox_rooms()
	_register_rooms()

	_camera.follow_target = _player
	_camera.transition_finished.connect(_on_camera_transition_finished)
	GameState.player_died.connect(_on_player_died)
	GameState.player_health_changed.connect(_on_player_health_changed)
	GameState.player_stamina_changed.connect(_on_player_stamina_changed)
	TimeManager.rain_state_changed.connect(_on_rain_state_changed)

	var start_room: BaseRoom = _rooms.get(initial_room_id, null) as BaseRoom
	if start_room == null and not _rooms.is_empty():
		var first_key: Variant = _rooms.keys()[0]
		start_room = _rooms[first_key] as BaseRoom

	if start_room != null:
		_enter_room(start_room, start_room.get_spawn_position(&"default"), true)


func _process(delta: float) -> void:
	if _transition_cooldown > 0.0:
		_transition_cooldown = maxf(_transition_cooldown - delta, 0.0)
	_update_debug_hud()


func _register_rooms() -> void:
	_rooms.clear()
	for child: Node in _rooms_container.get_children():
		var room: BaseRoom = child as BaseRoom
		if room == null:
			continue
		_rooms[room.room_id] = room
		room.set_room_active(false)
		room.transition_triggered.connect(_on_room_transition_triggered)


func _build_block1_sandbox_rooms() -> void:
	var room_a: BaseRoom = _rooms_container.get_node_or_null(^"RoomTestA") as BaseRoom
	var room_b: BaseRoom = _rooms_container.get_node_or_null(^"RoomTestB") as BaseRoom

	if room_a != null:
		room_a.paint_rect(room_a.background_layer, Vector2i(0, 0), Vector2i(80, 45), BaseRoom.TILE_BACKGROUND)
		# Ceiling, left wall, and right wall with 10-tile doorway (y=28..37)
		room_a.paint_rect(room_a.terrain_layer, Vector2i(0, 0), Vector2i(80, 3), BaseRoom.TILE_SOLID)
		room_a.paint_rect(room_a.terrain_layer, Vector2i(0, 3), Vector2i(2, 42), BaseRoom.TILE_SOLID)
		room_a.paint_rect(room_a.terrain_layer, Vector2i(78, 3), Vector2i(2, 25), BaseRoom.TILE_SOLID)
		# Main floor (y=38..44) with a 10-tile shallow water basin at x=34..43, y=38..40
		room_a.paint_rect(room_a.terrain_layer, Vector2i(0, 38), Vector2i(80, 7), BaseRoom.TILE_SOLID)
		room_a.clear_rect(room_a.terrain_layer, Vector2i(34, 38), Vector2i(10, 3))
		room_a.paint_rect(room_a.hazard_layer, Vector2i(34, 38), Vector2i(10, 3), BaseRoom.TILE_WATER)
		# Test ledges: 2-tile step, 3-tile ledge, and post-pool platform
		room_a.paint_rect(room_a.terrain_layer, Vector2i(16, 36), Vector2i(6, 2), BaseRoom.TILE_SOLID)
		room_a.paint_rect(room_a.terrain_layer, Vector2i(24, 35), Vector2i(6, 1), BaseRoom.TILE_SOLID)
		room_a.paint_rect(room_a.terrain_layer, Vector2i(54, 35), Vector2i(8, 1), BaseRoom.TILE_SOLID)
		room_a.configure_edge_transition(&"TransitionRight", &"room_test_b", Vector2.RIGHT)

		var spawn_a: Marker2D = room_a.spawn_points_container.get_node_or_null(^"default") as Marker2D
		if spawn_a != null:
			spawn_a.position = Vector2(128.0, 608.0)

	if room_b != null:
		room_b.paint_rect(room_b.background_layer, Vector2i(0, 0), Vector2i(80, 45), BaseRoom.TILE_BACKGROUND)
		# Ceiling, right wall, and left wall matching doorway (y=28..37)
		room_b.paint_rect(room_b.terrain_layer, Vector2i(0, 0), Vector2i(80, 3), BaseRoom.TILE_SOLID)
		room_b.paint_rect(room_b.terrain_layer, Vector2i(78, 3), Vector2i(2, 42), BaseRoom.TILE_SOLID)
		room_b.paint_rect(room_b.terrain_layer, Vector2i(0, 3), Vector2i(2, 25), BaseRoom.TILE_SOLID)
		room_b.paint_rect(room_b.terrain_layer, Vector2i(0, 38), Vector2i(80, 7), BaseRoom.TILE_SOLID)
		# Low platform for testing radial pulse from below/beside
		room_b.paint_rect(room_b.terrain_layer, Vector2i(32, 35), Vector2i(10, 1), BaseRoom.TILE_SOLID)
		room_b.configure_edge_transition(&"TransitionLeft", &"room_test_a", Vector2.LEFT)

		var spawn_b: Marker2D = room_b.spawn_points_container.get_node_or_null(^"default") as Marker2D
		if spawn_b != null:
			spawn_b.position = Vector2(96.0, 608.0)

		# Spawn two dummy pulse targets (one horizontal, one overhead) to validate 360-degree pulse.
		var dummy_ground: PulseTargetDummy = PulseTargetDummy.new()
		dummy_ground.name = "PulseDummyGround"
		dummy_ground.position = Vector2(320.0, 596.0)
		room_b.entities_container.add_child(dummy_ground)

		var dummy_overhead: PulseTargetDummy = PulseTargetDummy.new()
		dummy_overhead.name = "PulseDummyOverhead"
		dummy_overhead.position = Vector2(450.0, 562.0)
		dummy_overhead.original_color = Color(0.86, 0.36, 0.72, 1.0)
		room_b.entities_container.add_child(dummy_overhead)


func _on_room_transition_triggered(
	from_room: BaseRoom,
	transition: RoomTransition,
	player_body: Node2D
) -> void:
	if _transition_cooldown > 0.0 or _camera.is_transitioning():
		return
	if from_room != _active_room:
		return

	var target_room: BaseRoom = _rooms.get(transition.target_room_id, null) as BaseRoom
	if target_room == null:
		return

	var dest_pos: Vector2 = _compute_transition_destination(target_room, transition, player_body.global_position)
	_transition_cooldown = transition_cooldown_sec
	_enter_room(target_room, dest_pos, false)


func _enter_room(target_room: BaseRoom, player_global_pos: Vector2, instant_camera: bool) -> void:
	if _active_room != null and _active_room != target_room:
		_active_room.set_room_active(false)

	_active_room = target_room
	_active_room.set_room_active(true)
	_player.global_position = player_global_pos
	if not instant_camera:
		_player.set_transition_frozen(true)

	_sync_rain_exposure()
	GameState.set_current_room(
		_active_room.room_id,
		_active_room.sector,
		_active_room.get_world_bounds()
	)


func _compute_transition_destination(
	target_room: BaseRoom,
	transition: RoomTransition,
	current_player_pos: Vector2
) -> Vector2:
	if transition.target_spawn_id != &"":
		return target_room.get_spawn_position(transition.target_spawn_id)

	var bounds: Rect2 = target_room.get_world_bounds()
	var inset: float = transition.entry_inset_px
	var dir: Vector2 = transition.exit_direction

	if dir.x > 0.5:
		return Vector2(bounds.position.x + inset, current_player_pos.y)
	if dir.x < -0.5:
		return Vector2(bounds.end.x - inset, current_player_pos.y)
	if dir.y > 0.5:
		return Vector2(current_player_pos.x, bounds.position.y + inset + 12.0)
	if dir.y < -0.5:
		return Vector2(current_player_pos.x, bounds.end.y - inset)
	return target_room.get_spawn_position(&"default")


func _on_camera_transition_finished(_new_bounds: Rect2) -> void:
	_player.set_transition_frozen(false)


func _on_rain_state_changed(_is_raining: bool) -> void:
	_sync_rain_exposure()


func _sync_rain_exposure() -> void:
	if _active_room == null:
		_player.is_exposed_to_rain = false
		return
	_player.is_exposed_to_rain = TimeManager.is_raining and not _active_room.is_sheltered


func _on_player_died(_cause: StringName) -> void:
	var timer: SceneTreeTimer = get_tree().create_timer(respawn_delay_sec)
	timer.timeout.connect(_respawn_player_in_active_room)


func _respawn_player_in_active_room() -> void:
	if not is_instance_valid(_player) or _active_room == null:
		return
	_player.respawn_at(_active_room.get_spawn_position(&"default"))


func _on_player_health_changed(current_hp: float, max_hp: float) -> void:
	_latest_hp = current_hp
	_latest_max_hp = max_hp


func _on_player_stamina_changed(current_stamina: float, max_stamina: float) -> void:
	_latest_stamina = current_stamina
	_latest_max_stamina = max_stamina


func _update_debug_hud() -> void:
	var room_name: String = String(_active_room.room_id) if _active_room != null else "none"
	var hazard_label: String = "WATER!" if _player.is_in_water() else ("RAIN!" if _player.is_exposed_to_rain else "DRY")
	var pulse_cd: float = _player.get_pulse_cooldown_remaining()
	var pulse_label: String = "READY" if pulse_cd <= 0.0 else "%.2fs" % pulse_cd
	_debug_label.text = (
		"Room: %s  |  HP: %.0f/%.0f  |  Stamina: %.0f/%.0f  |  Env: %s  |  Pulse: %s  |  Converted: %d\n"
		+ "[A/D / Arrows] Walk   [Shift] Sprint   [Space/W/Up] Jump   [F / LMB] 360° Pulse"
	) % [
		room_name,
		_latest_hp,
		_latest_max_hp,
		_latest_stamina,
		_latest_max_stamina,
		hazard_label,
		pulse_label,
		GameState.mobs_converted,
	]
