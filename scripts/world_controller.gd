class_name WorldController
extends Node2D

const TS_SECTOR_1: TileSet = preload("res://world/tileset_sector1.tres")
const TS_SECTOR_2: TileSet = preload("res://world/tileset_sector2.tres")
const TS_SECTOR_3: TileSet = preload("res://world/tileset_sector3.tres")
const SCENE_LASER_SENTRY: PackedScene = preload("res://entities/hazards/laser_sentry.tscn")
const SCENE_TRACKING_SENTRY: PackedScene = preload("res://entities/hazards/tracking_laser_sentry.tscn")
const SCENE_MOB_PROJECTILE: PackedScene = preload("res://entities/hazards/mob_projectile.tscn")
const SCENE_MOB_SMALL: PackedScene = preload("res://entities/mobs/mob_small.tscn")
const SCENE_MOB_MEDIUM: PackedScene = preload("res://entities/mobs/mob_medium.tscn")
const SCENE_WAKE_CAPSULE: PackedScene = preload("res://entities/interactables/wake_capsule.tscn")
const SCENE_BULKHEAD_DOOR: PackedScene = preload("res://entities/interactables/bulkhead_door.tscn")
const SCENE_RSA_TERMINAL: PackedScene = preload("res://entities/interactables/rsa_terminal.tscn")
const SCENE_SWITCH_LEVER: PackedScene = preload("res://entities/interactables/switch_lever.tscn")
const SCENE_PULSE_SENSOR: PackedScene = preload("res://entities/interactables/pulse_sensor.tscn")
const SCENE_WARNING_SIGN: PackedScene = preload("res://entities/interactables/warning_sign.tscn")
const SCENE_FALSE_MEMORY: PackedScene = preload("res://entities/collectibles/false_memory.tscn")
const SCENE_QUANTUM_KEY: PackedScene = preload("res://entities/collectibles/quantum_key.tscn")
const SCENE_DATA_DOCUMENT: PackedScene = preload("res://entities/collectibles/data_document.tscn")
const SCENE_TRANSITION_CURTAIN: PackedScene = preload("res://ui/transition_curtain.tscn")
const DEV_MODE_ENABLED: bool = false

@export var initial_room_id: StringName = &"sector_1"
@export var transition_cooldown_sec: float = 0.22
@export var respawn_delay_sec: float = 0.6

@onready var _sector_parallax: SectorParallax = $SectorParallax
@onready var _weather_controller: WeatherController = $WeatherController
@onready var _guide_overlay: GuideOverlay = $GuideOverlay
@onready var _guide_director: GuideDirector = $GuideDirector
@onready var _hostile_controller: HostileEncounterController = $HostileEncounterController
@onready var _rsa_screen: RSATerminalScreen = $RSATerminalScreen
@onready var _ending_screen: EndingThreeScreen = $EndingThreeScreen
@onready var _unified_ending_screen: EndingScreen = $EndingScreen
@onready var _pause_menu: PauseMenu = $PauseMenu
@onready var _rooms_container: Node2D = $Rooms
@onready var _player: Player = $Player
@onready var _camera: RoomCamera = $RoomCamera
@onready var _debug_canvas: CanvasLayer = $DebugCanvas
@onready var _debug_label: Label = $DebugCanvas/DebugLabel

var dev_mode_enabled: bool = DEV_MODE_ENABLED
var _transition_curtain: TransitionCurtain = null

var _rooms: Dictionary = {}
var _room_order: Array[StringName] = [
	&"sector_1",
	&"sector_2",
	&"sector_3",
	&"proc_cave",
	&"proc_shaft",
	&"proc_surface",
	&"proc_ruins",
]
var _proc_room_seeds: Dictionary = {}
var _proc_room_results: Dictionary = {}
var _active_room: BaseRoom = null
var _transition_cooldown: float = 0.0
var _latest_hp: float = 100.0
var _latest_max_hp: float = 100.0
var _latest_stamina: float = 100.0
var _latest_max_stamina: float = 100.0
var _active_prompt_text: String = ""
var _last_event_log: String = ""


func _ready() -> void:
	SaveManager.register_world_controller(self)
	_debug_canvas.visible = SaveManager.debug_canvas_enabled
	if not SaveManager.settings_changed.is_connected(_on_settings_changed):
		SaveManager.settings_changed.connect(_on_settings_changed)

	_transition_curtain = get_node_or_null(^"TransitionCurtain") as TransitionCurtain
	if _transition_curtain == null:
		_transition_curtain = SCENE_TRANSITION_CURTAIN.instantiate() as TransitionCurtain
		_transition_curtain.name = "TransitionCurtain"
		add_child(_transition_curtain)

	# Phase 1 (Pre-build): hydrate GameState/room_seeds/TimeManager/GuideManager BEFORE
	# building rooms so procedural seeds match and collectibles/doors restore on _ready().
	var pending_save: Dictionary = SaveManager.consume_pending_continue()
	var is_continuing: bool = not pending_save.is_empty()
	if is_continuing:
		SaveManager.set_suppress_autosave(true)
		SaveManager.apply_autoload_state(pending_save)

	# Phase 2 (Room & entity construction)
	_build_block2_mockup_rooms()
	_build_procgen_mockup_rooms()
	_register_rooms()

	_camera.follow_target = _player
	_camera.transition_finished.connect(_on_camera_transition_finished)
	_hostile_controller.bind_context(_player, _ending_screen)
	_hostile_controller.encounter_started.connect(_on_hostile_encounter_started)
	if _pause_menu != null:
		_pause_menu.bind_modal_blockers(
			_rsa_screen,
			_ending_screen,
			_unified_ending_screen,
			_transition_curtain
		)
	TimeManager.start_cycle()
	GameState.player_died.connect(_on_player_died)
	GameState.player_health_changed.connect(_on_player_health_changed)
	GameState.player_stamina_changed.connect(_on_player_stamina_changed)
	GameState.interaction_prompt_changed.connect(_on_interaction_prompt_changed)
	GameState.false_memory_collected.connect(_on_false_memory_collected)
	GameState.quantum_key_acquired.connect(_on_quantum_key_acquired)
	GameState.document_collected.connect(_on_document_collected)
	GameState.rsa_terminal_interacted.connect(_on_rsa_terminal_interacted)
	GuideManager.message_requested.connect(_on_guide_message_requested)
	TimeManager.rain_state_changed.connect(_on_rain_state_changed)

	# Phase 3 (Post-build): enter target room only after all rooms & entities exist.
	var target_room_id: StringName = initial_room_id
	if is_continuing and _rooms.has(GameState.current_room_id):
		target_room_id = GameState.current_room_id

	var start_room: BaseRoom = _rooms.get(target_room_id, null) as BaseRoom
	if start_room == null and not _rooms.is_empty():
		var first_key: Variant = _rooms.keys()[0]
		start_room = _rooms[first_key] as BaseRoom

	var target_spawn_pos: Vector2 = Vector2.ZERO
	if start_room != null:
		target_spawn_pos = start_room.get_spawn_position(&"default")
		if is_continuing:
			var p_data: Dictionary = pending_save.get("player", {}) as Dictionary
			if p_data.has("x") and p_data.has("y"):
				var saved_pos: Vector2 = Vector2(float(p_data["x"]), float(p_data["y"]))
				if start_room.get_world_bounds().grow(32.0).has_point(saved_pos):
					target_spawn_pos = saved_pos
			if _guide_director != null:
				_guide_director.restore_state(pending_save.get("guide_director", {}) as Dictionary)
				_guide_director.set_suppress_room_events(true)
		_enter_room(start_room, target_spawn_pos, true, false)

	if is_continuing:
		_finalize_continue_post_build(pending_save)
		if _guide_director != null:
			_guide_director.set_suppress_room_events(false)
		SaveManager.set_suppress_autosave(false)


func _exit_tree() -> void:
	SaveManager.unregister_world_controller(self)
	if SaveManager.settings_changed.is_connected(_on_settings_changed):
		SaveManager.settings_changed.disconnect(_on_settings_changed)


func _on_settings_changed() -> void:
	if _debug_canvas != null and is_instance_valid(_debug_canvas):
		_debug_canvas.visible = SaveManager.debug_canvas_enabled


func _finalize_continue_post_build(save_data: Dictionary) -> void:
	var player_data: Dictionary = save_data.get("player", {}) as Dictionary
	if _player != null and not player_data.is_empty():
		_player.restore_save_state(player_data, false)

	var time_data: Dictionary = save_data.get("time", {}) as Dictionary
	if not time_data.is_empty():
		TimeManager.restore_state(
			int(time_data.get("day_count", 1)),
			time_data.get("phase", TimeManager.Phase.DAY) as TimeManager.Phase,
			float(time_data.get("elapsed_time", 0.0))
		)
	_sector_parallax._apply_climate_color(TimeManager.current_phase, true)

	var boss_data: Dictionary = save_data.get("bossfight", {}) as Dictionary
	var boss_active: bool = bool(boss_data.get("active", false))

	var guide_data: Dictionary = save_data.get("guide", {}) as Dictionary
	if not guide_data.is_empty():
		var saved_terminated: bool = bool(guide_data.get("is_terminated", false))
		var saved_mode: GuideManager.GuideMode = guide_data.get("current_mode", GuideManager.GuideMode.PASSIVE) as GuideManager.GuideMode
		var saved_integrity: float = float(guide_data.get("signal_integrity", 100.0))
		# Only downgrade HOSTILE if there is no active bossfight to restore (prevents locked portals).
		if not saved_terminated and saved_mode == GuideManager.GuideMode.HOSTILE and not boss_active:
			if GameState.current_sector == GameState.SectorId.HIDDEN_TERMINAL:
				saved_mode = GuideManager.GuideMode.OFFLINE
				saved_integrity = 0.0
			elif TimeManager.is_night():
				saved_mode = GuideManager.GuideMode.INTERFERENCE
			else:
				saved_mode = GuideManager.GuideMode.PASSIVE
		GuideManager.restore_state(saved_terminated, saved_mode, saved_integrity)
		var hint_data: Dictionary = guide_data.get("directional_hint", {}) as Dictionary
		if not hint_data.is_empty():
			GuideManager.restore_directional_hint(
				bool(hint_data.get("active", false)),
				Vector2(float(hint_data.get("dir_x", 0.0)), float(hint_data.get("dir_y", 0.0))),
				String(hint_data.get("label", ""))
			)

	var rsa_data: Dictionary = save_data.get("rsa_screen", {}) as Dictionary
	if _rsa_screen != null:
		var played_once: bool = bool(rsa_data.get("played_decrypt_once", GameState.truth_discovered))
		_rsa_screen.set_played_decrypt_anim(played_once)

	var sentries_data: Dictionary = save_data.get("sentries", {}) as Dictionary
	if not sentries_data.is_empty():
		_restore_sentries_state(sentries_data)

	if _hostile_controller != null and boss_active and not GuideManager.is_terminated:
		_hostile_controller.restore_state(boss_data)

	_sync_rain_exposure()
	_sector_parallax.sync_to_camera()


func export_world_save_state() -> Dictionary:
	var sentries_out: Dictionary = {}
	for room_val: Variant in _rooms.values():
		var room: BaseRoom = room_val as BaseRoom
		if room == null or room.entities_container == null:
			continue
		for child: Node in room.entities_container.get_children():
			if child.is_in_group(&"laser_sentries") and child.has_method(&"get_persistent_id") and child.has_method(&"export_state"):
				var sid: String = String(child.call(&"get_persistent_id"))
				sentries_out[sid] = child.call(&"export_state")

	return {
		"player": _player.export_save_state() if _player != null else {},
		"guide_director": _guide_director.export_state() if _guide_director != null else {},
		"rsa_screen": {
			"played_decrypt_once": _rsa_screen.has_played_decrypt_anim() if _rsa_screen != null else false,
		},
		"sentries": sentries_out,
		"bossfight": _hostile_controller.export_state() if _hostile_controller != null else {"active": false},
	}


func _restore_sentries_state(sentries_data: Dictionary) -> void:
	for room_val: Variant in _rooms.values():
		var room: BaseRoom = room_val as BaseRoom
		if room == null or room.entities_container == null:
			continue
		for child: Node in room.entities_container.get_children():
			if child.is_in_group(&"laser_sentries") and child.has_method(&"get_persistent_id") and child.has_method(&"restore_state"):
				var sid: StringName = child.call(&"get_persistent_id") as StringName
				if sentries_data.has(sid):
					child.call(&"restore_state", sentries_data[sid])


func _on_hostile_encounter_started(_core_box: HostileDialogBox) -> void:
	SaveManager.request_autosave(&"bossfight_started")


func _process(delta: float) -> void:
	if _transition_cooldown > 0.0:
		_transition_cooldown = maxf(_transition_cooldown - delta, 0.0)
	_update_debug_hud()


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused:
		return
	var key_event: InputEventKey = event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return

	match key_event.keycode:
		KEY_1:
			_sector_parallax.set_preview_climate(1)
			_guide_overlay.set_preview_climate(1)
			get_tree().call_group(&"mobs", &"set_preview_climate", 1)
		KEY_2:
			_sector_parallax.set_preview_climate(2)
			_guide_overlay.set_preview_climate(2)
			get_tree().call_group(&"mobs", &"set_preview_climate", 2)
		KEY_3:
			_sector_parallax.set_preview_climate(3)
			_guide_overlay.set_preview_climate(3)
			get_tree().call_group(&"mobs", &"set_preview_climate", 3)
		KEY_P:
			spawn_test_projectile()
		KEY_Q:
			_guide_director.ask_next_hard_question()
		KEY_B:
			if not GuideManager.is_terminated and GuideManager.current_mode != GuideManager.GuideMode.HOSTILE:
				GuideManager.trigger_hostile_mode(_player.global_position)
		KEY_F3:
			_debug_canvas.visible = not _debug_canvas.visible
		KEY_R:
			if dev_mode_enabled:
				_reseed_active_procgen_room()
		KEY_TAB:
			_jump_to_next_sector()


func spawn_test_projectile() -> void:
	if _active_room == null:
		return
	var proj: MobProjectile = SCENE_MOB_PROJECTILE.instantiate() as MobProjectile
	if proj == null:
		return
	_active_room.entities_container.add_child(proj)
	var dir_x: float = -float(_player.facing_direction)
	var spawn_pos: Vector2 = _player.global_position + Vector2(float(_player.facing_direction) * 110.0, -12.0)
	proj.launch(spawn_pos, Vector2(dir_x, 0.0), 150.0)


func _jump_to_next_sector() -> void:
	if _active_room == null or _camera.is_transitioning() or (_transition_curtain != null and _transition_curtain.is_active()):
		return
	if GuideManager.current_mode == GuideManager.GuideMode.HOSTILE:
		return
	var current_idx: int = _room_order.find(_active_room.room_id)
	var next_idx: int = (current_idx + 1) % _room_order.size()
	var next_room: BaseRoom = _rooms.get(_room_order[next_idx], null) as BaseRoom
	if next_room == null:
		return
	_transition_cooldown = transition_cooldown_sec
	_enter_room(next_room, next_room.get_spawn_position(&"default"), false)


func _register_rooms() -> void:
	_rooms.clear()
	for child: Node in _rooms_container.get_children():
		var room: BaseRoom = child as BaseRoom
		if room == null:
			continue
		_rooms[room.room_id] = room
		room.set_room_active(false)
		room.transition_triggered.connect(_on_room_transition_triggered)


func _build_block2_mockup_rooms() -> void:
	var room_s1: BaseRoom = _rooms_container.get_node_or_null(^"RoomSector1") as BaseRoom
	var room_s2: BaseRoom = _rooms_container.get_node_or_null(^"RoomSector2") as BaseRoom
	var room_s3: BaseRoom = _rooms_container.get_node_or_null(^"RoomSector3") as BaseRoom

	if room_s1 != null:
		room_s1.set_terrain_tileset(TS_SECTOR_1)
		var s1_cells: Array[Vector2i] = []
		_append_rect_cells(s1_cells, 0, 0, 27, 2)    # Ceiling
		_append_rect_cells(s1_cells, 0, 2, 2, 11)    # Left wall
		_append_rect_cells(s1_cells, 25, 2, 2, 7)    # Right wall above doorway (y=9..12 open)
		_append_rect_cells(s1_cells, 0, 13, 27, 2)   # Floor
		room_s1.paint_terrain_cells(s1_cells)

		# One-way metallic platforms
		room_s1.paint_one_way_platform(Vector2i(5, 11), 4)
		room_s1.paint_one_way_platform(Vector2i(12, 9), 8)

		# All 3 decorative tiles (no collision) in BackgroundLayer
		for pipe_y: int in range(2, 13):
			room_s1.paint_decorative_tile(Vector2i(4, pipe_y), 0)
			room_s1.paint_decorative_tile(Vector2i(22, pipe_y), 2)
		room_s1.paint_decorative_tile(Vector2i(9, 5), 1)
		room_s1.paint_decorative_tile(Vector2i(16, 5), 1)

		room_s1.configure_edge_transition(&"TransitionRight", &"sector_2", Vector2.RIGHT, &"", 20.0)
		var spawn_s1: Marker2D = room_s1.spawn_points_container.get_node_or_null(^"default") as Marker2D
		if spawn_s1 != null:
			spawn_s1.position = Vector2(96.0, 208.0)

		# Block 2.5 Sector 1: Wake Capsule, False Memory #1, Lever/Pulse Sensor & Exit Bulkhead
		var capsule: WakeCapsule = SCENE_WAKE_CAPSULE.instantiate() as WakeCapsule
		capsule.name = "WakeCapsule"
		capsule.persistent_id = &"s1_wake_capsule"
		capsule.initial_state = WakeCapsule.CapsuleState.OPEN
		capsule.position = Vector2(64.0, 208.0)
		room_s1.entities_container.add_child(capsule)

		var mem_s1: FalseMemory = SCENE_FALSE_MEMORY.instantiate() as FalseMemory
		mem_s1.name = "FalseMemoryS1"
		mem_s1.memory_id = &"mem_s1_capsule"
		mem_s1.memory_text = "Memória Falsa #01: 'Os habitantes de Alpha-5 sofreram corrupção neural. Corrija-os pelo bem da colônia.'"
		mem_s1.position = Vector2(112.0, 164.0)
		room_s1.entities_container.add_child(mem_s1)

		var lever_s1: SwitchLever = SCENE_SWITCH_LEVER.instantiate() as SwitchLever
		lever_s1.name = "ExitLever"
		lever_s1.mechanism_id = &"s1_exit_lever"
		lever_s1.position = Vector2(256.0, 144.0)
		room_s1.entities_container.add_child(lever_s1)

		var sensor_s1: PulseSensor = SCENE_PULSE_SENSOR.instantiate() as PulseSensor
		sensor_s1.name = "ExitPulseSensor"
		sensor_s1.mechanism_id = &"s1_pulse_sensor"
		sensor_s1.latched = true
		sensor_s1.position = Vector2(352.0, 184.0)
		room_s1.entities_container.add_child(sensor_s1)

		var door_s1: BulkheadDoor = SCENE_BULKHEAD_DOOR.instantiate() as BulkheadDoor
		door_s1.name = "ExitBulkhead"
		door_s1.persistent_id = &"s1_exit_door"
		door_s1.required_mechanism_ids = [&"s1_exit_lever", &"s1_pulse_sensor"]
		door_s1.require_all_mechanisms = false
		door_s1.auto_open_on_unlock = true
		door_s1.locked_hint_text = "Comporta selada — acione a alavanca superior ou dispare um pulso no sensor."
		door_s1.position = Vector2(384.0, 208.0)
		room_s1.entities_container.add_child(door_s1)

	if room_s2 != null:
		room_s2.set_terrain_tileset(TS_SECTOR_2)
		var s2_cells: Array[Vector2i] = []
		_append_rect_cells(s2_cells, 0, 0, 2, 9)     # Left wall above doorway
		_append_rect_cells(s2_cells, 79, 0, 2, 9)    # Right wall above doorway
		_append_rect_cells(s2_cells, 0, 13, 24, 2)   # Floor left of water basin
		_append_rect_cells(s2_cells, 24, 14, 10, 2)  # Submerged floor under water basin
		_append_rect_cells(s2_cells, 34, 13, 47, 2)  # Floor right of water basin
		_append_rect_cells(s2_cells, 42, 11, 9, 2)   # Raised ruined concrete mound
		room_s2.paint_terrain_cells(s2_cells)

		# Animated 2-frame water basin in HazardLayer (x=24..33, y=13..14)
		room_s2.paint_water_basin(Vector2i(24, 13), Vector2i(10, 2))

		# One-way ruined rebar platforms
		room_s2.paint_one_way_platform(Vector2i(14, 10), 5)
		room_s2.paint_one_way_platform(Vector2i(25, 10), 7)
		room_s2.paint_one_way_platform(Vector2i(54, 9), 7)
		room_s2.paint_one_way_platform(Vector2i(64, 7), 6)

		# Decorative ruins tiles (3,0)..(3,2)
		room_s2.paint_decorative_tile(Vector2i(10, 12), 0)
		room_s2.paint_decorative_tile(Vector2i(11, 12), 1)
		room_s2.paint_decorative_tile(Vector2i(21, 12), 2)
		room_s2.paint_decorative_tile(Vector2i(45, 10), 0)
		room_s2.paint_decorative_tile(Vector2i(46, 10), 1)
		room_s2.paint_decorative_tile(Vector2i(74, 12), 2)

		room_s2.configure_edge_transition(&"TransitionLeft", &"sector_1", Vector2.LEFT, &"", 20.0)
		room_s2.configure_edge_transition(&"TransitionRight", &"sector_3", Vector2.RIGHT, &"", 20.0)
		var spawn_s2: Marker2D = room_s2.spawn_points_container.get_node_or_null(^"default") as Marker2D
		if spawn_s2 != null:
			spawn_s2.position = Vector2(96.0, 208.0)

		# Block 2.4 Alpha-5 Inhabitants (modular head x body x gradient ramps + Guide corruption shader)
		_spawn_mob_small(room_s2, &"MobSmallLeft", Vector2(224.0, 208.0), 2401)
		_spawn_mob_medium(room_s2, &"MobMediumMelee", Vector2(616.0, 208.0), 2402, MobMedium.AttackStyle.MELEE)
		_spawn_mob_small(room_s2, &"MobSmallMound", Vector2(744.0, 176.0), 2403)
		_spawn_mob_small(room_s2, &"MobSmallPlatform", Vector2(920.0, 144.0), 2404)
		_spawn_mob_medium(room_s2, &"MobMediumRanged", Vector2(936.0, 208.0), 2405, MobMedium.AttackStyle.RANGED)
		_spawn_mob_medium(room_s2, &"MobMediumHybrid", Vector2(1112.0, 208.0), 2406, MobMedium.AttackStyle.HYBRID)

		# Block 2.5 Sector 2: False Memory #2 (main route), Guide Warning Sign & off-route Quantum Key
		var mem_s2: FalseMemory = SCENE_FALSE_MEMORY.instantiate() as FalseMemory
		mem_s2.name = "FalseMemoryS2"
		mem_s2.memory_id = &"mem_s2_surface"
		mem_s2.memory_text = "Memória Falsa #02: 'As ruínas a leste estão contaminadas. Obedeça às diretrizes do Guia.'"
		mem_s2.position = Vector2(264.0, 148.0)
		room_s2.entities_container.add_child(mem_s2)

		var sign_s2: WarningSign = SCENE_WARNING_SIGN.instantiate() as WarningSign
		sign_s2.name = "WarningSignS2"
		sign_s2.persistent_id = &"s2_forbidden_sign"
		sign_s2.warning_title = "ÁREA CONTAMINADA — NÃO ENTRE"
		sign_s2.guide_warning_text = "ALERTA DO GUIA: Desvio detectado acima das ruínas. Retorne imediatamente à rota autorizada."
		sign_s2.position = Vector2(992.0, 208.0)
		room_s2.entities_container.add_child(sign_s2)

		var qkey_s2: QuantumKey = SCENE_QUANTUM_KEY.instantiate() as QuantumKey
		qkey_s2.name = "QuantumKey"
		qkey_s2.persistent_id = &"s2_quantum_key"
		qkey_s2.position = Vector2(1072.0, 100.0)
		room_s2.entities_container.add_child(qkey_s2)

	if room_s3 != null:
		room_s3.set_terrain_tileset(TS_SECTOR_3)
		var s3_cells: Array[Vector2i] = []
		_append_rect_cells(s3_cells, 0, 0, 54, 2)    # Bunker ceiling
		_append_rect_cells(s3_cells, 0, 2, 2, 7)     # Left wall above doorway
		_append_rect_cells(s3_cells, 52, 2, 2, 11)   # Solid right end wall
		_append_rect_cells(s3_cells, 0, 13, 54, 2)   # Bunker floor
		room_s3.paint_terrain_cells(s3_cells)

		# Transparent grated walkways (one-way)
		room_s3.paint_one_way_platform(Vector2i(10, 10), 10)
		room_s3.paint_one_way_platform(Vector2i(24, 7), 12)
		room_s3.paint_one_way_platform(Vector2i(40, 10), 8)

		# Decorative bunker tiles (plating, yellow hazard stripe, pipe box)
		for bx: int in range(6, 48, 8):
			room_s3.paint_decorative_tile(Vector2i(bx, 11), 0)
			room_s3.paint_decorative_tile(Vector2i(bx, 12), 1)
			room_s3.paint_decorative_tile(Vector2i(bx + 3, 5), 2)

		room_s3.configure_edge_transition(&"TransitionLeft", &"sector_2", Vector2.LEFT, &"", 20.0)
		var spawn_s3: Marker2D = room_s3.spawn_points_container.get_node_or_null(^"default") as Marker2D
		if spawn_s3 != null:
			spawn_s3.position = Vector2(96.0, 208.0)

		# Ceiling-mounted Laser Sentries (alternating rhythm; beam A hits floor, beam B hits walkway)
		var sentry_a: LaserSentry = SCENE_LASER_SENTRY.instantiate() as LaserSentry
		sentry_a.name = "LaserSentryA"
		sentry_a.position = Vector2(360.0, 40.0)
		sentry_a.phase_offset_sec = 0.0
		room_s3.entities_container.add_child(sentry_a)

		var sentry_b: LaserSentry = SCENE_LASER_SENTRY.instantiate() as LaserSentry
		sentry_b.name = "LaserSentryB"
		sentry_b.position = Vector2(448.0, 40.0)
		sentry_b.phase_offset_sec = 1.65
		room_s3.entities_container.add_child(sentry_b)

		# Tracking Laser Sentry variants (180-deg clamped, head locked during FIRE, active only in FOV)
		var tracking_ceiling: TrackingLaserSentry = SCENE_TRACKING_SENTRY.instantiate() as TrackingLaserSentry
		tracking_ceiling.name = "TrackingSentryCeiling"
		tracking_ceiling.mount_side = TrackingLaserSentry.MountSide.CEILING
		tracking_ceiling.position = Vector2(660.0, 38.0)
		room_s3.entities_container.add_child(tracking_ceiling)

		var tracking_wall: TrackingLaserSentry = SCENE_TRACKING_SENTRY.instantiate() as TrackingLaserSentry
		tracking_wall.name = "TrackingSentryWall"
		tracking_wall.mount_side = TrackingLaserSentry.MountSide.RIGHT_WALL
		tracking_wall.position = Vector2(826.0, 144.0)
		room_s3.entities_container.add_child(tracking_wall)

		# Mob placed under TrackingSentryCeiling FOV to verify sentry ignores Mobs (layer 4)
		_spawn_mob_small(room_s3, &"MobSmallSentryCheck", Vector2(616.0, 208.0), 2407)

		# Block 2.5 Sector 3: Bunker Warning Sign, Pulse Sensor -> Vault Bulkhead, Document & RSA Terminal
		var sign_s3: WarningSign = SCENE_WARNING_SIGN.instantiate() as WarningSign
		sign_s3.name = "WarningSignS3"
		sign_s3.persistent_id = &"s3_bunker_sign"
		sign_s3.warning_title = "BUNKER SELADO — ZONA PROIBIDA"
		sign_s3.guide_warning_text = "SINAL DO GUIA INSTÁVEL: Interrompa a invasão do setor restrito."
		sign_s3.position = Vector2(144.0, 208.0)
		room_s3.entities_container.add_child(sign_s3)

		var sensor_s3: PulseSensor = SCENE_PULSE_SENSOR.instantiate() as PulseSensor
		sensor_s3.name = "VaultPulseSensor"
		sensor_s3.mechanism_id = &"s3_vault_sensor"
		sensor_s3.latched = true
		sensor_s3.position = Vector2(688.0, 184.0)
		room_s3.entities_container.add_child(sensor_s3)

		var door_s3: BulkheadDoor = SCENE_BULKHEAD_DOOR.instantiate() as BulkheadDoor
		door_s3.name = "VaultBulkhead"
		door_s3.persistent_id = &"s3_vault_door"
		door_s3.required_mechanism_ids = [&"s3_vault_sensor"]
		door_s3.auto_open_on_unlock = true
		door_s3.locked_hint_text = "Comporta do bunker selada — energize o Sensor de Pulso ao lado."
		door_s3.position = Vector2(720.0, 208.0)
		room_s3.entities_container.add_child(door_s3)

		var doc_s3: DataDocument = SCENE_DATA_DOCUMENT.instantiate() as DataDocument
		doc_s3.name = "BunkerDocument"
		doc_s3.document_id = &"doc_s3_doi_log"
		doc_s3.document_title = "Pendrive #01 — Registro Biológico de Alpha-5"
		doc_s3.document_doi = "10.48550/arXiv.2026.ALPHA5-DOC01"
		doc_s3.position = Vector2(752.0, 196.0)
		room_s3.entities_container.add_child(doc_s3)

		var terminal_s3: RSATerminal = SCENE_RSA_TERMINAL.instantiate() as RSATerminal
		terminal_s3.name = "RSATerminal"
		terminal_s3.persistent_id = &"s3_rsa_terminal"
		terminal_s3.initial_state = RSATerminal.TerminalState.ACTIVE
		terminal_s3.position = Vector2(792.0, 208.0)
		room_s3.entities_container.add_child(terminal_s3)


func _build_procgen_mockup_rooms() -> void:
	var room_cave: BaseRoom = _rooms_container.get_node_or_null(^"RoomProcCave") as BaseRoom
	var room_shaft: BaseRoom = _rooms_container.get_node_or_null(^"RoomProcShaft") as BaseRoom
	var room_surface: BaseRoom = _rooms_container.get_node_or_null(^"RoomProcSurface") as BaseRoom
	var room_ruins: BaseRoom = _rooms_container.get_node_or_null(^"RoomProcRuins") as BaseRoom

	for room: BaseRoom in [room_cave, room_shaft, room_surface, room_ruins]:
		if room == null:
			continue
		var initial_seed: int = GameState.get_room_seed(room.room_id)
		_proc_room_seeds[room.room_id] = initial_seed
		_populate_procgen_room(room, initial_seed)

	if room_cave != null:
		room_cave.configure_edge_transition(&"TransitionLeft", &"proc_ruins", Vector2.LEFT, &"entry_right", 20.0)
		room_cave.configure_edge_transition(&"TransitionRight", &"proc_shaft", Vector2.RIGHT, &"entry_top", 20.0)

	if room_shaft != null:
		room_shaft.configure_edge_transition(&"TransitionTop", &"proc_cave", Vector2.UP, &"entry_right", 20.0)
		room_shaft.configure_edge_transition(&"TransitionBottom", &"proc_surface", Vector2.DOWN, &"entry_left", 20.0)

	if room_surface != null:
		room_surface.configure_edge_transition(&"TransitionLeft", &"proc_shaft", Vector2.LEFT, &"entry_bottom", 20.0)
		room_surface.configure_edge_transition(&"TransitionRight", &"proc_ruins", Vector2.RIGHT, &"entry_left", 20.0)

	if room_ruins != null:
		room_ruins.configure_edge_transition(&"TransitionLeft", &"proc_surface", Vector2.LEFT, &"entry_right", 20.0)
		room_ruins.configure_edge_transition(&"TransitionRight", &"proc_cave", Vector2.RIGHT, &"entry_left", 20.0)


func _populate_procgen_room(room: BaseRoom, seed_val: int) -> ProcGenCore.ProcGenResult:
	_clear_room_entities(room)

	var result: ProcGenCore.ProcGenResult = null
	match room.room_id:
		&"proc_cave":
			result = CaveGenerator.generate(seed_val)
		&"proc_shaft":
			result = CaveGenerator.generate(seed_val, {"width_tiles": 27, "height_tiles": 45})
		&"proc_surface":
			result = SurfaceGenerator.generate(seed_val)
		&"proc_ruins":
			result = RuinsGenerator.generate(seed_val)
		_:
			return null

	ProcGenCore.apply_to_room(room, result)
	_sync_procgen_entry_spawns(room, result)
	_spawn_procgen_entities(room, result, seed_val)
	_proc_room_results[room.room_id] = result
	return result


func _clear_room_entities(room: BaseRoom) -> void:
	for child: Node in room.entities_container.get_children():
		room.entities_container.remove_child(child)
		child.queue_free()


func _sync_procgen_entry_spawns(room: BaseRoom, result: ProcGenCore.ProcGenResult) -> void:
	for edge_key_var: Variant in result.entry_zones.keys():
		var edge_name: String = String(edge_key_var)
		var ez: Dictionary = result.entry_zones[edge_key_var]
		var anchor_cell: Vector2i = ez.get("anchor_cell", Vector2i.ZERO)
		var marker_name: String = "entry_%s" % edge_name
		var marker: Marker2D = room.spawn_points_container.get_node_or_null(NodePath(marker_name)) as Marker2D
		if marker == null:
			marker = Marker2D.new()
			marker.name = marker_name
			room.spawn_points_container.add_child(marker)
		marker.position = ProcGenCore.cell_to_feet_px(anchor_cell)


func _spawn_procgen_entities(room: BaseRoom, result: ProcGenCore.ProcGenResult, seed_val: int) -> void:
	var styles: Array[MobMedium.AttackStyle] = [
		MobMedium.AttackStyle.MELEE,
		MobMedium.AttackStyle.RANGED,
		MobMedium.AttackStyle.HYBRID,
	]
	for idx: int in range(result.mob_spawns.size()):
		var pos: Vector2 = result.mob_spawns[idx]
		var mob_seed: int = seed_val ^ ((idx + 1) * 7919)
		if room.room_id == &"proc_shaft" or (idx % 2 == 0):
			_spawn_mob_small(room, StringName("ProcMobSmall_%d" % idx), pos, mob_seed)
		else:
			var style: MobMedium.AttackStyle = styles[posmod(idx, styles.size())]
			_spawn_mob_medium(room, StringName("ProcMobMedium_%d" % idx), pos, mob_seed, style)

	if result.quantum_key_spawn.is_finite():
		var qkey: QuantumKey = SCENE_QUANTUM_KEY.instantiate() as QuantumKey
		qkey.name = "ProcQuantumKey"
		qkey.persistent_id = &"proc_ruins_quantum_key"
		qkey.position = result.quantum_key_spawn
		room.entities_container.add_child(qkey)

	for idx: int in range(result.interactable_spawns.size()):
		var ipos: Vector2 = result.interactable_spawns[idx]
		if idx == 0:
			var sign_node: WarningSign = SCENE_WARNING_SIGN.instantiate() as WarningSign
			sign_node.name = "ProcWarningSign"
			sign_node.persistent_id = StringName("%s_sign_%d" % [String(room.room_id), seed_val])
			sign_node.warning_title = "SETOR PROCGEN: %s" % String(room.room_id).to_upper()
			sign_node.guide_warning_text = "SETOR PROCEDURAL %s (SEED %d). Pressione [R] para gerar nova variacao." % [
				String(room.room_id).to_upper(),
				seed_val,
			]
			sign_node.position = ipos
			room.entities_container.add_child(sign_node)
		elif idx == 1:
			if room.room_id == &"proc_cave" or room.room_id == &"proc_surface":
				var mem_node: FalseMemory = SCENE_FALSE_MEMORY.instantiate() as FalseMemory
				mem_node.name = "ProcFalseMemory"
				mem_node.memory_id = StringName("mem_%s_%d" % [String(room.room_id), seed_val])
				mem_node.memory_text = "Registro Procedural (%s | seed %d): anomalia mapeada com sucesso." % [
					String(room.room_id),
					seed_val,
				]
				mem_node.position = ipos + Vector2(0.0, -12.0)
				room.entities_container.add_child(mem_node)
			else:
				var doc_node: DataDocument = SCENE_DATA_DOCUMENT.instantiate() as DataDocument
				doc_node.name = "ProcDataDocument"
				doc_node.document_id = StringName("doc_%s_%d" % [String(room.room_id), seed_val])
				doc_node.document_title = "Log Procedural — %s (seed %d)" % [String(room.room_id), seed_val]
				doc_node.document_doi = "10.48550/arXiv.2026.ALPHA5-PROC"
				doc_node.position = ipos + Vector2(0.0, -12.0)
				room.entities_container.add_child(doc_node)
		elif idx == 2:
			if room.room_id == &"proc_surface":
				var lever: SwitchLever = SCENE_SWITCH_LEVER.instantiate() as SwitchLever
				lever.name = "ProcSwitchLever"
				lever.mechanism_id = StringName("mech_%s_%d" % [String(room.room_id), seed_val])
				lever.position = ipos
				room.entities_container.add_child(lever)
			else:
				var sensor: PulseSensor = SCENE_PULSE_SENSOR.instantiate() as PulseSensor
				sensor.name = "ProcPulseSensor"
				sensor.mechanism_id = StringName("sensor_%s_%d" % [String(room.room_id), seed_val])
				sensor.latched = true
				sensor.position = ipos + Vector2(0.0, -24.0)
				room.entities_container.add_child(sensor)


func _reseed_active_procgen_room() -> void:
	if _active_room == null or not _active_room.use_procedural_gen:
		return
	if _camera.is_transitioning() or (_transition_curtain != null and _transition_curtain.is_active()):
		return
	if GuideManager.current_mode == GuideManager.GuideMode.HOSTILE:
		return

	var cur_seed: int = GameState.get_room_seed(_active_room.room_id)
	var next_seed: int = int((cur_seed * 1664525 + 1013904223) & 0x7FFFFFFF)
	if next_seed == cur_seed:
		next_seed += 1
	GameState.set_room_seed(_active_room.room_id, next_seed)
	_proc_room_seeds[_active_room.room_id] = next_seed

	_populate_procgen_room(_active_room, next_seed)
	_player.global_position = _active_room.get_spawn_position(&"default")
	_player.velocity = Vector2.ZERO

	_camera.set_static_framing(_active_room.uses_static_camera())
	_camera.request_instant_next_snap()
	_sector_parallax.set_pending_foreground_profile(
		_active_room.has_foreground,
		_active_room.get_effective_fg_profile()
	)
	_sync_rain_exposure()
	GameState.set_current_room(
		_active_room.room_id,
		_active_room.sector,
		_active_room.get_world_bounds()
	)
	_sector_parallax.sync_to_camera()
	_last_event_log = "ProcGen %s re-seeded -> %d" % [String(_active_room.room_id), next_seed]
	SaveManager.request_autosave(&"room_reseed")


func _spawn_mob_small(room: BaseRoom, mob_name: StringName, pos: Vector2, mob_seed: int) -> void:
	var mob: MobSmall = SCENE_MOB_SMALL.instantiate() as MobSmall
	mob.name = mob_name
	mob.position = pos
	mob.appearance_seed = mob_seed
	room.entities_container.add_child(mob)


func _spawn_mob_medium(
	room: BaseRoom,
	mob_name: StringName,
	pos: Vector2,
	mob_seed: int,
	style: MobMedium.AttackStyle
) -> void:
	var mob: MobMedium = SCENE_MOB_MEDIUM.instantiate() as MobMedium
	mob.name = mob_name
	mob.position = pos
	mob.appearance_seed = mob_seed
	mob.attack_style = style
	room.entities_container.add_child(mob)


func _append_rect_cells(
	cells: Array[Vector2i],
	origin_x: int,
	origin_y: int,
	width: int,
	height: int
) -> void:
	for x: int in range(origin_x, origin_x + width):
		for y: int in range(origin_y, origin_y + height):
			cells.append(Vector2i(x, y))


func _on_room_transition_triggered(
	from_room: BaseRoom,
	transition: RoomTransition,
	player_body: Node2D
) -> void:
	if _transition_cooldown > 0.0 or _camera.is_transitioning() or (_transition_curtain != null and _transition_curtain.is_active()):
		return
	if GuideManager.current_mode == GuideManager.GuideMode.HOSTILE:
		return
	if from_room != _active_room:
		return

	var target_room: BaseRoom = _rooms.get(transition.target_room_id, null) as BaseRoom
	if target_room == null:
		return

	var dest_pos: Vector2 = _compute_transition_destination(target_room, transition, player_body.global_position)
	_transition_cooldown = transition_cooldown_sec
	_enter_room(target_room, dest_pos, false)


func _enter_room(
	target_room: BaseRoom,
	player_global_pos: Vector2,
	instant_camera: bool,
	allow_autosave: bool = true
) -> void:
	if instant_camera or _transition_curtain == null:
		_commit_room_switch(target_room, player_global_pos, instant_camera)
		if allow_autosave:
			SaveManager.request_autosave(&"room_transition")
		return

	var residual_vx: float = clampf(_player.velocity.x * 0.35, -45.0, 45.0)
	_player.set_transition_frozen(true)
	_transition_curtain.play_transition(
		func() -> void:
			_commit_room_switch(target_room, player_global_pos, true)
			_player.velocity = Vector2(residual_vx, 0.0),
		func() -> void:
			_player.set_transition_frozen(false)
			_transition_cooldown = transition_cooldown_sec
			if allow_autosave:
				SaveManager.request_autosave(&"room_transition")
	)


func _commit_room_switch(
	target_room: BaseRoom,
	player_global_pos: Vector2,
	instant_camera: bool
) -> void:
	if _active_room != null and _active_room != target_room:
		_active_room.set_room_active(false)

	_active_room = target_room
	_active_room.set_room_active(true)
	_hostile_controller.set_active_room(_active_room)
	_player.global_position = player_global_pos
	if not instant_camera:
		_player.set_transition_frozen(true)

	_camera.set_static_framing(_active_room.uses_static_camera())
	if instant_camera:
		_camera.request_instant_next_snap()
	_sector_parallax.set_pending_foreground_profile(
		_active_room.has_foreground,
		_active_room.get_effective_fg_profile()
	)

	_sync_rain_exposure()
	GameState.set_current_room(
		_active_room.room_id,
		_active_room.sector,
		_active_room.get_world_bounds()
	)
	_sector_parallax.sync_to_camera()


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
	if _transition_curtain != null and _transition_curtain.is_active():
		return
	_player.set_transition_frozen(false)


func _on_rain_state_changed(_is_raining: bool) -> void:
	_sync_rain_exposure()


func _sync_rain_exposure() -> void:
	if _active_room == null:
		_player.is_exposed_to_rain = false
		_weather_controller.set_sheltered(true)
		return
	_player.is_exposed_to_rain = TimeManager.is_raining and not _active_room.is_sheltered
	_weather_controller.set_sheltered(_active_room.is_sheltered)


func _on_player_died(_cause: StringName) -> void:
	var timer: SceneTreeTimer = get_tree().create_timer(respawn_delay_sec)
	timer.timeout.connect(_respawn_player_in_active_room)


func _respawn_player_in_active_room() -> void:
	if not is_instance_valid(_player) or _active_room == null:
		return
	var spawn_pos: Vector2 = _active_room.get_spawn_position(&"default")
	_player.respawn_at(spawn_pos)
	if _hostile_controller.is_encounter_active():
		_hostile_controller.reposition_boxes_safely_away_from(spawn_pos)


func _on_player_health_changed(current_hp: float, max_hp: float) -> void:
	_latest_hp = current_hp
	_latest_max_hp = max_hp


func _on_player_stamina_changed(current_stamina: float, max_stamina: float) -> void:
	_latest_stamina = current_stamina
	_latest_max_stamina = max_stamina


func _on_interaction_prompt_changed(is_visible: bool, prompt_text: String) -> void:
	_active_prompt_text = prompt_text if is_visible else ""


func _on_false_memory_collected(memory_id: StringName, total_collected: int) -> void:
	_last_event_log = "Memory %s collected (%d)" % [String(memory_id), total_collected]


func _on_quantum_key_acquired() -> void:
	_last_event_log = "Quantum Key acquired!"


func _on_document_collected(_doc_id: StringName, title: String, doi: String, _total: int) -> void:
	_last_event_log = "Doc: %s [DOI: %s]" % [title, doi]


func _on_rsa_terminal_interacted(_terminal_id: StringName, state: StringName, has_key: bool) -> void:
	if state == &"decrypted":
		_last_event_log = "RSA Terminal DECRYPTED (truth_discovered=true)"
	elif not has_key:
		_last_event_log = "RSA Terminal LOCKED (Quantum Key required)"


func _on_guide_message_requested(text: String, _msg_type: GuideManager.MessageType, _duration: float) -> void:
	_last_event_log = text


func _update_debug_hud() -> void:
	var room_name: String = String(_active_room.room_id) if _active_room != null else "none"
	var seed_suffix: String = ""
	if _active_room != null and _active_room.use_procedural_gen:
		seed_suffix = " (seed=%d)" % int(_proc_room_seeds.get(_active_room.room_id, 0))
	var hazard_label: String = "WATER!" if _player.is_in_water() else ("RAIN!" if _player.is_taking_rain_damage() else ("SHELTER" if _player.is_exposed_to_rain else "DRY"))
	var anim_name: String = String(_player.get_current_animation_name())
	var key_label: String = "YES" if GameState.has_quantum_key else "NO"
	var truth_label: String = "YES" if GameState.truth_discovered else "NO"
	var prompt_line: String = ("  |  Focus: %s" % _active_prompt_text) if not _active_prompt_text.is_empty() else ""
	var event_line: String = ("\nLog: %s" % _last_event_log) if not _last_event_log.is_empty() else ""
	_debug_label.text = (
		"Sector: %s%s  |  Climate: %s  |  Anim: %s  |  HP: %.0f/%.0f  |  Env: %s  |  Conv: %d  |  Mem: %d  Key: %s  Doc: %d  Truth: %s%s\n"
		+ "[A/D] Walk  [Shift] Run  [Space/W] Jump  [E] Interact  [F/LMB] Pulse  [Q] Ask  [B] Boss  [P] Proj  |  [1] Day [2] Night [3] Fim 3 [Tab] Sector [R] Re-seed [F3] Debug%s"
	) % [
		room_name,
		seed_suffix,
		_sector_parallax.current_climate_label,
		anim_name,
		_latest_hp,
		_latest_max_hp,
		hazard_label,
		GameState.mobs_converted,
		GameState.collected_memories.size(),
		key_label,
		GameState.get_collected_document_count(),
		truth_label,
		prompt_line,
		event_line,
	]
