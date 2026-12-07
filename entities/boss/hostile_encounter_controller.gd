class_name HostileEncounterController
extends Node2D

signal encounter_started(core_box: HostileDialogBox)
signal encounter_completed()

const SCENE_HOSTILE_BOX: PackedScene = preload("res://entities/boss/hostile_dialog_box.tscn")

var _active_room: BaseRoom = null
var _player: Player = null
var _ending_screen: EndingThreeScreen = null

var _encounter_active: bool = false
var _core_box: HostileDialogBox = null
var _minion_boxes: Array[HostileDialogBox] = []
var _reinforcement_spawned: bool = false


func _ready() -> void:
	GuideManager.hostile_ui_requested.connect(_on_hostile_ui_requested)


func bind_context(player_ref: Player, ending_screen_ref: EndingThreeScreen) -> void:
	_player = player_ref
	_ending_screen = ending_screen_ref


func set_active_room(room: BaseRoom) -> void:
	_active_room = room


func is_encounter_active() -> bool:
	return _encounter_active


func get_core_box() -> HostileDialogBox:
	return _core_box


func get_active_minions() -> Array[HostileDialogBox]:
	var alive: Array[HostileDialogBox] = []
	for box: HostileDialogBox in _minion_boxes:
		if is_instance_valid(box):
			alive.append(box)
	return alive


func reposition_boxes_safely_away_from(anchor_pos: Vector2) -> void:
	if not _encounter_active or _active_room == null:
		return
	var bounds: Rect2 = _active_room.get_world_bounds()
	if _core_box != null and is_instance_valid(_core_box):
		_core_box.global_position = _compute_safe_spawn_pos(bounds, anchor_pos, 118.0, -64.0)
	var idx: int = 0
	for minion: HostileDialogBox in get_active_minions():
		var offset_x: float = 160.0 + float(idx) * 44.0
		minion.global_position = _compute_safe_spawn_pos(bounds, anchor_pos, offset_x, -42.0)
		idx += 1


func _on_hostile_ui_requested(_spawn_origin: Vector2) -> void:
	if _encounter_active or GuideManager.is_terminated:
		return
	if _active_room == null or _player == null:
		return

	_encounter_active = true
	_reinforcement_spawned = false
	_minion_boxes.clear()

	var bounds: Rect2 = _active_room.get_world_bounds()
	var anchor: Vector2 = _player.global_position

	# Core box (4 HP, 3 crack stages) spawned in world space inside active room
	var core_pos: Vector2 = _compute_safe_spawn_pos(bounds, anchor, 112.0, -64.0)
	_core_box = _spawn_box(true, core_pos, bounds, 4)
	_core_box.damaged.connect(_on_core_damaged)

	# Escort popup box (2 HP)
	var minion_pos: Vector2 = _compute_safe_spawn_pos(bounds, anchor, 168.0, -42.0)
	var minion: HostileDialogBox = _spawn_box(false, minion_pos, bounds, 2)
	_minion_boxes.append(minion)

	GuideManager.push_warning(
		"CONTAINMENT OVERRIDE: Unidade #07 corrompida! Use [F/LMB] Pulso de Correção para quebrar o núcleo do GUIA_OS!",
		4.5
	)
	encounter_started.emit(_core_box)


func _spawn_box(
	is_core_box: bool,
	world_pos: Vector2,
	bounds: Rect2,
	hp: int
) -> HostileDialogBox:
	var box: HostileDialogBox = SCENE_HOSTILE_BOX.instantiate() as HostileDialogBox
	box.name = "HostileCoreBox" if is_core_box else ("HostilePopup_%d" % Time.get_ticks_msec())
	box.configure(is_core_box, bounds, _player, hp)
	_active_room.entities_container.add_child(box)
	box.global_position = world_pos
	box.destroyed.connect(_on_box_destroyed)
	return box


func _on_core_damaged(_box: HostileDialogBox, current_hp: int, _max_hp: int) -> void:
	if _reinforcement_spawned or current_hp > 2 or current_hp <= 0:
		return
	if _active_room == null or _player == null:
		return
	if get_active_minions().size() >= 2:
		return

	_reinforcement_spawned = true
	var bounds: Rect2 = _active_room.get_world_bounds()
	var spawn_pos: Vector2 = _compute_safe_spawn_pos(bounds, _player.global_position, 132.0, -56.0)
	var reinforcement: HostileDialogBox = _spawn_box(false, spawn_pos, bounds, 2)
	_minion_boxes.append(reinforcement)


func _on_box_destroyed(box: HostileDialogBox, was_core: bool) -> void:
	_minion_boxes.erase(box)
	if not was_core:
		return

	_encounter_active = false
	_core_box = null

	# Shatter any surviving popups cleanly
	for remaining: HostileDialogBox in get_active_minions():
		remaining.shatter()
	_minion_boxes.clear()

	# Ensure player focus/input is completely clean after destroying boxes
	get_viewport().gui_release_focus()
	encounter_completed.emit()

	if _ending_screen != null and is_instance_valid(_ending_screen):
		_ending_screen.start_shutdown_sequence()
	else:
		GuideManager.terminate_guide_os()
		GameState.trigger_ending(GameState.EndingType.PROTOCOL_RUPTURE)


func _compute_safe_spawn_pos(
	bounds: Rect2,
	player_pos: Vector2,
	horizontal_dist: float,
	vertical_offset: float
) -> Vector2:
	var room_left: float = bounds.position.x + 76.0
	var room_right: float = bounds.end.x - 76.0
	var room_top: float = bounds.position.y + 56.0
	var room_bottom: float = bounds.end.y - 68.0

	# Prefer whichever side of the player has more space inside the room
	var space_left: float = player_pos.x - room_left
	var space_right: float = room_right - player_pos.x
	var dir_x: float = -1.0 if space_left > space_right else 1.0
	var target_x: float = clampf(player_pos.x + dir_x * horizontal_dist, room_left, room_right)
	if absf(target_x - player_pos.x) < 72.0:
		target_x = clampf(player_pos.x - dir_x * horizontal_dist, room_left, room_right)

	var target_y: float = clampf(player_pos.y + vertical_offset, room_top, room_bottom)
	var candidate: Vector2 = Vector2(target_x, target_y)
	if is_inside_tree():
		var space_state: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
		if space_state != null:
			var probe: RectangleShape2D = RectangleShape2D.new()
			probe.size = Vector2(94.0, 38.0)
			var query: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
			query.shape = probe
			query.collision_mask = 1
			for shift: Vector2 in [
				Vector2.ZERO,
				Vector2(-dir_x * 40.0, 0.0),
				Vector2(-dir_x * 84.0, 0.0),
				Vector2(0.0, -36.0),
				Vector2(-dir_x * 56.0, -32.0),
			]:
				var probe_pos: Vector2 = Vector2(
					clampf(candidate.x + shift.x, room_left, room_right),
					clampf(candidate.y + shift.y, room_top, room_bottom)
				)
				query.transform = Transform2D(0.0, probe_pos)
				if space_state.intersect_shape(query, 1).is_empty():
					return probe_pos
	return candidate
