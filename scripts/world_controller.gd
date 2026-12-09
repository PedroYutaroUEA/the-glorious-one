class_name WorldController
extends Node2D

const TS_SECTOR_1: TileSet = preload("res://world/tileset_sector1.tres")
const TS_SECTOR_2: TileSet = preload("res://world/tileset_sector2.tres")
const TS_SECTOR_3: TileSet = preload("res://world/tileset_sector3.tres")
const SCENE_LASER_SENTRY: PackedScene = preload("res://entities/hazards/laser_sentry.tscn")
const SCENE_TRACKING_SENTRY: PackedScene = preload("res://entities/hazards/tracking_laser_sentry.tscn")
const SCENE_MOB_PROJECTILE: PackedScene = preload("res://entities/hazards/mob_projectile.tscn")
const SCENE_WATER_DRIP: PackedScene = preload("res://entities/hazards/water_drip_hazard.tscn")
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
const SCENE_COMPLEMENTARY_KEY: PackedScene = preload("res://entities/collectibles/complementary_key.tscn")
const SCENE_ACCESS_MODULE: PackedScene = preload("res://entities/collectibles/access_module.tscn")
const SCENE_ROOT_CARD: PackedScene = preload("res://entities/collectibles/root_card.tscn")
const SCENE_RESTORE_DRIVE: PackedScene = preload("res://entities/collectibles/restore_drive.tscn")
const SCENE_DATA_DOCUMENT: PackedScene = preload("res://entities/collectibles/data_document.tscn")
const SCENE_NARRATIVE_RELIC: PackedScene = preload("res://entities/collectibles/narrative_relic.tscn")
const SCENE_TRANSITION_CURTAIN: PackedScene = preload("res://ui/transition_curtain.tscn")
const SCENE_ROOM_PORTAL: PackedScene = preload("res://entities/interactables/room_portal.tscn")
const TEX_NEXUS_BRIDGE_TILE: Texture2D = preload("res://assets/sprites/interactables/nexus_bridge_tile.png")
const TEX_RELIC_DRAWING_ART: Texture2D = preload("res://assets/sprites/ui/relic_art_drawing.png")
const TEX_MOB_SMALL_BODY_1: Texture2D = preload("res://assets/sprites/mobs/mob_small_body_01.png")
const TEX_MOB_SMALL_HEAD_1: Texture2D = preload("res://assets/sprites/mobs/mob_small_head_01.png")
const TEX_MOB_MEDIUM_BODY_1: Texture2D = preload("res://assets/sprites/mobs/mob_medium_body_01.png")
const TEX_MOB_MEDIUM_HEAD_1: Texture2D = preload("res://assets/sprites/mobs/mob_medium_head_01.png")
const TEX_DUST_PARTICLE: Texture2D = preload("res://assets/sprites/weather/underground_dust.png")
const DEV_MODE_ENABLED: bool = false
const SURFACE_QUOTA_ROOM_IDS: Array[StringName] = [
	&"s1_shaft",
	&"s2_surface_west",
	&"s2_surface_central",
	&"s2_surface_east",
	&"s2_surface_outpost",
	&"s2_ruins_detour",
	&"s2_ruins_depths",
]

@export var initial_room_id: StringName = &"s1_capsule"
@export var transition_cooldown_sec: float = 0.22
@export var respawn_delay_sec: float = 0.6

@onready var _sector_parallax: SectorParallax = $SectorParallax
@onready var _weather_controller: WeatherController = $WeatherController
@onready var _guide_overlay: GuideOverlay = $GuideOverlay
@onready var _guide_director: GuideDirector = $GuideDirector
@onready var _hostile_controller: HostileEncounterController = $HostileEncounterController
@onready var _relic_inspect_screen: RelicInspectScreen = $RelicInspectScreen
@onready var _rsa_screen: RSATerminalScreen = $RSATerminalScreen
@onready var _nexus_screen: NexusTerminalScreen = $NexusTerminalScreen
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
	&"s1_capsule",
	&"s1_cave",
	&"s1_shaft",
	&"s2_surface_west",
	&"s2_surface_central",
	&"s2_surface_east",
	&"s2_surface_outpost",
	&"s2_abyss_precipice",
	&"s3_nexus_shaft",
	&"s3_nexus_corridor",
	&"s3_nexus_chamber",
	&"s2_ruins_detour",
	&"s2_ruins_depths",
	&"s2_truth_sanctuary",
	&"s3_bunker_corridor",
	&"s3_bunker_vault",
	&"s3_upper_bunker",
	&"s3_audit_vault",
]
var _proc_room_seeds: Dictionary = {}
var _proc_room_results: Dictionary = {}
var _active_room: BaseRoom = null
var _transition_cooldown: float = 0.0
var _debug_overlay_user_enabled: bool = false
var _abyss_shutdown_in_progress: bool = false
var _abyss_fade_tween: Tween = null
var _latest_hp: float = 100.0
var _latest_max_hp: float = 100.0
var _latest_stamina: float = 100.0
var _latest_max_stamina: float = 100.0
var _latest_pulse_energy: float = 100.0
var _latest_max_pulse_energy: float = 100.0
var _latest_pulse_locked: bool = false
var _active_prompt_text: String = ""
var _last_event_log: String = ""


func _ready() -> void:
	SaveManager.register_world_controller(self)
	_debug_overlay_user_enabled = SaveManager.debug_canvas_enabled
	_sync_debug_canvas_visibility()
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
	_build_campaign_rooms()
	_register_rooms()
	_spawn_all_dropped_items()
	_refresh_surface_mob_quota()
	_refresh_required_doi_registry()

	_camera.follow_target = _player
	_camera.transition_finished.connect(_on_camera_transition_finished)
	_hostile_controller.bind_context(_player, _ending_screen)
	_hostile_controller.encounter_started.connect(_on_hostile_encounter_started)
	if _pause_menu != null:
		_pause_menu.bind_modal_blockers(
			_rsa_screen,
			_ending_screen,
			_unified_ending_screen,
			_transition_curtain,
			_relic_inspect_screen,
			_nexus_screen
		)
	if _rsa_screen != null:
		_rsa_screen.terminal_opened.connect(_on_modal_overlay_toggled)
		_rsa_screen.terminal_closed.connect(_on_modal_overlay_toggled)
	if _nexus_screen != null:
		_nexus_screen.terminal_opened.connect(_on_nexus_overlay_opened)
		_nexus_screen.terminal_closed.connect(_on_nexus_overlay_closed)
		_nexus_screen.betrayal_sequence_finished.connect(_on_nexus_betrayal_sequence_finished)
		_nexus_screen.restoration_completed_confirmed.connect(_on_nexus_restoration_completed_confirmed)
	if _relic_inspect_screen != null:
		_relic_inspect_screen.inspect_opened.connect(_on_inspect_overlay_opened)
		_relic_inspect_screen.inspect_closed.connect(_on_inspect_overlay_closed)
	if _unified_ending_screen != null:
		_unified_ending_screen.ending_shown.connect(_on_unified_ending_shown)
	GameState.nexus_bridge_state_changed.connect(_on_nexus_bridge_state_changed)
	TimeManager.start_cycle()
	GameState.player_died.connect(_on_player_died)
	GameState.player_health_changed.connect(_on_player_health_changed)
	GameState.player_stamina_changed.connect(_on_player_stamina_changed)
	GameState.player_pulse_energy_changed.connect(_on_player_pulse_energy_changed)
	GameState.interaction_prompt_changed.connect(_on_interaction_prompt_changed)
	GameState.false_memory_collected.connect(_on_false_memory_collected)
	GameState.quantum_key_acquired.connect(_on_quantum_key_acquired)
	GameState.document_collected.connect(_on_document_collected)
	GameState.item_dropped.connect(_on_item_dropped)
	GameState.room_portal_requested.connect(_on_room_portal_requested)
	GameState.rsa_terminal_interacted.connect(_on_rsa_terminal_interacted)
	GameState.ending_triggered.connect(_on_ending_triggered)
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
		_enter_room(start_room, target_spawn_pos, true, false, not is_continuing)

	if is_continuing:
		_finalize_continue_post_build(pending_save)
		if _guide_director != null:
			_guide_director.set_suppress_room_events(false)
		SaveManager.set_suppress_autosave(false)

	LoadingScreen.call_deferred(&"hide_loading")


func _exit_tree() -> void:
	if _abyss_fade_tween != null and _abyss_fade_tween.is_valid():
		_abyss_fade_tween.kill()
	GameState.is_ending_sequence_active = false
	if (
		GameState.active_ending == GameState.EndingType.SHUTDOWN
		or GameState.active_ending == GameState.EndingType.OBEDIENCE
	):
		SaveManager.set_suppress_autosave(false)
	SaveManager.unregister_world_controller(self)
	if SaveManager.settings_changed.is_connected(_on_settings_changed):
		SaveManager.settings_changed.disconnect(_on_settings_changed)


func _on_settings_changed() -> void:
	_debug_overlay_user_enabled = SaveManager.debug_canvas_enabled
	_sync_debug_canvas_visibility()


func _sync_debug_canvas_visibility() -> void:
	if _debug_canvas == null or not is_instance_valid(_debug_canvas):
		return
	var crt_open: bool = _rsa_screen != null and is_instance_valid(_rsa_screen) and _rsa_screen.is_terminal_open()
	var nexus_open: bool = _nexus_screen != null and is_instance_valid(_nexus_screen) and _nexus_screen.is_terminal_open()
	var inspect_open: bool = _relic_inspect_screen != null and is_instance_valid(_relic_inspect_screen) and _relic_inspect_screen.is_inspect_open()
	_debug_canvas.visible = _debug_overlay_user_enabled and not crt_open and not nexus_open and not inspect_open


func _on_modal_overlay_toggled(_flag: bool) -> void:
	_sync_debug_canvas_visibility()


func _on_nexus_overlay_opened() -> void:
	_sync_debug_canvas_visibility()


func _on_nexus_overlay_closed() -> void:
	_sync_debug_canvas_visibility()


func _on_nexus_betrayal_sequence_finished() -> void:
	var room_corr: BaseRoom = _rooms.get(&"s3_nexus_corridor", null) as BaseRoom
	if room_corr != null and _player != null:
		var dest_pos: Vector2 = room_corr.get_spawn_position(&"boss_entry")
		_commit_room_switch(room_corr, dest_pos, true)
		_player.set_transition_frozen(false)
		_player.velocity = Vector2.ZERO
		_player.facing_direction = -1
	if not GuideManager.is_terminated and _player != null:
		GuideManager.trigger_hostile_mode(_player.global_position)


func _on_nexus_restoration_completed_confirmed() -> void:
	if _ending_screen != null and not _ending_screen.is_crash_visible():
		_ending_screen.present_critical_crash_ending()


func _on_inspect_overlay_opened(_relic_id: StringName) -> void:
	_sync_debug_canvas_visibility()


func _on_inspect_overlay_closed() -> void:
	_sync_debug_canvas_visibility()


func _on_unified_ending_shown(_ending_type: GameState.EndingType) -> void:
	_sync_debug_canvas_visibility()
	if _transition_curtain != null and is_instance_valid(_transition_curtain) and not _transition_curtain.is_active():
		_transition_curtain.curtain_rect.modulate.a = 0.0
		_transition_curtain.curtain_rect.visible = false


func _on_nexus_bridge_state_changed(_extended: bool) -> void:
	var room_abyss: BaseRoom = _rooms.get(&"s2_abyss_precipice", null) as BaseRoom
	if room_abyss != null:
		_sync_abyss_nexus_bridge(room_abyss)
	if _active_room != null:
		GameState.set_active_no_drop_rects(_active_room.get_no_drop_world_rects())


func _finalize_continue_post_build(save_data: Dictionary) -> void:
	# Defensive policy: Continue never reloads frozen into Ending 1 or Ending 2.
	if (
		GameState.active_ending == GameState.EndingType.SHUTDOWN
		or GameState.active_ending == GameState.EndingType.OBEDIENCE
	):
		GameState.active_ending = GameState.EndingType.NONE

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
	GameState.sync_selection_after_load()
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


func _disable_all_sentries_permanently() -> void:
	for room_val: Variant in _rooms.values():
		var room: BaseRoom = room_val as BaseRoom
		if room == null or room.entities_container == null:
			continue
		for child: Node in room.entities_container.get_children():
			if child.is_in_group(&"laser_sentries") and child.has_method(&"set_permanently_disabled"):
				child.call(&"set_permanently_disabled", true)


func _on_hostile_encounter_started(_core_box: HostileDialogBox) -> void:
	SaveManager.request_autosave(&"bossfight_started")


func _on_ending_triggered(ending: GameState.EndingType) -> void:
	if ending == GameState.EndingType.SHUTDOWN or ending == GameState.EndingType.OBEDIENCE:
		# Preserve pre-ending checkpoint on disk (N-1 mobs for Ending 2, alive checkpoint for Ending 1).
		SaveManager.set_suppress_autosave(true)
		if _unified_ending_screen != null and not _unified_ending_screen.is_ending_active():
			_unified_ending_screen.present_ending(ending)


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
			if dev_mode_enabled:
				_sector_parallax.set_preview_climate(1)
				_guide_overlay.set_preview_climate(1)
				get_tree().call_group(&"mobs", &"set_preview_climate", 1)
		KEY_2:
			if dev_mode_enabled:
				_sector_parallax.set_preview_climate(2)
				_guide_overlay.set_preview_climate(2)
				get_tree().call_group(&"mobs", &"set_preview_climate", 2)
		KEY_3:
			if dev_mode_enabled:
				_sector_parallax.set_preview_climate(3)
				_guide_overlay.set_preview_climate(3)
				get_tree().call_group(&"mobs", &"set_preview_climate", 3)
		KEY_P:
			if dev_mode_enabled:
				spawn_test_projectile()
		KEY_Q:
			_guide_director.ask_next_hard_question()
		KEY_B:
			if dev_mode_enabled and not GuideManager.is_terminated and GuideManager.current_mode != GuideManager.GuideMode.HOSTILE:
				GuideManager.trigger_hostile_mode(_player.global_position)
		KEY_F3:
			_debug_overlay_user_enabled = not _debug_overlay_user_enabled
			_sync_debug_canvas_visibility()
		KEY_R:
			if dev_mode_enabled:
				_reseed_active_procgen_room()
		KEY_TAB:
			if dev_mode_enabled:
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


func _build_campaign_rooms() -> void:
	var room_capsule: BaseRoom = _rooms_container.get_node_or_null(^"RoomS1Capsule") as BaseRoom
	var room_cave: BaseRoom = _rooms_container.get_node_or_null(^"RoomS1Cave") as BaseRoom
	var room_shaft: BaseRoom = _rooms_container.get_node_or_null(^"RoomS1Shaft") as BaseRoom
	var room_surf_w: BaseRoom = _rooms_container.get_node_or_null(^"RoomS2SurfaceWest") as BaseRoom
	var room_surf_c: BaseRoom = _rooms_container.get_node_or_null(^"RoomS2SurfaceCentral") as BaseRoom
	var room_surf_e: BaseRoom = _rooms_container.get_node_or_null(^"RoomS2SurfaceEast") as BaseRoom
	var room_outpost: BaseRoom = _rooms_container.get_node_or_null(^"RoomS2SurfaceOutpost") as BaseRoom
	var room_ruins: BaseRoom = _rooms_container.get_node_or_null(^"RoomS2RuinsDetour") as BaseRoom
	var room_depths: BaseRoom = _rooms_container.get_node_or_null(^"RoomS2RuinsDepths") as BaseRoom
	var room_truth: BaseRoom = _rooms_container.get_node_or_null(^"RoomS2TruthSanctuary") as BaseRoom
	var room_abyss: BaseRoom = _rooms_container.get_node_or_null(^"RoomS2AbyssPrecipice") as BaseRoom
	var room_corridor: BaseRoom = _rooms_container.get_node_or_null(^"RoomS3BunkerCorridor") as BaseRoom
	var room_bunker: BaseRoom = _rooms_container.get_node_or_null(^"RoomS3BunkerVault") as BaseRoom
	var room_upper: BaseRoom = _rooms_container.get_node_or_null(^"RoomS3UpperBunker") as BaseRoom
	var room_audit: BaseRoom = _rooms_container.get_node_or_null(^"RoomS3AuditVault") as BaseRoom
	var room_nexus_shaft: BaseRoom = _rooms_container.get_node_or_null(^"RoomS3NexusShaft") as BaseRoom
	var room_nexus_corr: BaseRoom = _rooms_container.get_node_or_null(^"RoomS3NexusCorridor") as BaseRoom
	var room_nexus_chamber: BaseRoom = _rooms_container.get_node_or_null(^"RoomS3NexusChamber") as BaseRoom

	if room_capsule != null:
		_build_s1_capsule(room_capsule)

	if room_outpost != null:
		_build_s2_surface_outpost(room_outpost)

	if room_truth != null:
		_build_s2_truth_sanctuary(room_truth)

	if room_abyss != null:
		_build_s2_abyss_precipice(room_abyss)

	if room_corridor != null:
		_build_s3_bunker_corridor(room_corridor)

	if room_bunker != null:
		_build_s3_bunker_vault(room_bunker)

	if room_upper != null:
		_build_s3_upper_bunker(room_upper)

	if room_audit != null:
		_build_s3_audit_vault(room_audit)

	if room_nexus_shaft != null:
		_build_s3_nexus_shaft(room_nexus_shaft)

	if room_nexus_corr != null:
		_build_s3_nexus_corridor(room_nexus_corr)

	if room_nexus_chamber != null:
		_build_s3_nexus_chamber(room_nexus_chamber)

	for proc_room: BaseRoom in [room_cave, room_shaft, room_surf_w, room_surf_c, room_surf_e, room_ruins, room_depths]:
		if proc_room == null:
			continue
		var initial_seed: int = GameState.get_room_seed(proc_room.room_id)
		_proc_room_seeds[proc_room.room_id] = initial_seed
		_populate_procgen_room(proc_room, initial_seed)

	# Wire geographically coherent 11-room campaign graph across 3 vertical strata:
	# Stratum 1 (Surface West -> Central -> East -> Outpost): strict Guide route (100% Ending 2 quota) + AccessModule.
	# Stratum 2 (Underground Capsule -> Cave -> Shaft, plus ground hatch [E] PortalDetour -> Ruins -> Depths).
	# Stratum 3 (Deep Bunker Corridor [requires AccessModule] -> Vault [RSA requires QuantumKey + Pendrive DOI]).
	if room_capsule != null:
		room_capsule.configure_edge_transition(&"TransitionRight", &"s1_cave", Vector2.RIGHT, &"entry_left", 20.0)

	if room_cave != null:
		room_cave.configure_edge_transition(&"TransitionLeft", &"s1_capsule", Vector2.LEFT, &"entry_right", 20.0)
		room_cave.configure_edge_transition(&"TransitionRight", &"s1_shaft", Vector2.RIGHT, &"entry_left", 20.0)

	if room_shaft != null:
		room_shaft.configure_edge_transition(&"TransitionLeft", &"s1_cave", Vector2.LEFT, &"entry_right", 20.0)
		room_shaft.configure_edge_transition(&"TransitionTop", &"s2_surface_west", Vector2.UP, &"entry_left", 20.0)

	if room_surf_w != null:
		room_surf_w.configure_edge_transition(&"TransitionLeft", &"s1_shaft", Vector2.LEFT, &"entry_top", 20.0)
		room_surf_w.configure_edge_transition(&"TransitionRight", &"s2_surface_central", Vector2.RIGHT, &"entry_left", 20.0)

	if room_surf_c != null:
		room_surf_c.configure_edge_transition(&"TransitionLeft", &"s2_surface_west", Vector2.LEFT, &"entry_right", 20.0)
		room_surf_c.configure_edge_transition(&"TransitionRight", &"s2_surface_east", Vector2.RIGHT, &"entry_left", 20.0)

	if room_surf_e != null:
		room_surf_e.configure_edge_transition(&"TransitionLeft", &"s2_surface_central", Vector2.LEFT, &"entry_right", 20.0)
		room_surf_e.configure_edge_transition(&"TransitionRight", &"s2_surface_outpost", Vector2.RIGHT, &"entry_left", 20.0)

	if room_outpost != null:
		room_outpost.configure_edge_transition(&"TransitionLeft", &"s2_surface_east", Vector2.LEFT, &"entry_right", 20.0)
		room_outpost.configure_edge_transition(&"TransitionRight", &"s2_abyss_precipice", Vector2.RIGHT, &"entry_left", 20.0)

	if room_abyss != null:
		room_abyss.configure_edge_transition(&"TransitionLeft", &"s2_surface_outpost", Vector2.LEFT, &"entry_right", 20.0)
		room_abyss.configure_edge_transition(&"TransitionRight", &"s3_nexus_shaft", Vector2.RIGHT, &"entry_left", 20.0)

	if room_nexus_shaft != null:
		room_nexus_shaft.configure_edge_transition(&"TransitionLeft", &"s2_abyss_precipice", Vector2.LEFT, &"entry_right", 20.0)
		room_nexus_shaft.configure_edge_transition(&"TransitionRight", &"s3_nexus_corridor", Vector2.RIGHT, &"entry_left", 20.0)

	if room_nexus_corr != null:
		room_nexus_corr.configure_edge_transition(&"TransitionLeft", &"s3_nexus_shaft", Vector2.LEFT, &"entry_right", 20.0)

	if room_nexus_chamber != null:
		room_nexus_chamber.configure_edge_transition(&"TransitionLeft", &"s3_nexus_corridor", Vector2.LEFT, &"entry_right", 20.0)

	if room_ruins != null:
		room_ruins.configure_edge_transition(&"TransitionLeft", &"s2_surface_central", Vector2.LEFT, &"entry_detour", 20.0)
		room_ruins.configure_edge_transition(&"TransitionRight", &"s2_ruins_depths", Vector2.RIGHT, &"entry_left", 20.0)

	if room_depths != null:
		room_depths.configure_edge_transition(&"TransitionLeft", &"s2_ruins_detour", Vector2.LEFT, &"entry_right", 20.0)
		room_depths.configure_edge_transition(&"TransitionRight", &"s2_truth_sanctuary", Vector2.RIGHT, &"entry_left", 20.0)

	if room_truth != null:
		room_truth.configure_edge_transition(&"TransitionLeft", &"s2_ruins_depths", Vector2.LEFT, &"entry_right", 20.0)

	if room_corridor != null:
		room_corridor.configure_edge_transition(&"TransitionLeft", &"s2_ruins_depths", Vector2.LEFT, &"entry_bunker", 20.0)
		room_corridor.configure_edge_transition(&"TransitionRight", &"s3_bunker_vault", Vector2.RIGHT, &"entry_left", 20.0)

	if room_bunker != null:
		room_bunker.configure_edge_transition(&"TransitionLeft", &"s3_bunker_corridor", Vector2.LEFT, &"entry_right", 20.0)

	if room_upper != null:
		room_upper.configure_edge_transition(&"TransitionLeft", &"s2_surface_west", Vector2.LEFT, &"entry_upper_bunker", 20.0)
		room_upper.configure_edge_transition(&"TransitionRight", &"s3_audit_vault", Vector2.RIGHT, &"entry_left", 20.0)

	if room_audit != null:
		room_audit.configure_edge_transition(&"TransitionLeft", &"s3_upper_bunker", Vector2.LEFT, &"entry_right", 20.0)


func _build_s1_capsule(room: BaseRoom) -> void:
	room.set_terrain_tileset(TS_SECTOR_1)
	var cells: Array[Vector2i] = []
	_append_rect_cells(cells, 0, 0, 27, 2)    # Ceiling
	_append_rect_cells(cells, 0, 2, 2, 11)    # Left wall
	_append_rect_cells(cells, 25, 2, 2, 7)    # Right wall above doorway (y=9..12 open)
	_append_rect_cells(cells, 0, 13, 27, 2)   # Floor
	room.paint_terrain_cells(cells)

	room.paint_one_way_platform(Vector2i(5, 11), 4)
	room.paint_one_way_platform(Vector2i(12, 9), 8)

	for pipe_y: int in range(2, 13):
		room.paint_decorative_tile(Vector2i(4, pipe_y), 0)
		room.paint_decorative_tile(Vector2i(22, pipe_y), 2)
	room.paint_decorative_tile(Vector2i(9, 5), 1)
	room.paint_decorative_tile(Vector2i(16, 5), 1)

	room.set_spawn_point(&"default", Vector2(96.0, 208.0))
	room.set_spawn_point(&"entry_right", Vector2(352.0, 208.0))

	var capsule: WakeCapsule = SCENE_WAKE_CAPSULE.instantiate() as WakeCapsule
	capsule.name = "WakeCapsule"
	capsule.persistent_id = &"s1_wake_capsule"
	capsule.initial_state = WakeCapsule.CapsuleState.OPEN
	capsule.position = Vector2(64.0, 208.0)
	room.entities_container.add_child(capsule)

	var mem_s1: FalseMemory = SCENE_FALSE_MEMORY.instantiate() as FalseMemory
	mem_s1.name = "FalseMemoryS1"
	mem_s1.memory_id = &"mem_s1_capsule"
	mem_s1.memory_text = "Fragmento de Memória #01: 'Os habitantes de Alpha-5 sofreram corrupção neural. Corrija-os pelo bem da colônia.'"
	mem_s1.position = Vector2(112.0, 164.0)
	room.entities_container.add_child(mem_s1)

	var lever_s1: SwitchLever = SCENE_SWITCH_LEVER.instantiate() as SwitchLever
	lever_s1.name = "ExitLever"
	lever_s1.mechanism_id = &"s1_exit_lever"
	lever_s1.position = Vector2(256.0, 144.0)
	room.entities_container.add_child(lever_s1)

	var door_s1: BulkheadDoor = SCENE_BULKHEAD_DOOR.instantiate() as BulkheadDoor
	door_s1.name = "ExitBulkhead"
	door_s1.persistent_id = &"s1_exit_door"
	door_s1.required_mechanism_ids = [&"s1_exit_lever"]
	door_s1.require_all_mechanisms = true
	door_s1.auto_open_on_unlock = true
	door_s1.locked_hint_text = "Comporta selada — acione a alavanca na plataforma superior com [E]."
	door_s1.position = Vector2(384.0, 208.0)
	room.entities_container.add_child(door_s1)


func _build_s2_surface_outpost(room: BaseRoom) -> void:
	room.set_terrain_tileset(TS_SECTOR_2)
	var cells: Array[Vector2i] = []
	_append_rect_cells(cells, 0, 13, 54, 2)    # Solid ground floor across full outpost
	_append_rect_cells(cells, 26, 1, 28, 2)    # Sheltered industrial roof canopy (x=26..53)
	_append_rect_cells(cells, 52, 3, 2, 6)     # Eastern perimeter wall above contingency doorway (y=9..12 open)
	room.paint_terrain_cells(cells)

	# Stepped 2-tile one-way platforms (32px vertical climb each -> 100% reachable)
	room.paint_one_way_platform(Vector2i(22, 11), 6)
	room.paint_one_way_platform(Vector2i(29, 9), 10)
	room.paint_one_way_platform(Vector2i(40, 7), 11)

	for dx: int in range(28, 50, 6):
		room.paint_decorative_tile(Vector2i(dx, 12), 0)
		room.paint_decorative_tile(Vector2i(dx + 2, 12), 1)
		room.paint_decorative_tile(Vector2i(dx + 1, 5), 2)

	room.set_spawn_point(&"default", Vector2(96.0, 208.0))
	room.set_spawn_point(&"entry_left", Vector2(56.0, 208.0))
	room.set_spawn_point(&"entry_right", Vector2(784.0, 208.0))

	var outpost_seed: int = GameState.get_room_seed(&"s2_surface_outpost")
	_spawn_mob_small(room, &"OutpostMobSmall_0", Vector2(204.0, 208.0), outpost_seed ^ 7919)
	_spawn_mob_medium(room, &"OutpostMobMedium_1", Vector2(320.0, 208.0), outpost_seed ^ 15838, MobMedium.AttackStyle.RANGED)
	_spawn_mob_medium(room, &"OutpostMobMedium_2", Vector2(436.0, 208.0), outpost_seed ^ 23757, MobMedium.AttackStyle.MELEE)
	_spawn_mob_medium(room, &"OutpostMobMedium_3", Vector2(552.0, 208.0), outpost_seed ^ 31676, MobMedium.AttackStyle.HYBRID)
	_spawn_mob_medium(room, &"OutpostMobMedium_4", Vector2(672.0, 208.0), outpost_seed ^ 39595, MobMedium.AttackStyle.HYBRID)

	# Contingency Access #1 (unlocked upon truth_discovered -> leads east to s2_abyss_precipice)
	var abyss_door: BulkheadDoor = SCENE_BULKHEAD_DOOR.instantiate() as BulkheadDoor
	abyss_door.name = "OutpostAbyssDoor"
	abyss_door.persistent_id = &"s2_outpost_abyss_door"
	abyss_door.requires_abyss_access = true
	abyss_door.auto_open_on_unlock = true
	abyss_door.locked_hint_text = "Comporta de contingência selada — acesso bloqueado até revisão de registro."
	abyss_door.position = Vector2(832.0, 208.0)
	room.entities_container.add_child(abyss_door)

	# Artifact #1 (Ending 3 Progression Tree): Unique Bunker Access Module on upper maintenance deck
	var access_mod: AccessModule = SCENE_ACCESS_MODULE.instantiate() as AccessModule
	access_mod.name = "OutpostAccessModule"
	access_mod.persistent_id = &"s2_outpost_access_module"
	access_mod.position = Vector2(752.0, 98.0)
	room.entities_container.add_child(access_mod)

	# Relic #3: Organic Fruit of Alpha-5 on mid maintenance shelf (zero pre-truth spoilers)
	_spawn_narrative_relic(
		room,
		"RelicOrganicFruit",
		&"relic_organic_fruit",
		"Fruto Orgânico de Alpha-5",
		"CLASSIFICAÇÃO GUIA_OS: Biomassa vegetal fora da lista de suprimentos homologados. Descarte com [G].",
		"Um fruto recém-colhido deixado sobre a bancada por alguém que fugiu às pressas. Ainda preserva polpa fresca e aroma adocicado.",
		"res://assets/sprites/collectibles/relic_organic_fruit_icon.png",
		"res://assets/sprites/ui/relic_art_organic_fruit.png",
		"res://assets/sprites/collectibles/relic_organic_fruit_frames.tres",
		Vector2(544.0, 130.0)
	)


func _build_s2_truth_sanctuary(room: BaseRoom) -> void:
	room.set_terrain_tileset(TS_SECTOR_2)
	room.sector = GameState.SectorId.SURFACE
	room.is_sheltered = true
	room.is_signal_dead_zone = true
	room.use_room_tint_override = true
	room.room_tint_color = Color(0.56, 0.65, 0.78, 1.0)
	room.has_foreground = true
	room.fg_profile = BaseRoom.FGProfile.FG_HORIZONTAL_CORRIDOR

	var cells: Array[Vector2i] = []
	_append_rect_cells(cells, 0, 0, 54, 2)    # Ceiling
	_append_rect_cells(cells, 0, 2, 2, 7)     # Left wall above doorway (y=9..12 open)
	_append_rect_cells(cells, 52, 2, 2, 11)   # Sealed eastern sanctuary wall
	_append_rect_cells(cells, 0, 13, 54, 2)   # 2-row solid base floor (required for 3x3 autotile beneath water)
	_append_rect_cells(cells, 34, 11, 2, 2)   # Left stone basin rim containing spring water (2x2 autotile-safe)
	_append_rect_cells(cells, 44, 2, 2, 9)    # Hanging solid barrier at right end of platform: must swim underneath (y=11..12)
	_append_rect_cells(cells, 48, 11, 4, 2)   # Right stone terrace containing spring water & ComplementaryKey
	room.paint_terrain_cells(cells)

	# Quiet natural spring basin (x=36..47, row y=12, physically contained left/right by solid stone)
	room.paint_water_basin(Vector2i(36, 12), Vector2i(12, 1))
	room.paint_one_way_platform(Vector2i(36, 9), 8)

	# Cultural remnants / mural alcoves along background
	for dx: int in [8, 14, 20, 28]:
		room.paint_decorative_tile(Vector2i(dx, 12), 0)
		room.paint_decorative_tile(Vector2i(dx + 1, 12), 1)
	room.paint_decorative_tile(Vector2i(18, 8), 2)
	room.paint_decorative_tile(Vector2i(26, 8), 2)

	room.set_spawn_point(&"default", Vector2(96.0, 208.0))
	room.set_spawn_point(&"entry_left", Vector2(56.0, 208.0))
	room.set_spawn_point(&"entry_right", Vector2(796.0, 208.0))
	room.set_spawn_point(&"boss_entry", Vector2(684.0, 208.0))

	# Cultural mural mounted on background wall (non-collectible)
	var mural: Sprite2D = Sprite2D.new()
	mural.name = "SanctuaryCulturalMural"
	mural.texture = TEX_RELIC_DRAWING_ART
	mural.scale = Vector2(0.5, 0.5)
	mural.modulate = Color(0.88, 0.92, 0.98, 0.78)
	mural.z_index = -1
	mural.position = Vector2(224.0, 138.0)
	room.entities_container.add_child(mural)

	# Fallen inhabitants (environmental storytelling remains, zero collectible confusion)
	_spawn_sanctuary_fallen_inhabitant(room, "SanctuaryFallenMedium", Vector2(288.0, 202.0), false, 90.0)
	_spawn_sanctuary_fallen_inhabitant(room, "SanctuaryFallenSmall", Vector2(468.0, 204.0), true, -90.0)
	_spawn_sanctuary_fallen_inhabitant(room, "SanctuaryFallenTerrace", Vector2(780.0, 172.0), true, 90.0)

	var comp_key: ComplementaryKey = SCENE_COMPLEMENTARY_KEY.instantiate() as ComplementaryKey
	comp_key.name = "SanctuaryComplementaryKey"
	comp_key.persistent_id = &"s2_truth_complementary_key"
	comp_key.position = Vector2(808.0, 164.0)
	room.entities_container.add_child(comp_key)

	var spring_mist: CPUParticles2D = CPUParticles2D.new()
	spring_mist.name = "SanctuarySpringMist"
	spring_mist.texture = TEX_DUST_PARTICLE
	spring_mist.amount = 14
	spring_mist.lifetime = 3.2
	spring_mist.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	spring_mist.emission_rect_extents = Vector2(110.0, 14.0)
	spring_mist.gravity = Vector2(0.0, -8.0)
	spring_mist.color = Color(0.72, 0.86, 0.98, 0.35)
	spring_mist.position = Vector2(656.0, 184.0)
	room.entities_container.add_child(spring_mist)

	# Open field archive terminal (direct [E] reveal, also decrypts DOIs if QuantumKey + DOI carried)
	var truth_terminal: RSATerminal = SCENE_RSA_TERMINAL.instantiate() as RSATerminal
	truth_terminal.name = "SanctuaryTruthTerminal"
	truth_terminal.persistent_id = &"s2_truth_terminal"
	truth_terminal.terminal_mode = RSATerminal.TerminalMode.TRUTH_SANCTUARY
	truth_terminal.initial_state = RSATerminal.TerminalState.ACTIVE
	truth_terminal.position = Vector2(392.0, 208.0)
	room.entities_container.add_child(truth_terminal)


func _spawn_sanctuary_fallen_inhabitant(
	room: BaseRoom,
	node_name: String,
	local_pos: Vector2,
	is_small: bool,
	rot_deg: float
) -> void:
	var root: Node2D = Node2D.new()
	root.name = node_name
	root.position = local_pos
	root.rotation_degrees = rot_deg
	root.z_index = 1
	root.modulate = Color(0.46, 0.50, 0.58, 0.92)

	var frame_size: float = 16.0 if is_small else 32.0
	var body_sprite: Sprite2D = Sprite2D.new()
	body_sprite.name = "Body"
	body_sprite.texture = TEX_MOB_SMALL_BODY_1 if is_small else TEX_MOB_MEDIUM_BODY_1
	body_sprite.region_enabled = true
	body_sprite.region_rect = Rect2(0.0, 0.0, frame_size, frame_size)
	root.add_child(body_sprite)

	var head_sprite: Sprite2D = Sprite2D.new()
	head_sprite.name = "Head"
	head_sprite.texture = TEX_MOB_SMALL_HEAD_1 if is_small else TEX_MOB_MEDIUM_HEAD_1
	head_sprite.region_enabled = true
	head_sprite.region_rect = Rect2(0.0, 0.0, frame_size, frame_size)
	head_sprite.position = Vector2(0.0, -4.0 if is_small else -8.0)
	root.add_child(head_sprite)

	room.entities_container.add_child(root)


func _build_s2_abyss_precipice(room: BaseRoom) -> void:
	room.set_terrain_tileset(TS_SECTOR_2)
	room.sector = GameState.SectorId.SURFACE
	room.is_sheltered = true
	room.is_signal_dead_zone = false
	room.use_room_tint_override = true
	room.room_tint_color = Color(0.44, 0.46, 0.50, 1.0)
	room.has_foreground = false
	room.fg_profile = BaseRoom.FGProfile.NONE
	room.clear_no_drop_rects()
	room.add_no_drop_rect(Rect2(248.0, 0.0, 368.0, 480.0))

	var cells: Array[Vector2i] = []
	_append_rect_cells(cells, 0, 0, 54, 2)    # Ceiling
	_append_rect_cells(cells, 0, 2, 2, 7)     # Left wall above doorway (y=9..12 open)
	_append_rect_cells(cells, 0, 13, 16, 17)  # Western approach ledge (x=0..15, top at y=13 -> feet 208px)
	_append_rect_cells(cells, 16, 28, 22, 2)  # 2-row solid basin floor beneath abyss pool (x=16..37, y=28..29)
	_append_rect_cells(cells, 38, 13, 16, 17) # Eastern Nexus threshold ledge (x=38..53, top at y=13 -> feet 208px)
	_append_rect_cells(cells, 52, 2, 2, 7)    # Eastern wall above doorway to s3_nexus_shaft (y=9..12 open)
	_append_sealed_bulkhead_wall(cells, 768.0) # Sealed wall above PrecipiceNexusDoor (cols 47..48, y=2..9)
	room.paint_terrain_cells(cells)

	# Deep abyss water pool at bottom of free-fall shaft (x=16..37, y=25..27 -> 48px deep)
	room.paint_water_basin(Vector2i(16, 25), Vector2i(22, 3))

	for dx: int in [5, 10, 42, 49]:
		room.paint_decorative_tile(Vector2i(dx, 12), 0)
		room.paint_decorative_tile(Vector2i(dx + 1, 12), 1)

	room.set_spawn_point(&"default", Vector2(96.0, 208.0))
	room.set_spawn_point(&"entry_left", Vector2(56.0, 208.0))
	room.set_spawn_point(&"entry_right", Vector2(808.0, 208.0))

	# Retractable solid bridge spanning chasm (x=256..608, top flush at y=208px)
	var bridge: StaticBody2D = StaticBody2D.new()
	bridge.name = "NexusBridge"
	bridge.collision_layer = 1
	bridge.collision_mask = 0
	bridge.position = Vector2(432.0, 216.0)
	var bridge_col: CollisionShape2D = CollisionShape2D.new()
	bridge_col.name = "CollisionShape2D"
	var bridge_rect: RectangleShape2D = RectangleShape2D.new()
	bridge_rect.size = Vector2(352.0, 16.0)
	bridge_col.shape = bridge_rect
	bridge.add_child(bridge_col)
	var bridge_sprite: Sprite2D = Sprite2D.new()
	bridge_sprite.name = "BridgeSprite"
	bridge_sprite.texture = TEX_NEXUS_BRIDGE_TILE
	bridge_sprite.region_enabled = true
	bridge_sprite.region_rect = Rect2(0.0, 0.0, 352.0, 16.0)
	bridge_sprite.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	bridge_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bridge_sprite.z_index = 0
	bridge.add_child(bridge_sprite)
	room.entities_container.add_child(bridge)
	_sync_abyss_nexus_bridge(room)

	# Post-bridge door: sealed ceiling->door, requires current possession of AccessModule via [E]
	var nexus_door: BulkheadDoor = SCENE_BULKHEAD_DOOR.instantiate() as BulkheadDoor
	nexus_door.name = "PrecipiceNexusDoor"
	nexus_door.persistent_id = &"s2_precipice_nexus_door"
	nexus_door.requires_access_module = true
	nexus_door.auto_open_on_unlock = false
	nexus_door.locked_hint_text = "Comporta trancada — posse atual do Cartão de Acesso comum necessária."
	nexus_door.position = Vector2(768.0, 208.0)
	room.entities_container.add_child(nexus_door)

	# Dedicated deep-pool trigger: post-truth + bridge inactive -> Ending 1 shutdown sequence
	var pool_trigger: Area2D = Area2D.new()
	pool_trigger.name = "AbyssPoolTrigger"
	pool_trigger.collision_layer = 0
	pool_trigger.collision_mask = 2
	pool_trigger.monitorable = false
	pool_trigger.position = Vector2(432.0, 424.0)
	var pool_shape: CollisionShape2D = CollisionShape2D.new()
	var pool_rect: RectangleShape2D = RectangleShape2D.new()
	pool_rect.size = Vector2(344.0, 48.0)
	pool_shape.shape = pool_rect
	pool_trigger.add_child(pool_shape)
	pool_trigger.body_entered.connect(_on_abyss_pool_body_entered)
	room.entities_container.add_child(pool_trigger)


func _sync_abyss_nexus_bridge(room: BaseRoom) -> void:
	if room == null or room.entities_container == null:
		return
	var bridge: StaticBody2D = room.entities_container.get_node_or_null(^"NexusBridge") as StaticBody2D
	if bridge == null:
		return
	var col: CollisionShape2D = bridge.get_node_or_null(^"CollisionShape2D") as CollisionShape2D
	var extended: bool = GameState.nexus_bridge_extended
	bridge.visible = extended
	if col != null:
		col.set_deferred(&"disabled", not extended)


func _build_s3_bunker_corridor(room: BaseRoom) -> void:
	room.set_terrain_tileset(TS_SECTOR_3)
	var cells: Array[Vector2i] = []
	_append_rect_cells(cells, 0, 0, 54, 2)    # Bunker ceiling
	_append_rect_cells(cells, 0, 2, 2, 7)     # Left wall above doorway (y=9..12 open)
	_append_rect_cells(cells, 52, 2, 2, 7)    # Right wall above doorway (y=9..12 open)
	_append_rect_cells(cells, 0, 13, 54, 2)   # Bunker floor
	_append_rect_cells(cells, 17, 11, 2, 2)   # Solid cover pillar mounting floor laser (x=272..304)
	_append_rect_cells(cells, 25, 6, 4, 2)    # Overhead solid cover baffle above middle platform
	_append_rect_cells(cells, 39, 11, 2, 2)   # Solid stop block terminating CorridorFloorSentry before bulkhead/doorway (x=624..656)
	_append_sealed_bulkhead_wall(cells, 768.0) # Real ceiling->door seal above CorridorBulkhead (cols 47..48, y=2..9)
	room.paint_terrain_cells(cells)

	room.paint_one_way_platform(Vector2i(9, 10), 8)
	room.paint_one_way_platform(Vector2i(22, 9), 10)
	room.paint_one_way_platform(Vector2i(36, 10), 8)

	for bx: int in range(5, 46, 7):
		room.paint_decorative_tile(Vector2i(bx, 11), 0)
		room.paint_decorative_tile(Vector2i(bx, 12), 1)
		room.paint_decorative_tile(Vector2i(bx + 2, 5), 2)

	room.set_spawn_point(&"default", Vector2(96.0, 208.0))
	room.set_spawn_point(&"entry_left", Vector2(56.0, 208.0))
	room.set_spawn_point(&"entry_right", Vector2(808.0, 208.0))

	var sentry_c1: LaserSentry = SCENE_LASER_SENTRY.instantiate() as LaserSentry
	sentry_c1.name = "CorridorSentryA"
	sentry_c1.position = Vector2(192.0, 40.0)
	sentry_c1.phase_offset_sec = 0.0
	room.entities_container.add_child(sentry_c1)

	var sentry_c2: LaserSentry = SCENE_LASER_SENTRY.instantiate() as LaserSentry
	sentry_c2.name = "CorridorSentryB"
	sentry_c2.position = Vector2(336.0, 40.0)
	sentry_c2.phase_offset_sec = 1.1
	room.entities_container.add_child(sentry_c2)

	var sentry_c3: LaserSentry = SCENE_LASER_SENTRY.instantiate() as LaserSentry
	sentry_c3.name = "CorridorSentryC"
	sentry_c3.position = Vector2(496.0, 40.0)
	sentry_c3.phase_offset_sec = 2.2
	room.entities_container.add_child(sentry_c3)

	var sentry_c_floor: LaserSentry = SCENE_LASER_SENTRY.instantiate() as LaserSentry
	sentry_c_floor.name = "CorridorFloorSentry"
	sentry_c_floor.position = Vector2(310.0, 192.0)
	sentry_c_floor.rotation = -PI * 0.5
	sentry_c_floor.phase_offset_sec = 0.6
	room.entities_container.add_child(sentry_c_floor)

	var tracking_c: TrackingLaserSentry = SCENE_TRACKING_SENTRY.instantiate() as TrackingLaserSentry
	tracking_c.name = "CorridorTrackingSentry"
	tracking_c.mount_side = TrackingLaserSentry.MountSide.CEILING
	tracking_c.position = Vector2(624.0, 38.0)
	room.entities_container.add_child(tracking_c)

	var sign_corr: WarningSign = SCENE_WARNING_SIGN.instantiate() as WarningSign
	sign_corr.name = "WarningSignBunkerLasers"
	sign_corr.persistent_id = &"s3_corridor_laser_sign"
	sign_corr.warning_title = "CONTENÇÃO ÓPTICA ATIVA — CUIDADO COM OS LASERS"
	sign_corr.guide_warning_text = "Feixes de alta potência em patrulha. Os emissores sofrem sobrecarga temporária quando atingidos diretamente por descarga energética concentrada."
	sign_corr.position = Vector2(128.0, 208.0)
	room.entities_container.add_child(sign_corr)

	var sensor_corr: PulseSensor = SCENE_PULSE_SENSOR.instantiate() as PulseSensor
	sensor_corr.name = "CorridorPulseSensor"
	sensor_corr.mechanism_id = &"s3_corridor_sensor"
	sensor_corr.latched = true
	sensor_corr.position = Vector2(728.0, 184.0)
	room.entities_container.add_child(sensor_corr)

	var door_corr: BulkheadDoor = SCENE_BULKHEAD_DOOR.instantiate() as BulkheadDoor
	door_corr.name = "CorridorBulkhead"
	door_corr.persistent_id = &"s3_corridor_door"
	door_corr.required_mechanism_ids = [&"s3_corridor_sensor"]
	door_corr.requires_access_module = true
	door_corr.auto_open_on_unlock = true
	door_corr.locked_hint_text = "Comporta do bunker selada — requer Cartão de Acesso (Posto Avançado Leste) e pulso no sensor ao lado."
	door_corr.position = Vector2(768.0, 208.0)
	room.entities_container.add_child(door_corr)


func _build_s3_bunker_vault(room: BaseRoom) -> void:
	room.set_terrain_tileset(TS_SECTOR_3)
	var cells: Array[Vector2i] = []
	_append_rect_cells(cells, 0, 0, 54, 2)    # Bunker ceiling
	_append_rect_cells(cells, 0, 2, 2, 7)     # Left wall above doorway
	_append_rect_cells(cells, 52, 2, 2, 11)   # Solid right end wall
	_append_rect_cells(cells, 0, 13, 54, 2)   # Bunker floor
	_append_rect_cells(cells, 11, 11, 2, 2)   # Solid pillar mounting floor beam (x=176..208)
	_append_rect_cells(cells, 28, 11, 2, 2)   # Mid solid cover block (x=448..480)
	_append_sealed_bulkhead_wall(cells, 720.0) # Real ceiling->door seal above VaultBulkhead (cols 44..45, y=2..9)
	room.paint_terrain_cells(cells)

	room.paint_one_way_platform(Vector2i(10, 10), 10)
	room.paint_one_way_platform(Vector2i(24, 7), 12)
	room.paint_one_way_platform(Vector2i(37, 10), 6)

	for bx: int in range(6, 44, 8):
		room.paint_decorative_tile(Vector2i(bx, 11), 0)
		room.paint_decorative_tile(Vector2i(bx, 12), 1)
		room.paint_decorative_tile(Vector2i(bx + 3, 5), 2)

	room.set_spawn_point(&"default", Vector2(96.0, 208.0))
	room.set_spawn_point(&"entry_left", Vector2(56.0, 208.0))
	room.set_spawn_point(&"entry_right", Vector2(796.0, 208.0))
	room.set_spawn_point(&"boss_entry", Vector2(684.0, 208.0))

	var sentry_a: LaserSentry = SCENE_LASER_SENTRY.instantiate() as LaserSentry
	sentry_a.name = "LaserSentryA"
	sentry_a.position = Vector2(280.0, 40.0)
	sentry_a.phase_offset_sec = 0.0
	room.entities_container.add_child(sentry_a)

	var sentry_b: LaserSentry = SCENE_LASER_SENTRY.instantiate() as LaserSentry
	sentry_b.name = "LaserSentryB"
	sentry_b.position = Vector2(440.0, 40.0)
	sentry_b.phase_offset_sec = 1.65
	room.entities_container.add_child(sentry_b)

	var sentry_c: LaserSentry = SCENE_LASER_SENTRY.instantiate() as LaserSentry
	sentry_c.name = "VaultSentryC"
	sentry_c.position = Vector2(544.0, 40.0)
	sentry_c.phase_offset_sec = 0.8
	room.entities_container.add_child(sentry_c)

	var sentry_v_floor: LaserSentry = SCENE_LASER_SENTRY.instantiate() as LaserSentry
	sentry_v_floor.name = "VaultFloorSentry"
	sentry_v_floor.position = Vector2(214.0, 192.0)
	sentry_v_floor.rotation = -PI * 0.5
	sentry_v_floor.phase_offset_sec = 1.1
	room.entities_container.add_child(sentry_v_floor)

	var tracking_ceiling: TrackingLaserSentry = SCENE_TRACKING_SENTRY.instantiate() as TrackingLaserSentry
	tracking_ceiling.name = "TrackingSentryCeiling"
	tracking_ceiling.mount_side = TrackingLaserSentry.MountSide.CEILING
	tracking_ceiling.position = Vector2(660.0, 38.0)
	room.entities_container.add_child(tracking_ceiling)

	var tracking_wall: TrackingLaserSentry = SCENE_TRACKING_SENTRY.instantiate() as TrackingLaserSentry
	tracking_wall.name = "TrackingSentryWall"
	tracking_wall.mount_side = TrackingLaserSentry.MountSide.RIGHT_WALL
	tracking_wall.position = Vector2(826.0, 144.0)
	room.entities_container.add_child(tracking_wall)

	var sign_s3: WarningSign = SCENE_WARNING_SIGN.instantiate() as WarningSign
	sign_s3.name = "WarningSignS3"
	sign_s3.persistent_id = &"s3_bunker_sign"
	sign_s3.warning_title = "BUNKER SELADO — ZONA PROIBIDA"
	sign_s3.guide_warning_text = "SINAL DO GUIA INSTÁVEL: Interrompa a invasão do setor restrito."
	sign_s3.position = Vector2(144.0, 208.0)
	room.entities_container.add_child(sign_s3)

	var sensor_s3: PulseSensor = SCENE_PULSE_SENSOR.instantiate() as PulseSensor
	sensor_s3.name = "VaultPulseSensor"
	sensor_s3.mechanism_id = &"s3_vault_sensor"
	sensor_s3.latched = true
	sensor_s3.position = Vector2(688.0, 184.0)
	room.entities_container.add_child(sensor_s3)

	var door_s3: BulkheadDoor = SCENE_BULKHEAD_DOOR.instantiate() as BulkheadDoor
	door_s3.name = "VaultBulkhead"
	door_s3.persistent_id = &"s3_vault_door"
	door_s3.required_mechanism_ids = [&"s3_vault_sensor"]
	door_s3.auto_open_on_unlock = true
	door_s3.locked_hint_text = "Comporta do bunker selada — energize o Sensor de Pulso ao lado."
	door_s3.position = Vector2(720.0, 208.0)
	room.entities_container.add_child(door_s3)

	var terminal_s3: RSATerminal = SCENE_RSA_TERMINAL.instantiate() as RSATerminal
	terminal_s3.name = "RSATerminal"
	terminal_s3.persistent_id = &"s3_rsa_terminal"
	terminal_s3.terminal_mode = RSATerminal.TerminalMode.RSA_DECRYPT
	terminal_s3.initial_state = RSATerminal.TerminalState.ACTIVE
	terminal_s3.position = Vector2(792.0, 208.0)
	room.entities_container.add_child(terminal_s3)


func _build_s3_upper_bunker(room: BaseRoom) -> void:
	room.set_terrain_tileset(TS_SECTOR_3)
	var cells: Array[Vector2i] = []
	_append_rect_cells(cells, 0, 0, 54, 2)    # Ceiling
	_append_rect_cells(cells, 0, 2, 2, 7)     # Left wall above doorway (y=9..12 open)
	_append_rect_cells(cells, 52, 2, 2, 7)    # Right wall above doorway (y=9..12 open)
	_append_rect_cells(cells, 0, 13, 54, 2)   # Floor
	_append_rect_cells(cells, 16, 11, 2, 2)   # Solid pillar mounting floor laser (x=256..288)
	_append_rect_cells(cells, 31, 11, 2, 2)   # Solid cover block stopping floor laser (x=496..528)
	_append_sealed_bulkhead_wall(cells, 768.0) # Real ceiling->door seal above UpperBunkerBulkhead (cols 47..48, y=2..9)
	room.paint_terrain_cells(cells)

	room.paint_one_way_platform(Vector2i(9, 10), 7)
	room.paint_one_way_platform(Vector2i(21, 8), 8)
	room.paint_one_way_platform(Vector2i(35, 10), 7)

	for bx: int in range(5, 45, 7):
		room.paint_decorative_tile(Vector2i(bx, 11), 0)
		room.paint_decorative_tile(Vector2i(bx, 12), 1)
		room.paint_decorative_tile(Vector2i(bx + 2, 5), 2)

	room.set_spawn_point(&"default", Vector2(96.0, 208.0))
	room.set_spawn_point(&"entry_left", Vector2(56.0, 208.0))
	room.set_spawn_point(&"entry_right", Vector2(808.0, 208.0))

	var sentry_u1: LaserSentry = SCENE_LASER_SENTRY.instantiate() as LaserSentry
	sentry_u1.name = "UpperSentryA"
	sentry_u1.position = Vector2(200.0, 40.0)
	sentry_u1.phase_offset_sec = 0.0
	room.entities_container.add_child(sentry_u1)

	var sentry_u2: LaserSentry = SCENE_LASER_SENTRY.instantiate() as LaserSentry
	sentry_u2.name = "UpperSentryB"
	sentry_u2.position = Vector2(368.0, 40.0)
	sentry_u2.phase_offset_sec = 1.1
	room.entities_container.add_child(sentry_u2)

	var sentry_u3: LaserSentry = SCENE_LASER_SENTRY.instantiate() as LaserSentry
	sentry_u3.name = "UpperSentryC"
	sentry_u3.position = Vector2(544.0, 40.0)
	sentry_u3.phase_offset_sec = 2.2
	room.entities_container.add_child(sentry_u3)

	var sentry_u_floor: LaserSentry = SCENE_LASER_SENTRY.instantiate() as LaserSentry
	sentry_u_floor.name = "UpperFloorSentry"
	sentry_u_floor.position = Vector2(294.0, 192.0)
	sentry_u_floor.rotation = -PI * 0.5
	sentry_u_floor.phase_offset_sec = 0.6
	room.entities_container.add_child(sentry_u_floor)

	var tracking_u: TrackingLaserSentry = SCENE_TRACKING_SENTRY.instantiate() as TrackingLaserSentry
	tracking_u.name = "UpperTrackingSentry"
	tracking_u.mount_side = TrackingLaserSentry.MountSide.CEILING
	tracking_u.position = Vector2(648.0, 38.0)
	room.entities_container.add_child(tracking_u)

	var sensor_u: PulseSensor = SCENE_PULSE_SENSOR.instantiate() as PulseSensor
	sensor_u.name = "UpperBunkerPulseSensor"
	sensor_u.mechanism_id = &"s3_upper_bunker_sensor"
	sensor_u.latched = true
	sensor_u.position = Vector2(728.0, 184.0)
	room.entities_container.add_child(sensor_u)

	var door_u: BulkheadDoor = SCENE_BULKHEAD_DOOR.instantiate() as BulkheadDoor
	door_u.name = "UpperBunkerBulkhead"
	door_u.persistent_id = &"s3_upper_bunker_door"
	door_u.required_mechanism_ids = [&"s3_upper_bunker_sensor"]
	door_u.auto_open_on_unlock = true
	door_u.locked_hint_text = "Comporta superior selada — energize o Sensor de Pulso ao lado."
	door_u.position = Vector2(768.0, 208.0)
	room.entities_container.add_child(door_u)


func _build_s3_audit_vault(room: BaseRoom) -> void:
	room.set_terrain_tileset(TS_SECTOR_3)
	var cells: Array[Vector2i] = []
	_append_rect_cells(cells, 0, 0, 54, 2)    # Ceiling
	_append_rect_cells(cells, 0, 2, 2, 7)     # Left wall above doorway
	_append_rect_cells(cells, 52, 2, 2, 11)   # Solid right wall
	_append_rect_cells(cells, 0, 13, 54, 2)   # Floor
	_append_rect_cells(cells, 19, 11, 2, 2)   # Solid pillar mounting floor laser (x=304..336)
	_append_rect_cells(cells, 25, 5, 4, 2)    # Overhead solid baffle (x=400..464)
	_append_rect_cells(cells, 34, 11, 2, 2)   # Solid stop block terminating AuditFloorSentry before terminal chamber (x=544..576)
	_append_sealed_bulkhead_wall(cells, 672.0) # Real ceiling->door seal above AuditVaultBulkhead (cols 41..42, y=2..9)
	room.paint_terrain_cells(cells)

	room.paint_one_way_platform(Vector2i(10, 10), 8)
	room.paint_one_way_platform(Vector2i(23, 8), 8)
	room.paint_one_way_platform(Vector2i(32, 10), 7)

	for bx: int in range(6, 40, 8):
		room.paint_decorative_tile(Vector2i(bx, 11), 0)
		room.paint_decorative_tile(Vector2i(bx, 12), 1)
		room.paint_decorative_tile(Vector2i(bx + 3, 5), 2)

	room.set_spawn_point(&"default", Vector2(96.0, 208.0))
	room.set_spawn_point(&"entry_left", Vector2(56.0, 208.0))
	room.set_spawn_point(&"entry_right", Vector2(796.0, 208.0))
	room.set_spawn_point(&"boss_entry", Vector2(684.0, 208.0))

	var sentry_av: LaserSentry = SCENE_LASER_SENTRY.instantiate() as LaserSentry
	sentry_av.name = "AuditSentryA"
	sentry_av.position = Vector2(224.0, 40.0)
	sentry_av.phase_offset_sec = 0.0
	room.entities_container.add_child(sentry_av)

	var sentry_av2: LaserSentry = SCENE_LASER_SENTRY.instantiate() as LaserSentry
	sentry_av2.name = "AuditSentryB"
	sentry_av2.position = Vector2(384.0, 40.0)
	sentry_av2.phase_offset_sec = 1.4
	room.entities_container.add_child(sentry_av2)

	var sentry_av_floor: LaserSentry = SCENE_LASER_SENTRY.instantiate() as LaserSentry
	sentry_av_floor.name = "AuditFloorSentry"
	sentry_av_floor.position = Vector2(342.0, 192.0)
	sentry_av_floor.rotation = -PI * 0.5
	sentry_av_floor.phase_offset_sec = 0.7
	room.entities_container.add_child(sentry_av_floor)

	var tracking_av: TrackingLaserSentry = SCENE_TRACKING_SENTRY.instantiate() as TrackingLaserSentry
	tracking_av.name = "AuditTrackingSentry"
	tracking_av.mount_side = TrackingLaserSentry.MountSide.CEILING
	tracking_av.position = Vector2(544.0, 38.0)
	room.entities_container.add_child(tracking_av)

	var sensor_av: PulseSensor = SCENE_PULSE_SENSOR.instantiate() as PulseSensor
	sensor_av.name = "AuditVaultPulseSensor"
	sensor_av.mechanism_id = &"s3_audit_vault_sensor"
	sensor_av.latched = true
	sensor_av.position = Vector2(632.0, 184.0)
	room.entities_container.add_child(sensor_av)

	var door_av: BulkheadDoor = SCENE_BULKHEAD_DOOR.instantiate() as BulkheadDoor
	door_av.name = "AuditVaultBulkhead"
	door_av.persistent_id = &"s3_audit_vault_door"
	door_av.required_mechanism_ids = [&"s3_audit_vault_sensor"]
	door_av.auto_open_on_unlock = true
	door_av.locked_hint_text = "Comporta da auditoria selada — energize o Sensor de Pulso ao lado."
	door_av.position = Vector2(672.0, 208.0)
	room.entities_container.add_child(door_av)

	var audit_term: RSATerminal = SCENE_RSA_TERMINAL.instantiate() as RSATerminal
	audit_term.name = "AuditConsolidationTerminal"
	audit_term.persistent_id = &"s3_audit_terminal"
	audit_term.terminal_mode = RSATerminal.TerminalMode.CONSOLIDATION_AUDIT
	audit_term.initial_state = RSATerminal.TerminalState.ACTIVE
	audit_term.position = Vector2(776.0, 208.0)
	room.entities_container.add_child(audit_term)


func _build_s3_nexus_shaft(room: BaseRoom) -> void:
	room.set_terrain_tileset(TS_SECTOR_3)
	var cells: Array[Vector2i] = []
	_append_rect_cells(cells, 0, 0, 27, 2)    # Ceiling
	_append_rect_cells(cells, 0, 2, 2, 7)     # Left wall above top-west doorway (y=9..12 open)
	_append_rect_cells(cells, 0, 13, 2, 30)   # Solid left wall below top-west doorway
	_append_rect_cells(cells, 25, 2, 2, 37)   # Solid right wall above bottom-east doorway (y=39..42 open)
	_append_rect_cells(cells, 0, 43, 27, 2)   # Bottom floor
	# Entry & cover solid shelves (all >= 2x2 for 3x3 autotile)
	_append_rect_cells(cells, 2, 13, 7, 2)    # Top-west entry shelf (top y=208px)
	_append_rect_cells(cells, 17, 21, 8, 2)   # Upper-mid right solid cover balcony
	_append_rect_cells(cells, 2, 31, 8, 2)    # Lower-mid left solid cover balcony
	room.paint_terrain_cells(cells)

	# Continuous 2-tile (32px) zigzag one-way staircase from y=13 down to y=43 (walkable up & down without sprint)
	room.paint_one_way_platform(Vector2i(8, 15), 6)
	room.paint_one_way_platform(Vector2i(13, 17), 6)
	room.paint_one_way_platform(Vector2i(18, 19), 6)
	room.paint_one_way_platform(Vector2i(12, 23), 6)
	room.paint_one_way_platform(Vector2i(7, 25), 6)
	room.paint_one_way_platform(Vector2i(3, 27), 6)
	room.paint_one_way_platform(Vector2i(6, 29), 6)
	room.paint_one_way_platform(Vector2i(8, 33), 6)
	room.paint_one_way_platform(Vector2i(13, 35), 6)
	room.paint_one_way_platform(Vector2i(17, 37), 6)
	room.paint_one_way_platform(Vector2i(12, 39), 6)
	room.paint_one_way_platform(Vector2i(7, 41), 6)

	for sy: int in [11, 19, 29, 41]:
		room.paint_decorative_tile(Vector2i(5, sy), 0)
		room.paint_decorative_tile(Vector2i(21, sy), 2)

	room.set_spawn_point(&"default", Vector2(96.0, 208.0))
	room.set_spawn_point(&"entry_left", Vector2(56.0, 208.0))
	room.set_spawn_point(&"entry_right", Vector2(376.0, 688.0))

	var shaft_sentry_top: LaserSentry = SCENE_LASER_SENTRY.instantiate() as LaserSentry
	shaft_sentry_top.name = "NexusShaftSentryTop"
	shaft_sentry_top.position = Vector2(288.0, 40.0)
	shaft_sentry_top.phase_offset_sec = 0.0
	room.entities_container.add_child(shaft_sentry_top)

	var shaft_sentry_left: LaserSentry = SCENE_LASER_SENTRY.instantiate() as LaserSentry
	shaft_sentry_left.name = "NexusShaftSentryLeft"
	shaft_sentry_left.position = Vector2(144.0, 40.0)
	shaft_sentry_left.phase_offset_sec = 1.3
	room.entities_container.add_child(shaft_sentry_left)

	var shaft_horiz_mid: LaserSentry = SCENE_LASER_SENTRY.instantiate() as LaserSentry
	shaft_horiz_mid.name = "NexusShaftHorizontalMid"
	shaft_horiz_mid.position = Vector2(40.0, 432.0)
	shaft_horiz_mid.rotation = -PI * 0.5
	shaft_horiz_mid.phase_offset_sec = 0.8
	room.entities_container.add_child(shaft_horiz_mid)

	var shaft_tracking_mid: TrackingLaserSentry = SCENE_TRACKING_SENTRY.instantiate() as TrackingLaserSentry
	shaft_tracking_mid.name = "NexusShaftTrackingMid"
	shaft_tracking_mid.mount_side = TrackingLaserSentry.MountSide.LEFT_WALL
	shaft_tracking_mid.position = Vector2(38.0, 312.0)
	room.entities_container.add_child(shaft_tracking_mid)

	var shaft_tracking_low: TrackingLaserSentry = SCENE_TRACKING_SENTRY.instantiate() as TrackingLaserSentry
	shaft_tracking_low.name = "NexusShaftTrackingLow"
	shaft_tracking_low.mount_side = TrackingLaserSentry.MountSide.RIGHT_WALL
	shaft_tracking_low.position = Vector2(394.0, 504.0)
	room.entities_container.add_child(shaft_tracking_low)


func _build_s3_nexus_corridor(room: BaseRoom) -> void:
	room.set_terrain_tileset(TS_SECTOR_3)
	var cells: Array[Vector2i] = []
	_append_rect_cells(cells, 0, 0, 54, 2)    # Ceiling
	_append_rect_cells(cells, 0, 2, 2, 7)     # Left wall above doorway (y=9..12 open)
	_append_rect_cells(cells, 52, 2, 2, 11)   # Solid right wall
	_append_rect_cells(cells, 0, 13, 54, 2)   # Floor
	# Tactical solid cover blocks (2x2+ autotile-safe) for combat & future boss encounter
	_append_rect_cells(cells, 12, 11, 4, 2)   # Low cover A
	_append_rect_cells(cells, 21, 6, 4, 2)    # Overhead cover baffle (80px clear below)
	_append_rect_cells(cells, 28, 11, 4, 2)   # Low cover B
	_append_sealed_bulkhead_wall(cells, 736.0) # Real ceiling->door seal above NexusCorridorRootDoor (cols 45..46, y=2..9)
	room.paint_terrain_cells(cells)

	room.paint_one_way_platform(Vector2i(10, 9), 6)
	room.paint_one_way_platform(Vector2i(20, 10), 6)
	room.paint_one_way_platform(Vector2i(33, 9), 6)

	for bx: int in range(5, 44, 7):
		room.paint_decorative_tile(Vector2i(bx, 11), 0)
		room.paint_decorative_tile(Vector2i(bx, 12), 1)
		room.paint_decorative_tile(Vector2i(bx + 2, 5), 2)

	room.set_spawn_point(&"default", Vector2(96.0, 208.0))
	room.set_spawn_point(&"entry_left", Vector2(56.0, 208.0))
	room.set_spawn_point(&"entry_right", Vector2(796.0, 208.0))
	room.set_spawn_point(&"boss_entry", Vector2(684.0, 208.0))

	var nc_sentry_a: LaserSentry = SCENE_LASER_SENTRY.instantiate() as LaserSentry
	nc_sentry_a.name = "NexusCorridorSentryA"
	nc_sentry_a.position = Vector2(208.0, 40.0)
	nc_sentry_a.phase_offset_sec = 0.0
	room.entities_container.add_child(nc_sentry_a)

	var nc_sentry_b: LaserSentry = SCENE_LASER_SENTRY.instantiate() as LaserSentry
	nc_sentry_b.name = "NexusCorridorSentryB"
	nc_sentry_b.position = Vector2(536.0, 40.0)
	nc_sentry_b.phase_offset_sec = 1.4
	room.entities_container.add_child(nc_sentry_b)

	var nc_sentry_c: LaserSentry = SCENE_LASER_SENTRY.instantiate() as LaserSentry
	nc_sentry_c.name = "NexusCorridorSentryC"
	nc_sentry_c.position = Vector2(632.0, 40.0)
	nc_sentry_c.phase_offset_sec = 0.7
	room.entities_container.add_child(nc_sentry_c)

	var nc_floor_sentry: LaserSentry = SCENE_LASER_SENTRY.instantiate() as LaserSentry
	nc_floor_sentry.name = "NexusCorridorFloorSentry"
	nc_floor_sentry.position = Vector2(262.0, 192.0)
	nc_floor_sentry.rotation = -PI * 0.5
	nc_floor_sentry.phase_offset_sec = 1.9
	room.entities_container.add_child(nc_floor_sentry)

	var nc_tracking: TrackingLaserSentry = SCENE_TRACKING_SENTRY.instantiate() as TrackingLaserSentry
	nc_tracking.name = "NexusCorridorTracking"
	nc_tracking.mount_side = TrackingLaserSentry.MountSide.CEILING
	nc_tracking.position = Vector2(376.0, 38.0)
	room.entities_container.add_child(nc_tracking)

	var root_door: BulkheadDoor = SCENE_BULKHEAD_DOOR.instantiate() as BulkheadDoor
	root_door.name = "NexusCorridorRootDoor"
	root_door.persistent_id = &"s3_nexus_corridor_root_door"
	root_door.requires_root_card = true
	root_door.auto_open_on_unlock = false
	root_door.locked_hint_text = "Comporta selada — posse atual do Cartão de Acesso Root necessária."
	root_door.position = Vector2(736.0, 208.0)
	room.entities_container.add_child(root_door)

	var nexus_portal: RoomPortal = SCENE_ROOM_PORTAL.instantiate() as RoomPortal
	nexus_portal.name = "PortalNexusChamber"
	nexus_portal.persistent_id = &"s3_nexus_chamber_portal"
	nexus_portal.is_ground_hatch = false
	nexus_portal.allow_stub_interaction = false
	nexus_portal.target_room_id = &"s3_nexus_chamber"
	nexus_portal.target_spawn_id = &"entry_left"
	nexus_portal.portal_prompt_text = "[E] Entrar na Câmara do Nexus"
	nexus_portal.position = Vector2(800.0, 208.0)
	room.entities_container.add_child(nexus_portal)


func _build_s3_nexus_chamber(room: BaseRoom) -> void:
	room.set_terrain_tileset(TS_SECTOR_3)
	room.sector = GameState.SectorId.HIDDEN_TERMINAL
	room.is_sheltered = true
	room.has_foreground = true
	room.fg_profile = BaseRoom.FGProfile.FG_BOX

	var cells: Array[Vector2i] = []
	_append_rect_cells(cells, 0, 0, 27, 2)    # Ceiling
	_append_rect_cells(cells, 0, 2, 2, 7)     # Left wall above doorway (y=9..12 open)
	_append_rect_cells(cells, 25, 2, 2, 11)   # Sealed eastern chamber wall
	_append_rect_cells(cells, 0, 13, 27, 2)   # Floor (feet y=208px)
	room.paint_terrain_cells(cells)

	for bx: int in [5, 10, 16, 21]:
		room.paint_decorative_tile(Vector2i(bx, 11), 0)
		room.paint_decorative_tile(Vector2i(bx, 12), 1)
	room.paint_decorative_tile(Vector2i(13, 6), 2)
	room.paint_decorative_tile(Vector2i(18, 6), 2)

	room.set_spawn_point(&"default", Vector2(96.0, 208.0))
	room.set_spawn_point(&"entry_left", Vector2(56.0, 208.0))
	room.set_spawn_point(&"terminal_respawn", Vector2(236.0, 208.0))

	var nexus_term: RSATerminal = SCENE_RSA_TERMINAL.instantiate() as RSATerminal
	nexus_term.name = "NexusTerminal"
	nexus_term.persistent_id = &"s3_nexus_terminal"
	nexus_term.terminal_mode = RSATerminal.TerminalMode.NEXUS_RESTORE
	nexus_term.initial_state = RSATerminal.TerminalState.ACTIVE
	nexus_term.position = Vector2(288.0, 208.0)
	room.entities_container.add_child(nexus_term)


func _populate_procgen_room(room: BaseRoom, seed_val: int) -> ProcGenCore.ProcGenResult:
	_clear_room_entities(room)

	var result: ProcGenCore.ProcGenResult = null
	var custom_tileset: TileSet = null
	match room.room_id:
		&"s1_cave":
			var cave_opts: Dictionary = {
				"width_tiles": 54,
				"height_tiles": 15,
				"openings": {&"left": 12, &"right": 12},
				"enable_water": true,
			}
			result = CaveGenerator.generate(seed_val, cave_opts)
			# Deterministically guarantee at least one natural cave water pool without modifying cave_generator.gd.
			if result.water_cells.is_empty():
				for attempt: int in range(1, 33):
					var probe: ProcGenCore.ProcGenResult = CaveGenerator.generate(seed_val + attempt * 1009, cave_opts)
					if not probe.water_cells.is_empty():
						result = probe
						break
		&"s1_shaft":
			result = CaveGenerator.generate(seed_val, {
				"width_tiles": 27,
				"height_tiles": 45,
				"openings": {&"left": 42, &"top": 13},
				"enable_water": false,
				"max_mobs": 4,
			})
		&"s2_surface_west":
			result = SurfaceGenerator.generate(seed_val, {
				"width_tiles": 81,
				"height_tiles": 15,
				"openings": {&"left": 12, &"right": 12},
				"max_mobs": 7,
			})
		&"s2_surface_central":
			result = SurfaceGenerator.generate(seed_val, {
				"width_tiles": 81,
				"height_tiles": 15,
				"openings": {&"left": 12, &"right": 12},
				"max_mobs": 7,
			})
		&"s2_surface_east":
			result = SurfaceGenerator.generate(seed_val, {
				"width_tiles": 81,
				"height_tiles": 15,
				"openings": {&"left": 12, &"right": 12},
				"max_mobs": 7,
			})
		&"s2_ruins_detour":
			result = RuinsGenerator.generate(seed_val, {
				"width_tiles": 54,
				"height_tiles": 30,
				"openings": {&"left": -1, &"right": -1},
				"enable_water": true,
				"max_mobs": 6,
				"max_water_basins": 4,
			})
			custom_tileset = TS_SECTOR_2
		&"s2_ruins_depths":
			var depths_opts: Dictionary = {
				"width_tiles": 54,
				"height_tiles": 15,
				"openings": {&"left": 12, &"right": 12},
				"enable_water": true,
				"max_mobs": 5,
				"max_water_pools": 4,
			}
			result = CaveGenerator.generate(seed_val, depths_opts)
			if result.water_cells.is_empty():
				for attempt: int in range(1, 33):
					var probe: ProcGenCore.ProcGenResult = CaveGenerator.generate(seed_val + attempt * 1009, depths_opts)
					if not probe.water_cells.is_empty():
						result = probe
						break
			custom_tileset = TS_SECTOR_2
		_:
			return null

	ProcGenCore.apply_to_room(room, result, custom_tileset)
	if room.room_id == &"s2_ruins_detour":
		# Keep Setor 2 sheltered interior ruins visuals and active Guide for detour warnings/key pickup.
		room.sector = GameState.SectorId.SURFACE
		room.is_sheltered = true
		room.has_foreground = false
		room.fg_profile = BaseRoom.FGProfile.NONE
	elif room.room_id == &"s2_ruins_depths":
		room.sector = GameState.SectorId.SURFACE
		room.is_sheltered = true
		room.has_foreground = true
		room.fg_profile = BaseRoom.FGProfile.FG_HORIZONTAL_CORRIDOR

	_sync_procgen_entry_spawns(room, result)
	_spawn_campaign_procgen_entities(room, result, seed_val)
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
		room.set_spawn_point(StringName("entry_%s" % edge_name), ProcGenCore.cell_to_feet_px(anchor_cell))


func _spawn_campaign_procgen_entities(
	room: BaseRoom,
	result: ProcGenCore.ProcGenResult,
	seed_val: int
) -> void:
	var styles: Array[MobMedium.AttackStyle] = [
		MobMedium.AttackStyle.MELEE,
		MobMedium.AttackStyle.RANGED,
		MobMedium.AttackStyle.HYBRID,
	]

	match room.room_id:
		&"s1_cave":
			# Placed inside guaranteed protected_air of CaveGenerator's right doorway (x=49..53, floor y=12 -> 192px).
			var sensor_cave: PulseSensor = SCENE_PULSE_SENSOR.instantiate() as PulseSensor
			sensor_cave.name = "CavePulseSensor"
			sensor_cave.mechanism_id = &"s1_cave_pulse_sensor"
			sensor_cave.latched = true
			sensor_cave.position = Vector2(792.0, 168.0)
			room.entities_container.add_child(sensor_cave)

			var door_cave: BulkheadDoor = SCENE_BULKHEAD_DOOR.instantiate() as BulkheadDoor
			door_cave.name = "CaveExitBulkhead"
			door_cave.persistent_id = &"s1_cave_exit_door"
			door_cave.required_mechanism_ids = [&"s1_cave_pulse_sensor"]
			door_cave.require_all_mechanisms = true
			door_cave.auto_open_on_unlock = true
			door_cave.locked_hint_text = "Comporta das cavernas selada — dispare [F/LMB] Pulso de Correção no sensor ao lado."
			door_cave.position = Vector2(832.0, 192.0)
			room.entities_container.add_child(door_cave)

			# Relic #1: Synthetic Chassis Plate #07 hidden in cavern alcove
			var plate_pos: Vector2 = _find_cave_floor_feet_px(result, 14) + Vector2(0.0, -12.0)
			_spawn_narrative_relic(
				room,
				"RelicChassisPlate",
				&"relic_chassis_plate",
				"Placa do Chassi #07",
				"CLASSIFICAÇÃO GUIA_OS: Sucata industrial obsoleta. Descarte imediatamente com [G] para manter o foco na missão.",
				"Chapa metálica gravada com 'UNIDADE MEOWL #07 — EXECUÇÃO AUTÔNOMA'. A data de fabricação é posterior à suposta guerra.",
				"res://assets/sprites/collectibles/relic_chassis_plate_icon.png",
				"res://assets/sprites/ui/relic_art_chassis_plate.png",
				"res://assets/sprites/collectibles/relic_chassis_plate_frames.tres",
				plate_pos
			)

			_spawn_ceiling_water_drips(room, result, seed_val, "CaveDrip", 2, [plate_pos.x, 792.0, 832.0], 56.0)

		&"s1_shaft":
			var shaft_doi_pos: Vector2 = _find_shaft_hidden_doi_pos(result)
			var doc_shaft: DataDocument = SCENE_DATA_DOCUMENT.instantiate() as DataDocument
			doc_shaft.name = "ShaftDoiDocument"
			doc_shaft.document_id = &"doc_s1_shaft_doi"
			doc_shaft.document_title = "Cartucho BIO-01 — Laudo da Fauna"
			doc_shaft.document_doi = "REG-A5 // BIO-01"
			doc_shaft.position = shaft_doi_pos
			room.entities_container.add_child(doc_shaft)

			_spawn_quota_mobs_in_procgen_room(room, result, seed_val, "Shaft", styles, 4, false, [shaft_doi_pos.x], 36.0)

		&"s2_surface_west":
			var portal_upper_feet: Vector2 = _configure_surface_west_upper_bunker_portal(room, result)
			_spawn_quota_mobs_in_procgen_room(room, result, seed_val, "SurfaceWest", styles, 6, true, [portal_upper_feet.x], 64.0)

			var mem_pos: Vector2 = (
				result.interactable_spawns[0] + Vector2(0.0, -12.0)
				if not result.interactable_spawns.is_empty() and absf(result.interactable_spawns[0].x - portal_upper_feet.x) >= 64.0
				else _find_safe_dry_feet_px(result, 24, portal_upper_feet.x, 72.0) + Vector2(0.0, -12.0)
			)
			var mem_s2: FalseMemory = SCENE_FALSE_MEMORY.instantiate() as FalseMemory
			mem_s2.name = "FalseMemoryS2"
			mem_s2.memory_id = &"mem_s2_surface"
			mem_s2.memory_text = "Fragmento de Memória #02: 'As ruínas subterrâneas estão contaminadas. Obedeça às diretrizes do Guia e siga para leste.'"
			mem_s2.position = mem_pos
			room.entities_container.add_child(mem_s2)

			# Relic #2: Native Child's Drawing hidden on dry surface stretch
			var drawing_pos: Vector2 = _find_safe_dry_feet_px(result, 58, mem_pos.x, 72.0) + Vector2(0.0, -12.0)
			_spawn_narrative_relic(
				room,
				"RelicDrawing",
				&"relic_drawing",
				"Desenho de Habitante",
				"CLASSIFICAÇÃO GUIA_OS: Rabisco caótico gerado por corrupção neural. Sem utilidade tática — descarte com [G].",
				"Um desenho infantil em cores vivas: criaturas pacíficas fogem de uma silhueta brilhante idêntica a você.",
				"res://assets/sprites/collectibles/relic_drawing_icon.png",
				"res://assets/sprites/ui/relic_art_drawing.png",
				"res://assets/sprites/collectibles/relic_drawing_frames.tres",
				drawing_pos
			)

		&"s2_surface_central":
			var portal_feet: Vector2 = _configure_surface_central_detour_portal(room, result)
			_spawn_quota_mobs_in_procgen_room(room, result, seed_val, "SurfaceCentral", styles, 6, true, [portal_feet.x], 72.0)

			var mem_c_pos: Vector2 = _find_safe_dry_feet_px(result, 20, portal_feet.x, 88.0) + Vector2(0.0, -12.0)
			if not result.interactable_spawns.is_empty() and absf(result.interactable_spawns[0].x - portal_feet.x) >= 88.0:
				mem_c_pos = result.interactable_spawns[0] + Vector2(0.0, -12.0)
			var mem_central: FalseMemory = SCENE_FALSE_MEMORY.instantiate() as FalseMemory
			mem_central.name = "FalseMemoryS2Central"
			mem_central.memory_id = &"mem_s2_central"
			mem_central.memory_text = "Fragmento de Memória #03: 'Não questione a escotilha lacrada no solo. Apenas conclua a padronização até o Posto Leste.'"
			mem_central.position = mem_c_pos
			room.entities_container.add_child(mem_central)

		&"s2_surface_east":
			_spawn_quota_mobs_in_procgen_room(room, result, seed_val, "SurfaceEast", styles, 6, true)

			var mem_east_pos: Vector2 = (
				result.interactable_spawns[0] + Vector2(0.0, -12.0)
				if not result.interactable_spawns.is_empty()
				else _find_safe_dry_feet_px(result, 36) + Vector2(0.0, -12.0)
			)
			var mem_east: FalseMemory = SCENE_FALSE_MEMORY.instantiate() as FalseMemory
			mem_east.name = "FalseMemoryS2East"
			mem_east.memory_id = &"mem_s2_east"
			mem_east.memory_text = "Fragmento de Memória #04: 'No Posto Avançado Leste a colônia finalmente atingirá a harmonia absoluta.'"
			mem_east.position = mem_east_pos
			room.entities_container.add_child(mem_east)

		&"s2_ruins_detour":
			# Artifact #2 (Ending 3 Progression Tree): Unique Quantum Key
			if result.quantum_key_spawn.is_finite():
				var qkey: QuantumKey = SCENE_QUANTUM_KEY.instantiate() as QuantumKey
				qkey.name = "RuinsQuantumKey"
				qkey.persistent_id = &"s2_ruins_quantum_key"
				qkey.position = result.quantum_key_spawn
				room.entities_container.add_child(qkey)

			# Relic #4: Cracked Optical Lens showing real Alpha-5 colors
			var lens_pos: Vector2 = (
				result.interactable_spawns[0] + Vector2(0.0, -12.0)
				if not result.interactable_spawns.is_empty()
				else result.player_spawn + Vector2(48.0, -12.0)
			)
			_spawn_narrative_relic(
				room,
				"RelicOpticalLens",
				&"relic_optical_lens",
				"Lente Óptica Quebrada",
				"CLASSIFICAÇÃO GUIA_OS: Componente óptico danificado. Risco de dessincronização cromática — descarte com [G].",
				"Pela metade rachada da lente, o céu cinzento desaparece: a vegetação e os habitantes de Alpha-5 brilham em cores vibrantes.",
				"res://assets/sprites/collectibles/relic_optical_lens_icon.png",
				"res://assets/sprites/ui/relic_art_optical_lens.png",
				"res://assets/sprites/collectibles/relic_optical_lens_frames.tres",
				lens_pos
			)

			var detour_avoid: Array[float] = [result.player_spawn.x, lens_pos.x]
			if result.quantum_key_spawn.is_finite():
				detour_avoid.append(result.quantum_key_spawn.x)
			_spawn_quota_mobs_in_procgen_room(room, result, seed_val, "RuinsDetour", styles, 5, true, detour_avoid, 56.0)
			_spawn_ceiling_water_drips(room, result, seed_val, "DetourDrip", 6, detour_avoid, 52.0)

		&"s2_ruins_depths":
			# Placed inside guaranteed protected_air of CaveGenerator's left/right doorways (floor y=12 -> 192px).
			var sign_depths: WarningSign = SCENE_WARNING_SIGN.instantiate() as WarningSign
			sign_depths.name = "DepthsWarningSign"
			sign_depths.persistent_id = &"s2_depths_sign"
			sign_depths.warning_title = "GALERIA DE DRENAGEM — ACESSO RESTRITO"
			sign_depths.guide_warning_text = "ALERTA DO GUIA: Risco crítico de submersão na galeria inferior. Abandone o desvio imediatamente."
			sign_depths.position = Vector2(96.0, 192.0)
			room.entities_container.add_child(sign_depths)

			# Deep archive bunker hatch [E] -> s3_bunker_corridor (guarantees RSA station access before Upper Bunker)
			var bunker_portal_feet: Vector2 = _find_cave_floor_feet_px(result, 24)
			var bunker_portal: RoomPortal = SCENE_ROOM_PORTAL.instantiate() as RoomPortal
			bunker_portal.name = "PortalDeepBunker"
			bunker_portal.persistent_id = &"s2_depths_bunker_portal"
			bunker_portal.is_ground_hatch = true
			bunker_portal.target_room_id = &"s3_bunker_corridor"
			bunker_portal.target_spawn_id = &"entry_left"
			bunker_portal.portal_prompt_text = "[E] Descer ao Bunker de Arquivo"
			bunker_portal.position = bunker_portal_feet
			room.entities_container.add_child(bunker_portal)
			room.set_spawn_point(&"entry_bunker", bunker_portal_feet)

			# Artifact #3B (Ending 3 Progression Tree): Unique Archive Media Cartridge #02
			var doc_depths: DataDocument = SCENE_DATA_DOCUMENT.instantiate() as DataDocument
			doc_depths.name = "DepthsDoiDocument"
			doc_depths.document_id = &"doc_s2_depths_doi"
			doc_depths.document_title = "Cartucho ARQ-02 — Telemetria #07"
			doc_depths.document_doi = "REG-A5 // ARQ-02"
			doc_depths.position = Vector2(792.0, 180.0)
			room.entities_container.add_child(doc_depths)

			var depths_avoid: Array[float] = [96.0, bunker_portal_feet.x, 792.0]
			_spawn_quota_mobs_in_procgen_room(room, result, seed_val, "RuinsDepths", styles, 4, true, depths_avoid, 56.0)
			_spawn_ceiling_water_drips(room, result, seed_val, "DepthsDrip", 4, depths_avoid, 52.0)


func _spawn_quota_mobs_in_procgen_room(
	room: BaseRoom,
	result: ProcGenCore.ProcGenResult,
	seed_val: int,
	prefix: String,
	styles: Array[MobMedium.AttackStyle],
	target_count: int,
	majority_large: bool = true,
	avoid_xs: Array[float] = [],
	avoid_radius_x: float = 64.0
) -> void:
	var spawn_list: Array[Vector2] = []
	for cand: Vector2 in result.mob_spawns:
		if _is_x_near_any(cand.x, avoid_xs, avoid_radius_x):
			continue
		if _is_too_close_to_spawns(cand, spawn_list, 56.0):
			continue
		spawn_list.append(cand)
		if spawn_list.size() >= target_count:
			break

	if spawn_list.size() < target_count:
		var extra_cands: Array[Vector2] = _collect_standable_dry_feet_candidates(result)
		for cand: Vector2 in extra_cands:
			if _is_x_near_any(cand.x, avoid_xs, avoid_radius_x):
				continue
			if _is_too_close_to_spawns(cand, spawn_list, 64.0):
				continue
			spawn_list.append(cand)
			if spawn_list.size() >= target_count:
				break

	if spawn_list.is_empty():
		var fallback_x: float = avoid_xs[0] if not avoid_xs.is_empty() else INF
		spawn_list.append(_find_safe_dry_feet_px(result, result.grid_size.x / 2, fallback_x, avoid_radius_x + 16.0))

	for idx: int in range(spawn_list.size()):
		var pos: Vector2 = spawn_list[idx]
		var mob_seed: int = seed_val ^ ((idx + 1) * 7919)
		var spawn_small: bool = (idx % 2 == 0)
		if majority_large:
			spawn_small = (idx == 0 or (idx == 3 and target_count >= 6))
		if spawn_small:
			_spawn_mob_small(room, StringName("%sMobSmall_%d" % [prefix, idx]), pos, mob_seed)
		else:
			var style: MobMedium.AttackStyle = styles[posmod(idx, styles.size())]
			_spawn_mob_medium(room, StringName("%sMobMedium_%d" % [prefix, idx]), pos, mob_seed, style)


func _is_x_near_any(x_val: float, avoid_xs: Array[float], radius_x: float) -> bool:
	for ax: float in avoid_xs:
		if is_finite(ax) and absf(x_val - ax) < radius_x:
			return true
	return false


func _is_too_close_to_spawns(pos: Vector2, existing: Array[Vector2], min_dist_px: float) -> bool:
	for prev: Vector2 in existing:
		if absf(pos.x - prev.x) < min_dist_px and absf(pos.y - prev.y) < 40.0:
			return true
	return false


func _collect_standable_dry_feet_candidates(result: ProcGenCore.ProcGenResult) -> Array[Vector2]:
	var solid_map: Dictionary = {}
	for sc: Vector2i in result.solid_cells:
		solid_map[sc] = true
	var water_cols: Dictionary = {}
	for wc: Vector2i in result.water_cells:
		water_cols[wc.x] = true

	var candidates: Array[Vector2] = []
	for sc: Vector2i in result.solid_cells:
		if sc.x < 5 or sc.x >= result.grid_size.x - 5 or sc.y < 4 or sc.y >= result.grid_size.y:
			continue
		if water_cols.has(sc.x):
			continue
		var above1: Vector2i = Vector2i(sc.x, sc.y - 1)
		var above2: Vector2i = Vector2i(sc.x, sc.y - 2)
		if solid_map.has(above1) or solid_map.has(above2):
			continue
		if not solid_map.has(Vector2i(sc.x - 1, sc.y)) or not solid_map.has(Vector2i(sc.x + 1, sc.y)):
			continue
		candidates.append(ProcGenCore.cell_to_feet_px(above1))

	for plat: Dictionary in result.one_way_platforms:
		var start: Vector2i = plat.get("start", Vector2i.ZERO)
		var pw: int = int(plat.get("width", 0))
		if pw < 3:
			continue
		var mid_x: int = start.x + pw / 2
		var stand_cell: Vector2i = Vector2i(mid_x, start.y - 1)
		if not solid_map.has(stand_cell) and not solid_map.has(Vector2i(mid_x, start.y - 2)):
			candidates.append(ProcGenCore.cell_to_feet_px(stand_cell))
	return candidates


func _find_shaft_hidden_doi_pos(result: ProcGenCore.ProcGenResult) -> Vector2:
	var solid_map: Dictionary = {}
	for sc: Vector2i in result.solid_cells:
		solid_map[sc] = true
	var best_pos: Vector2 = Vector2(96.0, 276.0)
	var best_score: float = -999999.0

	for sc: Vector2i in result.solid_cells:
		if sc.x < 3 or sc.x >= result.grid_size.x - 3 or sc.y < 7 or sc.y > 32:
			continue
		var a1: Vector2i = Vector2i(sc.x, sc.y - 1)
		var a2: Vector2i = Vector2i(sc.x, sc.y - 2)
		if solid_map.has(a1) or solid_map.has(a2):
			continue
		var edge_dist: float = absf(float(sc.x) - float(result.grid_size.x) * 0.5)
		var score: float = edge_dist * 10.0 - absf(float(sc.y) - 18.0) * 0.5
		if score > best_score:
			best_score = score
			best_pos = ProcGenCore.cell_to_feet_px(a1) + Vector2(0.0, -12.0)

	for plat: Dictionary in result.one_way_platforms:
		var start: Vector2i = plat.get("start", Vector2i.ZERO)
		var pw: int = int(plat.get("width", 0))
		if pw < 2 or start.y < 7 or start.y > 30:
			continue
		for dx: int in range(pw):
			var cx: int = start.x + dx
			var c_above: Vector2i = Vector2i(cx, start.y - 1)
			if solid_map.has(c_above) or solid_map.has(Vector2i(cx, start.y - 2)):
				continue
			var edge_dist: float = absf(float(cx) - float(result.grid_size.x) * 0.5)
			var score: float = edge_dist * 12.0 - absf(float(start.y) - 17.0) * 0.5
			if score > best_score:
				best_score = score
				best_pos = ProcGenCore.cell_to_feet_px(c_above) + Vector2(0.0, -12.0)
	return best_pos


func _spawn_ceiling_water_drips(
	room: BaseRoom,
	result: ProcGenCore.ProcGenResult,
	seed_val: int,
	prefix: String,
	max_drips: int,
	avoid_xs: Array[float] = [],
	min_avoid_dx: float = 52.0
) -> void:
	if max_drips <= 0 or room == null or room.entities_container == null:
		return
	var solid_map: Dictionary = {}
	for sc: Vector2i in result.solid_cells:
		solid_map[sc] = true

	var ceiling_candidates: Array[Vector2i] = []
	for sc: Vector2i in result.solid_cells:
		if sc.x < 5 or sc.x >= result.grid_size.x - 5:
			continue
		if sc.y < 1 or sc.y >= result.grid_size.y - 6:
			continue
		var clear_below: bool = true
		for dy: int in range(1, 5):
			if solid_map.has(Vector2i(sc.x, sc.y + dy)):
				clear_below = false
				break
		if not clear_below:
			continue
		var px_x: float = float(sc.x * ProcGenCore.TILE_SIZE) + 8.0
		if _is_x_near_any(px_x, avoid_xs, min_avoid_dx):
			continue
		ceiling_candidates.append(sc)

	if ceiling_candidates.is_empty():
		return

	var placed: Array[Vector2i] = []
	var stride: int = maxi(1, ceiling_candidates.size() / maxi(max_drips * 2, 1))
	var start_idx: int = posmod(seed_val, stride)
	for pass_idx: int in [0, 1]:
		var i: int = start_idx if pass_idx == 0 else 0
		while i < ceiling_candidates.size() and placed.size() < max_drips:
			var cand: Vector2i = ceiling_candidates[i]
			var spaced: bool = true
			for prev: Vector2i in placed:
				if absi(cand.x - prev.x) < 5:
					spaced = false
					break
			if spaced:
				placed.append(cand)
			i += stride if pass_idx == 0 else 1

	for idx: int in range(placed.size()):
		var c: Vector2i = placed[idx]
		var drip: WaterDripHazard = SCENE_WATER_DRIP.instantiate() as WaterDripHazard
		drip.name = "%s_%d" % [prefix, idx]
		drip.position = Vector2(float(c.x * ProcGenCore.TILE_SIZE) + 8.0, float((c.y + 1) * ProcGenCore.TILE_SIZE))
		drip.phase_offset_sec = fmod(float(idx) * 0.65 + float(posmod(seed_val, 7)) * 0.13, 2.2)
		room.entities_container.add_child(drip)


func _configure_surface_central_detour_portal(room: BaseRoom, result: ProcGenCore.ProcGenResult) -> Vector2:
	var w: int = result.grid_size.x
	var water_cols: Dictionary = {}
	for wc: Vector2i in result.water_cells:
		water_cols[wc.x] = true

	var ground_y: Dictionary = {}
	for sc: Vector2i in result.solid_cells:
		if water_cols.has(sc.x):
			continue
		if not ground_y.has(sc.x) or sc.y < int(ground_y[sc.x]):
			ground_y[sc.x] = sc.y

	var ow_cells: Dictionary = {}
	for plat: Dictionary in result.one_way_platforms:
		var start: Vector2i = plat.get("start", Vector2i.ZERO)
		var pw: int = int(plat.get("width", 0))
		for dx: int in range(pw):
			ow_cells[Vector2i(start.x + dx, start.y)] = true

	# Place the ground hatch flush ON solid dry surface ground (accessible from above, never floating in mid-air).
	var target_center: int = w / 2
	var chosen_x: int = -1
	var chosen_gy: int = 12

	for offset: int in range(0, w / 2 - 12):
		for dir_sign: int in [1, -1]:
			var cx: int = target_center + offset * dir_sign
			if cx < 12 or cx > w - 13:
				continue
			if (
				not ground_y.has(cx - 1) or not ground_y.has(cx) or not ground_y.has(cx + 1)
				or water_cols.has(cx - 2) or water_cols.has(cx - 1) or water_cols.has(cx) or water_cols.has(cx + 1) or water_cols.has(cx + 2)
			):
				continue
			var gy: int = int(ground_y[cx])
			if int(ground_y[cx - 1]) != gy or int(ground_y[cx + 1]) != gy:
				continue
			if ow_cells.has(Vector2i(cx, gy - 1)) or ow_cells.has(Vector2i(cx, gy - 2)):
				continue
			chosen_x = cx
			chosen_gy = gy
			break
		if chosen_x >= 0:
			break

	# Deterministic fallback if no 3-tile flat span matched: pick nearest dry ground column to center.
	if chosen_x < 0:
		for offset: int in range(0, w / 2 - 10):
			for dir_sign: int in [1, -1]:
				var cx: int = target_center + offset * dir_sign
				if cx >= 10 and cx <= w - 11 and ground_y.has(cx) and not water_cols.has(cx):
					chosen_x = cx
					chosen_gy = int(ground_y[cx])
					break
			if chosen_x >= 0:
				break

	if chosen_x < 0:
		chosen_x = target_center
		chosen_gy = 12

	var portal_feet: Vector2 = Vector2(float(chosen_x * ProcGenCore.TILE_SIZE) + 8.0, float(chosen_gy * ProcGenCore.TILE_SIZE))

	# Explicit [E] flush ground hatch (step onto it from above and press [E] to descend into Ruins).
	var portal: RoomPortal = SCENE_ROOM_PORTAL.instantiate() as RoomPortal
	portal.name = "PortalDetour"
	portal.persistent_id = &"s2_detour_portal"
	portal.is_ground_hatch = true
	portal.target_room_id = &"s2_ruins_detour"
	portal.target_spawn_id = &"entry_left"
	portal.portal_prompt_text = "[E] Descer pela Escotilha"
	portal.position = portal_feet
	room.entities_container.add_child(portal)

	var sign_x: int = chosen_x - 3
	for cand_x: int in [chosen_x - 3, chosen_x - 2, chosen_x + 3, chosen_x + 2]:
		if cand_x >= 6 and cand_x <= w - 7 and ground_y.has(cand_x) and not water_cols.has(cand_x):
			sign_x = cand_x
			break

	var sign_gy: int = int(ground_y.get(sign_x, chosen_gy))
	var sign_feet: Vector2 = Vector2(float(sign_x * ProcGenCore.TILE_SIZE) + 8.0, float(sign_gy * ProcGenCore.TILE_SIZE))

	var sign_detour: WarningSign = SCENE_WARNING_SIGN.instantiate() as WarningSign
	sign_detour.name = "WarningSignDetour"
	sign_detour.persistent_id = &"s2_forbidden_sign"
	sign_detour.warning_title = "ESCOTILHA CONDENADA — NÃO DESÇA"
	sign_detour.guide_warning_text = "ALERTA DO GUIA: Acesso subterrâneo contaminado. Mantenha-se na superfície e siga para o Posto Avançado Leste."
	sign_detour.position = sign_feet
	room.entities_container.add_child(sign_detour)

	# Return spawn sits on dry ground beside the warning sign (clear of the hatch).
	room.set_spawn_point(&"entry_detour", sign_feet)
	return portal_feet


func _configure_surface_west_upper_bunker_portal(room: BaseRoom, result: ProcGenCore.ProcGenResult) -> Vector2:
	var w: int = result.grid_size.x
	var water_cols: Dictionary = {}
	for wc: Vector2i in result.water_cells:
		water_cols[wc.x] = true
	var ground_y: Dictionary = {}
	for sc: Vector2i in result.solid_cells:
		if water_cols.has(sc.x):
			continue
		if not ground_y.has(sc.x) or sc.y < int(ground_y[sc.x]):
			ground_y[sc.x] = sc.y

	var chosen_x: int = 12
	var chosen_gy: int = 12
	var found: bool = false
	for cx: int in range(8, mini(w - 10, 28)):
		if (
			ground_y.has(cx - 1) and ground_y.has(cx) and ground_y.has(cx + 1)
			and not water_cols.has(cx - 1) and not water_cols.has(cx) and not water_cols.has(cx + 1)
		):
			var gy: int = int(ground_y[cx])
			if int(ground_y[cx - 1]) == gy and int(ground_y[cx + 1]) == gy:
				chosen_x = cx
				chosen_gy = gy
				found = true
				break
	if not found:
		var fallback_feet: Vector2 = _find_safe_dry_feet_px(result, 12)
		chosen_x = int(floorf(fallback_feet.x / float(ProcGenCore.TILE_SIZE)))
		chosen_gy = int(floorf(fallback_feet.y / float(ProcGenCore.TILE_SIZE)))

	var portal_feet: Vector2 = Vector2(float(chosen_x * ProcGenCore.TILE_SIZE) + 8.0, float(chosen_gy * ProcGenCore.TILE_SIZE))
	var upper_portal: RoomPortal = SCENE_ROOM_PORTAL.instantiate() as RoomPortal
	upper_portal.name = "PortalUpperBunker"
	upper_portal.persistent_id = &"s2_upper_bunker_access"
	upper_portal.is_ground_hatch = true
	upper_portal.requires_upper_bunker_access = true
	upper_portal.target_room_id = &"s3_upper_bunker"
	upper_portal.target_spawn_id = &"entry_left"
	upper_portal.portal_prompt_text = "[E] Descer ao Bunker Superior"
	upper_portal.locked_prompt_text = "[E] Escotilha do Bunker Superior (Selada)"
	upper_portal.locked_message_text = "Escotilha do setor oeste selada por contenção de contingência."
	upper_portal.position = portal_feet
	room.entities_container.add_child(upper_portal)
	room.set_spawn_point(&"entry_upper_bunker", portal_feet)
	return portal_feet


func _find_cave_floor_feet_px(result: ProcGenCore.ProcGenResult, preferred_x: int) -> Vector2:
	var solid_set: Dictionary = {}
	for sc: Vector2i in result.solid_cells:
		solid_set[sc] = true
	var water_set: Dictionary = {}
	for wc: Vector2i in result.water_cells:
		water_set[wc] = true

	var best_cell: Vector2i = Vector2i(-1, -1)
	var best_dist: int = 999999
	for x: int in range(6, result.grid_size.x - 10):
		for y: int in range(3, result.grid_size.y - 2):
			var c: Vector2i = Vector2i(x, y)
			var below: Vector2i = Vector2i(x, y + 1)
			var above: Vector2i = Vector2i(x, y - 1)
			if not solid_set.has(below) or water_set.has(below):
				continue
			if solid_set.has(c) or water_set.has(c) or solid_set.has(above) or water_set.has(above):
				continue
			var d: int = absi(x - preferred_x)
			if d < best_dist:
				best_dist = d
				best_cell = c
	if best_cell.x >= 0:
		return ProcGenCore.cell_to_feet_px(best_cell)
	return result.player_spawn + Vector2(24.0, 0.0)


func _spawn_narrative_relic(
	room: BaseRoom,
	node_name: String,
	relic_id: StringName,
	title: String,
	guide_caption: String,
	truth_caption: String,
	icon_path: String,
	art_path: String,
	frames_path: String,
	local_pos: Vector2
) -> void:
	var relic: NarrativeRelic = SCENE_NARRATIVE_RELIC.instantiate() as NarrativeRelic
	relic.name = node_name
	relic.relic_id = relic_id
	relic.persistent_id = relic_id
	relic.relic_title = title
	relic.guide_caption = guide_caption
	relic.truth_caption = truth_caption
	relic.icon_path = icon_path
	relic.art_path = art_path
	relic.frames_path = frames_path
	relic.position = local_pos
	room.entities_container.add_child(relic)


func _find_safe_dry_feet_px(
	result: ProcGenCore.ProcGenResult,
	preferred_x: int,
	avoid_world_x: float = INF,
	avoid_radius_x: float = 0.0
) -> Vector2:
	var water_cols: Dictionary = {}
	for wc: Vector2i in result.water_cells:
		water_cols[wc.x] = true
	var best_cell: Vector2i = Vector2i(preferred_x, 11)
	var best_dist: int = 999999
	for sc: Vector2i in result.solid_cells:
		if water_cols.has(sc.x) or sc.x < 6 or sc.x >= result.grid_size.x - 6 or sc.y < 3:
			continue
		if is_finite(avoid_world_x) and avoid_radius_x > 0.0:
			var col_px: float = float(sc.x * ProcGenCore.TILE_SIZE) + 8.0
			if absf(col_px - avoid_world_x) < avoid_radius_x:
				continue
		var d: int = absi(sc.x - preferred_x)
		if d < best_dist:
			best_dist = d
			best_cell = Vector2i(sc.x, sc.y - 1)
	return ProcGenCore.cell_to_feet_px(best_cell)


func _refresh_surface_mob_quota() -> void:
	var quota_ids: Array[StringName] = []
	var mob_room_map: Dictionary = {}
	for room_id: StringName in SURFACE_QUOTA_ROOM_IDS:
		var room: BaseRoom = _rooms.get(room_id, null) as BaseRoom
		if room == null or room.entities_container == null:
			continue
		for child: Node in room.entities_container.get_children():
			var mob: MobBase = child as MobBase
			if mob != null:
				var pid: StringName = mob.get_persistent_id()
				quota_ids.append(pid)
				mob_room_map[pid] = room_id
	GameState.set_surface_quota_mobs(quota_ids, mob_room_map)


func _refresh_required_doi_registry() -> void:
	var doc_ids: Array[StringName] = []
	for room_val: Variant in _rooms.values():
		var room: BaseRoom = room_val as BaseRoom
		if room == null or room.entities_container == null:
			continue
		for child: Node in room.entities_container.get_children():
			var doc_node: DataDocument = child as DataDocument
			if doc_node != null:
				var did: StringName = doc_node.get_document_id()
				if did != &"" and not doc_ids.has(did):
					doc_ids.append(did)
	GameState.set_required_doi_ids(doc_ids)


func _on_abyss_pool_body_entered(body: Node2D) -> void:
	if body != _player:
		return
	if _abyss_shutdown_in_progress:
		return
	if (
		not GameState.truth_discovered
		or GameState.nexus_bridge_extended
		or GuideManager.is_terminated
		or GuideManager.current_mode == GuideManager.GuideMode.HOSTILE
		or GameState.active_ending != GameState.EndingType.NONE
	):
		return
	_start_abyss_shutdown_sequence()


func _start_abyss_shutdown_sequence() -> void:
	if _abyss_shutdown_in_progress:
		return
	_abyss_shutdown_in_progress = true
	GameState.is_ending_sequence_active = true
	SaveManager.set_suppress_autosave(true)
	if _player != null:
		_player.start_abyss_shutdown_visual()

	if _abyss_fade_tween != null and _abyss_fade_tween.is_valid():
		_abyss_fade_tween.kill()

	if _transition_curtain != null and is_instance_valid(_transition_curtain):
		_transition_curtain.curtain_rect.color = _transition_curtain.curtain_color
		_transition_curtain.curtain_rect.modulate.a = 0.0
		_transition_curtain.curtain_rect.visible = true
		_abyss_fade_tween = create_tween()
		_abyss_fade_tween.tween_property(_transition_curtain.curtain_rect, "modulate:a", 0.92, 0.65)\
			.set_trans(Tween.TRANS_SINE)\
			.set_ease(Tween.EASE_IN)
		_abyss_fade_tween.tween_callback(_finish_abyss_shutdown_sequence)
	else:
		_finish_abyss_shutdown_sequence()


func _finish_abyss_shutdown_sequence() -> void:
	_abyss_shutdown_in_progress = false
	GameState.is_ending_sequence_active = false
	GameState.report_player_death(&"abyss_water")


func _spawn_all_dropped_items() -> void:
	for entry_val: Variant in GameState.dropped_items.values():
		if typeof(entry_val) == TYPE_DICTIONARY:
			_spawn_dropped_item_node(entry_val as Dictionary)


func _on_item_dropped(entry: Dictionary) -> void:
	_spawn_dropped_item_node(entry)
	var item_id: String = String(entry.get("id", ""))
	_last_event_log = "Item solto no chão: %s" % item_id


func _spawn_dropped_item_node(entry: Dictionary) -> void:
	var room_id: StringName = StringName(String(entry.get("room_id", "")))
	var room: BaseRoom = _rooms.get(room_id, null) as BaseRoom
	if room == null or room.entities_container == null:
		return

	var item_type: StringName = StringName(String(entry.get("type", "")))
	var item_id: StringName = StringName(String(entry.get("id", "")))
	if item_id == &"":
		return

	var node_name: String = "Dropped_%s" % String(item_id)
	var existing: Node = room.entities_container.get_node_or_null(node_name)
	if existing != null and is_instance_valid(existing):
		existing.queue_free()

	var world_pos: Vector2 = Vector2(float(entry.get("x", 0.0)), float(entry.get("y", 0.0)))
	var local_pos: Vector2 = world_pos - room.global_position
	var meta: Dictionary = entry.get("meta", {}) as Dictionary

	var item_node: CollectibleBase = null
	match item_type:
		&"quantum_key":
			var qkey: QuantumKey = SCENE_QUANTUM_KEY.instantiate() as QuantumKey
			qkey.persistent_id = item_id
			item_node = qkey
		&"complementary_key":
			var ckey: ComplementaryKey = SCENE_COMPLEMENTARY_KEY.instantiate() as ComplementaryKey
			ckey.persistent_id = item_id
			item_node = ckey
		&"access_module":
			var amod: AccessModule = SCENE_ACCESS_MODULE.instantiate() as AccessModule
			amod.persistent_id = item_id
			item_node = amod
		&"root_card":
			var rcard: RootCard = SCENE_ROOT_CARD.instantiate() as RootCard
			rcard.persistent_id = item_id
			item_node = rcard
		&"restore_drive":
			var rdrive: RestoreDrive = SCENE_RESTORE_DRIVE.instantiate() as RestoreDrive
			rdrive.persistent_id = item_id
			item_node = rdrive
		&"data_document":
			var doc: DataDocument = SCENE_DATA_DOCUMENT.instantiate() as DataDocument
			doc.document_id = item_id
			doc.persistent_id = item_id
			doc.document_title = String(meta.get("title", "Registro de Dados"))
			doc.document_doi = String(meta.get("doi", ""))
			item_node = doc
		&"narrative_relic":
			var relic: NarrativeRelic = SCENE_NARRATIVE_RELIC.instantiate() as NarrativeRelic
			relic.relic_id = item_id
			relic.persistent_id = item_id
			relic.relic_title = String(meta.get("title", "Artefato de Alpha-5"))
			relic.guide_caption = String(meta.get("guide_caption", ""))
			relic.truth_caption = String(meta.get("truth_caption", ""))
			relic.icon_path = String(meta.get("icon_path", ""))
			relic.art_path = String(meta.get("art_path", ""))
			relic.frames_path = String(meta.get("frames_path", ""))
			item_node = relic
		&"false_memory":
			var mem: FalseMemory = SCENE_FALSE_MEMORY.instantiate() as FalseMemory
			mem.memory_id = item_id
			mem.persistent_id = item_id
			mem.memory_text = String(meta.get("text", "Fragmento de Memória recuperado."))
			item_node = mem

	if item_node == null:
		return
	item_node.name = node_name
	item_node.is_dropped_instance = true
	item_node.position = local_pos
	room.entities_container.add_child(item_node)


func _on_room_portal_requested(target_room_id: StringName, target_spawn_id: StringName) -> void:
	if _transition_cooldown > 0.0 or _camera.is_transitioning() or (_transition_curtain != null and _transition_curtain.is_active()):
		return
	if GuideManager.current_mode == GuideManager.GuideMode.HOSTILE:
		return
	var target_room: BaseRoom = _rooms.get(target_room_id, null) as BaseRoom
	if target_room == null:
		return
	var spawn_key: StringName = target_spawn_id if target_spawn_id != &"" else &"default"
	var dest_pos: Vector2 = target_room.get_spawn_position(spawn_key)
	_transition_cooldown = transition_cooldown_sec
	_enter_room(target_room, dest_pos, false)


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
	for entry_val: Variant in GameState.dropped_items.values():
		if typeof(entry_val) == TYPE_DICTIONARY and StringName(String((entry_val as Dictionary).get("room_id", ""))) == _active_room.room_id:
			_spawn_dropped_item_node(entry_val as Dictionary)
	if SURFACE_QUOTA_ROOM_IDS.has(_active_room.room_id):
		_refresh_surface_mob_quota()
	_player.global_position = _active_room.get_spawn_position(&"default")
	_player.velocity = Vector2.ZERO
	GameState.set_last_safe_entry(_active_room.room_id, _player.global_position)

	_camera.set_static_framing(_active_room.uses_static_camera())
	_camera.request_instant_next_snap()
	_sector_parallax.set_pending_foreground_profile(
		_active_room.has_foreground,
		_active_room.get_effective_fg_profile()
	)
	_sector_parallax.set_pending_room_visual_context(
		_active_room.is_sheltered,
		_active_room.bg_variant_override,
		_active_room.use_room_tint_override,
		_active_room.room_tint_color
	)
	_sync_rain_exposure()
	GameState.set_active_no_drop_rects(_active_room.get_no_drop_world_rects())
	GameState.set_current_room(
		_active_room.room_id,
		_active_room.sector,
		_active_room.get_world_bounds(),
		_active_room.is_signal_dead_zone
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


func _append_sealed_bulkhead_wall(
	cells: Array[Vector2i],
	door_center_x_px: float,
	ceiling_bottom_row: int = 2,
	door_top_row: int = 10
) -> void:
	# BulkheadDoor is 48px tall on floor y=208 (rows 10..12), 20px solid width centered at door_center_x_px.
	# Sealing 2 columns [col-1, col] across rows [2..9] guarantees zero jump-over gap and clean 2x2 autotile.
	var right_col: int = int(roundf(door_center_x_px / 16.0))
	_append_rect_cells(cells, right_col - 1, ceiling_bottom_row, 2, door_top_row - ceiling_bottom_row)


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
	allow_autosave: bool = true,
	record_safe_entry: bool = true
) -> void:
	if record_safe_entry and target_room != null:
		GameState.set_last_safe_entry(target_room.room_id, player_global_pos)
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
	_sector_parallax.set_pending_room_visual_context(
		_active_room.is_sheltered,
		_active_room.bg_variant_override,
		_active_room.use_room_tint_override,
		_active_room.room_tint_color
	)

	_sync_rain_exposure()
	GameState.set_active_no_drop_rects(_active_room.get_no_drop_world_rects())
	GameState.set_current_room(
		_active_room.room_id,
		_active_room.sector,
		_active_room.get_world_bounds(),
		_active_room.is_signal_dead_zone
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
	if GuideManager.current_mode == GuideManager.GuideMode.HOSTILE or _hostile_controller.is_encounter_active():
		_hostile_controller.clear_encounter()
		GameState.set_nexus_restoration_progress(0, false)
		GuideManager.set_mode(GuideManager.GuideMode.OFFLINE)
		var room_chamber: BaseRoom = _rooms.get(&"s3_nexus_chamber", null) as BaseRoom
		if room_chamber != null:
			if _nexus_screen != null and is_instance_valid(_nexus_screen) and _nexus_screen.is_terminal_open():
				_nexus_screen.close_terminal()
			var chamber_spawn: Vector2 = room_chamber.get_spawn_position(&"terminal_respawn")
			_commit_room_switch(room_chamber, chamber_spawn, true)
			GameState.set_last_safe_entry(room_chamber.room_id, chamber_spawn)
			_player.respawn_at(chamber_spawn)
			SaveManager.request_autosave(&"boss_reset_respawn")
			return
	var spawn_pos: Vector2 = _active_room.get_spawn_position(&"default")
	if GameState.has_last_safe_entry and GameState.last_safe_entry_room_id == _active_room.room_id:
		if _active_room.get_world_bounds().grow(16.0).has_point(GameState.last_safe_entry_pos):
			spawn_pos = GameState.last_safe_entry_pos
	_player.respawn_at(spawn_pos)


func _on_player_health_changed(current_hp: float, max_hp: float) -> void:
	_latest_hp = current_hp
	_latest_max_hp = max_hp


func _on_player_stamina_changed(current_stamina: float, max_stamina: float) -> void:
	_latest_stamina = current_stamina
	_latest_max_stamina = max_stamina


func _on_player_pulse_energy_changed(current_energy: float, max_energy: float, regen_locked: bool) -> void:
	_latest_pulse_energy = current_energy
	_latest_max_pulse_energy = max_energy
	_latest_pulse_locked = regen_locked


func _on_interaction_prompt_changed(is_visible: bool, prompt_text: String) -> void:
	_active_prompt_text = prompt_text if is_visible else ""


func _on_false_memory_collected(memory_id: StringName, total_collected: int) -> void:
	_last_event_log = "Memory %s collected (%d)" % [String(memory_id), total_collected]


func _on_quantum_key_acquired() -> void:
	_last_event_log = "Quantum Key acquired!"


func _on_document_collected(_doc_id: StringName, title: String, doi: String, _total: int) -> void:
	_last_event_log = "Doc: %s [DOI: %s]" % [title, doi]


func _on_rsa_terminal_interacted(_terminal_id: StringName, state: StringName, has_key: bool) -> void:
	if state == &"sanctuary_truth":
		_last_event_log = "Sanctuary Archive READ (truth_discovered=true)"
	elif state == &"sanctuary_locked":
		_last_event_log = "Sanctuary Archive LOCKED (credentials pending)"
	elif state == &"consolidation_complete":
		_last_event_log = "Consolidation COMPLETE (bridge=ON, RootCard=%s, RestoreDrive=%s)" % [str(GameState.has_root_card), str(GameState.has_restore_drive)]
	elif state == &"consolidation_incomplete":
		_last_event_log = "Consolidation INCOMPLETE"
	elif state == &"decrypted":
		_last_event_log = "RSA Station DECRYPTED (DOIs=%d/%d)" % [GameState.get_decrypted_document_count(), GameState.get_collected_document_count()]
	elif not has_key:
		_last_event_log = "RSA Station LOCKED (Quantum Key required)"


func _on_guide_message_requested(text: String, _msg_type: GuideManager.MessageType, _duration: float) -> void:
	_last_event_log = text


func _update_debug_hud() -> void:
	var room_name: String = String(_active_room.room_id) if _active_room != null else "none"
	var seed_suffix: String = ""
	if _active_room != null and _active_room.use_procedural_gen:
		seed_suffix = " (seed=%d)" % int(_proc_room_seeds.get(_active_room.room_id, 0))
	var hazard_label: String = "ÁGUA!" if _player.is_in_water() else ("CHUVA!" if _player.is_taking_rain_damage() else ("ABRIGO" if _player.is_exposed_to_rain else "SECO"))
	var anim_name: String = String(_player.get_current_animation_name())
	var key_label: String = "SIM" if GameState.has_quantum_key else "NÃO"
	var access_label: String = "SIM" if GameState.has_access_module else "NÃO"
	var truth_label: String = "SIM" if GameState.truth_discovered else "NÃO"
	var pulse_pct: float = (100.0 * _latest_pulse_energy / maxf(_latest_max_pulse_energy, 1.0))
	var pulse_label: String = "%.0f%%%s" % [pulse_pct, " (TRAVADO)" if _latest_pulse_locked else ""]
	var prompt_line: String = ("  |  Foco: %s" % _active_prompt_text) if not _active_prompt_text.is_empty() else ""
	var event_line: String = ("\nLog: %s" % _last_event_log) if not _last_event_log.is_empty() else ""
	var conv_label: String = (
		"%d/%d" % [GameState.get_surface_quota_converted_count(), GameState.total_surface_mobs]
		if GameState.total_surface_mobs > 0
		else "%d" % GameState.mobs_converted
	)
	var dev_suffix: String = (
		"  |  Dev: [1/2/3] Clima [B] Boss [Tab] Sala [R] Re-seed"
		if dev_mode_enabled
		else ""
	)
	_debug_label.text = (
		"Sala: %s%s  |  Clima: %s  |  Anim: %s  |  HP: %.0f/%.0f  |  Pulso: %s  |  Env: %s  |  Norm: %s  |  Chave: %s  Acesso: %s  Doc: %d  Rel: %d  Verdade: %s%s\n"
		+ "[A/D] Mover  [Shift] Correr  [Espaço/W] Pular  [E] Interagir  [F/LMB] Pulso  [X] Selecionar  [I] Inspecionar  [G] Soltar  [Q] Guia  [F3] Telemetria%s%s"
	) % [
		room_name,
		seed_suffix,
		_sector_parallax.current_climate_label,
		anim_name,
		_latest_hp,
		_latest_max_hp,
		pulse_label,
		hazard_label,
		conv_label,
		key_label,
		access_label,
		GameState.get_collected_document_count(),
		GameState.get_collected_relic_count(),
		truth_label,
		prompt_line,
		dev_suffix,
		event_line,
	]
