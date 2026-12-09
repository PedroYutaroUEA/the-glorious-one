extends Node

signal save_written(reason: StringName, path: String)
signal save_loaded(data: Dictionary)
signal settings_changed()

const SCHEMA_VERSION: int = 1
const DEFAULT_SAVE_PATH: String = "user://savegame.json"
const DEFAULT_SETTINGS_PATH: String = "user://settings.cfg"

const SECTOR_NAMES: Dictionary = {
	GameState.SectorId.CAPSULE: "CAPSULE",
	GameState.SectorId.SURFACE: "SURFACE",
	GameState.SectorId.CAVES_RUINS: "CAVES_RUINS",
	GameState.SectorId.HIDDEN_TERMINAL: "HIDDEN_TERMINAL",
}

const PHASE_NAMES: Dictionary = {
	TimeManager.Phase.DAY: "DAY",
	TimeManager.Phase.NIGHT: "NIGHT",
}

const GUIDE_MODE_NAMES: Dictionary = {
	GuideManager.GuideMode.PASSIVE: "PASSIVE",
	GuideManager.GuideMode.ALARMIST: "ALARMIST",
	GuideManager.GuideMode.INTERFERENCE: "INTERFERENCE",
	GuideManager.GuideMode.OFFLINE: "OFFLINE",
	GuideManager.GuideMode.HOSTILE: "HOSTILE",
}

const ENDING_NAMES: Dictionary = {
	GameState.EndingType.NONE: "NONE",
	GameState.EndingType.SHUTDOWN: "SHUTDOWN",
	GameState.EndingType.OBEDIENCE: "OBEDIENCE",
	GameState.EndingType.PROTOCOL_RUPTURE: "PROTOCOL_RUPTURE",
}

var save_file_path: String = DEFAULT_SAVE_PATH
var settings_file_path: String = DEFAULT_SETTINGS_PATH

var autosave_enabled: bool = true
var allow_autosave_when_embedded: bool = false

var master_volume: float = 1.0
var sfx_volume: float = 1.0
var fullscreen_enabled: bool = false
var debug_canvas_enabled: bool = false

var _suppress_autosave: bool = false
var _active_world: Node = null
var _pending_continue_data: Dictionary = {}


func _ready() -> void:
	_ensure_audio_buses()
	load_settings()
	apply_settings()
	_connect_autosave_signals()


func _connect_autosave_signals() -> void:
	if not GameState.quantum_key_acquired.is_connected(_on_quantum_key_acquired):
		GameState.quantum_key_acquired.connect(_on_quantum_key_acquired)
	if not GameState.complementary_key_acquired.is_connected(_on_complementary_key_acquired):
		GameState.complementary_key_acquired.connect(_on_complementary_key_acquired)
	if not GameState.access_module_acquired.is_connected(_on_access_module_acquired):
		GameState.access_module_acquired.connect(_on_access_module_acquired)
	if not GameState.root_card_acquired.is_connected(_on_root_card_acquired):
		GameState.root_card_acquired.connect(_on_root_card_acquired)
	if not GameState.restore_drive_acquired.is_connected(_on_restore_drive_acquired):
		GameState.restore_drive_acquired.connect(_on_restore_drive_acquired)
	if not GameState.consolidation_completed_changed.is_connected(_on_consolidation_completed_changed):
		GameState.consolidation_completed_changed.connect(_on_consolidation_completed_changed)
	if not GameState.nexus_bridge_state_changed.is_connected(_on_nexus_bridge_state_changed):
		GameState.nexus_bridge_state_changed.connect(_on_nexus_bridge_state_changed)
	if not GameState.nexus_restoration_changed.is_connected(_on_nexus_restoration_changed):
		GameState.nexus_restoration_changed.connect(_on_nexus_restoration_changed)
	if not GameState.document_collected.is_connected(_on_document_collected):
		GameState.document_collected.connect(_on_document_collected)
	if not GameState.document_decrypted.is_connected(_on_document_decrypted):
		GameState.document_decrypted.connect(_on_document_decrypted)
	if not GameState.truth_discovered_changed.is_connected(_on_truth_discovered_changed):
		GameState.truth_discovered_changed.connect(_on_truth_discovered_changed)
	if not GameState.relic_collected.is_connected(_on_relic_collected):
		GameState.relic_collected.connect(_on_relic_collected)
	if not GameState.false_memory_collected.is_connected(_on_false_memory_collected):
		GameState.false_memory_collected.connect(_on_false_memory_collected)
	if not GameState.item_dropped.is_connected(_on_item_dropped):
		GameState.item_dropped.connect(_on_item_dropped)
	if not GameState.rsa_terminal_interacted.is_connected(_on_rsa_terminal_interacted):
		GameState.rsa_terminal_interacted.connect(_on_rsa_terminal_interacted)
	if not GameState.mob_converted.is_connected(_on_mob_converted):
		GameState.mob_converted.connect(_on_mob_converted)
	if not GuideManager.guide_os_terminated.is_connected(_on_guide_os_terminated):
		GuideManager.guide_os_terminated.connect(_on_guide_os_terminated)


func _ensure_audio_buses() -> void:
	if AudioServer.get_bus_index(&"SFX") == -1:
		var idx: int = AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, &"SFX")
		AudioServer.set_bus_send(idx, &"Master")


func register_world_controller(world: Node) -> void:
	_active_world = world


func unregister_world_controller(world: Node) -> void:
	if _active_world == world:
		_active_world = null


func set_suppress_autosave(suppressed: bool) -> void:
	_suppress_autosave = suppressed


func is_autosave_suppressed() -> bool:
	return _suppress_autosave


# ==============================================================================
# SETTINGS (user://settings.cfg)
# ==============================================================================

func load_settings() -> void:
	master_volume = 1.0
	sfx_volume = 1.0
	fullscreen_enabled = false
	debug_canvas_enabled = false

	if not FileAccess.file_exists(settings_file_path):
		return

	var cfg: ConfigFile = ConfigFile.new()
	var err: Error = cfg.load(settings_file_path)
	if err != OK:
		return

	master_volume = clampf(float(cfg.get_value("audio", "master_volume", 1.0)), 0.0, 1.0)
	sfx_volume = clampf(float(cfg.get_value("audio", "sfx_volume", 1.0)), 0.0, 1.0)
	fullscreen_enabled = bool(cfg.get_value("display", "fullscreen", false))
	debug_canvas_enabled = bool(cfg.get_value("debug", "debug_canvas_enabled", false))


func save_settings() -> Error:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("audio", "master_volume", clampf(master_volume, 0.0, 1.0))
	cfg.set_value("audio", "sfx_volume", clampf(sfx_volume, 0.0, 1.0))
	cfg.set_value("display", "fullscreen", fullscreen_enabled)
	cfg.set_value("debug", "debug_canvas_enabled", debug_canvas_enabled)
	return cfg.save(settings_file_path)


func apply_settings() -> void:
	_ensure_audio_buses()
	_apply_bus_volume(&"Master", master_volume)
	_apply_bus_volume(&"SFX", sfx_volume)

	if DisplayServer.get_name() != "headless" and not OS.has_feature("web"):
		var target_mode: DisplayServer.WindowMode = (
			DisplayServer.WINDOW_MODE_FULLSCREEN
			if fullscreen_enabled
			else DisplayServer.WINDOW_MODE_WINDOWED
		)
		if DisplayServer.window_get_mode() != target_mode:
			DisplayServer.window_set_mode(target_mode)

	settings_changed.emit()


func set_master_volume(linear_value: float, persist: bool = true) -> void:
	master_volume = clampf(linear_value, 0.0, 1.0)
	apply_settings()
	if persist:
		save_settings()


func set_sfx_volume(linear_value: float, persist: bool = true) -> void:
	sfx_volume = clampf(linear_value, 0.0, 1.0)
	apply_settings()
	if persist:
		save_settings()


func set_fullscreen_enabled(enabled: bool, persist: bool = true) -> void:
	fullscreen_enabled = enabled
	apply_settings()
	if persist:
		save_settings()


func set_debug_canvas_enabled(enabled: bool, persist: bool = true) -> void:
	debug_canvas_enabled = enabled
	apply_settings()
	if persist:
		save_settings()


func _apply_bus_volume(bus_name: StringName, linear_value: float) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	var clamped: float = clampf(linear_value, 0.0, 1.0)
	if clamped <= 0.001:
		AudioServer.set_bus_mute(idx, true)
		AudioServer.set_bus_volume_db(idx, -80.0)
	else:
		AudioServer.set_bus_mute(idx, false)
		AudioServer.set_bus_volume_db(idx, linear_to_db(clamped))


# ==============================================================================
# SAVEGAME (user://savegame.json)
# ==============================================================================

func has_save_file() -> bool:
	return FileAccess.file_exists(save_file_path)


func has_valid_save() -> bool:
	return not load_save_data().is_empty()


func get_save_summary() -> Dictionary:
	if not has_save_file():
		return {"valid": false, "corrupted": false}
	var data: Dictionary = load_save_data()
	if data.is_empty():
		return {"valid": false, "corrupted": true}
	var world_data: Dictionary = data["world"]
	var time_data: Dictionary = data["time"]
	var guide_data: Dictionary = data["guide"]
	return {
		"valid": true,
		"corrupted": false,
		"room_id": world_data["current_room_id"] as StringName,
		"sector_name": String(SECTOR_NAMES.get(world_data["current_sector"], "CAPSULE")),
		"day_count": int(time_data["day_count"]),
		"phase_name": String(PHASE_NAMES.get(time_data["phase"], "DAY")),
		"is_terminated": bool(guide_data["is_terminated"]),
	}


func delete_save() -> void:
	if FileAccess.file_exists(save_file_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_file_path))
	var tmp_path: String = save_file_path + ".tmp"
	if FileAccess.file_exists(tmp_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))


func build_save_payload() -> Dictionary:
	var room_seeds_out: Dictionary = {}
	for room_key: Variant in GameState.room_seeds.keys():
		room_seeds_out[String(room_key)] = int(GameState.room_seeds[room_key])

	var memories_out: Array[String] = []
	for mem_id: StringName in GameState.collected_memories:
		memories_out.append(String(mem_id))

	var memory_texts_out: Dictionary = {}
	for mk: Variant in GameState.collected_memory_texts.keys():
		memory_texts_out[String(mk)] = String(GameState.collected_memory_texts[mk])

	var carried_out: Array[Dictionary] = []
	for item_entry: Dictionary in GameState.carried_item_stack:
		carried_out.append({
			"type": String(item_entry.get("type", "")),
			"id": String(item_entry.get("id", "")),
			"meta": (item_entry.get("meta", {}) as Dictionary).duplicate(true),
		})

	var dropped_out: Dictionary = {}
	for drop_key: Variant in GameState.dropped_items.keys():
		var d_val: Variant = GameState.dropped_items[drop_key]
		if typeof(d_val) == TYPE_DICTIONARY:
			var dd: Dictionary = d_val as Dictionary
			dropped_out[String(drop_key)] = {
				"type": String(dd.get("type", "")),
				"id": String(dd.get("id", String(drop_key))),
				"room_id": String(dd.get("room_id", "")),
				"x": float(dd.get("x", 0.0)),
				"y": float(dd.get("y", 0.0)),
				"meta": (dd.get("meta", {}) as Dictionary).duplicate(true),
			}

	var documents_out: Dictionary = {}
	for doc_key: Variant in GameState.collected_documents.keys():
		var info: Dictionary = GameState.collected_documents[doc_key] as Dictionary
		var doc_sn: StringName = StringName(String(doc_key))
		documents_out[String(doc_key)] = {
			"title": String(info.get("title", "")),
			"doi": String(info.get("doi", "")),
			"decrypted": GameState.is_document_decrypted(doc_sn) or bool(info.get("decrypted", false)),
		}

	var decrypted_docs_out: Dictionary = {}
	for dec_key: Variant in GameState.decrypted_documents.keys():
		if bool(GameState.decrypted_documents[dec_key]):
			decrypted_docs_out[String(dec_key)] = true

	var relics_out: Dictionary = {}
	for rel_key: Variant in GameState.collected_relics.keys():
		var r_info: Dictionary = GameState.collected_relics[rel_key] as Dictionary
		relics_out[String(rel_key)] = {
			"title": String(r_info.get("title", "")),
			"guide_caption": String(r_info.get("guide_caption", "")),
			"truth_caption": String(r_info.get("truth_caption", "")),
			"icon_path": String(r_info.get("icon_path", "")),
			"art_path": String(r_info.get("art_path", "")),
			"frames_path": String(r_info.get("frames_path", "")),
		}

	var opened_doors_out: Dictionary = {}
	for door_key: Variant in GameState.opened_doors.keys():
		opened_doors_out[String(door_key)] = bool(GameState.opened_doors[door_key])

	var mechanisms_out: Dictionary = {}
	for mech_key: Variant in GameState.mechanism_states.keys():
		mechanisms_out[String(mech_key)] = bool(GameState.mechanism_states[mech_key])

	var terminals_out: Dictionary = {}
	for term_key: Variant in GameState.terminal_states.keys():
		terminals_out[String(term_key)] = String(GameState.terminal_states[term_key])

	var capsules_out: Dictionary = {}
	for cap_key: Variant in GameState.capsule_states.keys():
		capsules_out[String(cap_key)] = String(GameState.capsule_states[cap_key])

	var signs_out: Dictionary = {}
	for sign_key: Variant in GameState.triggered_signs.keys():
		signs_out[String(sign_key)] = bool(GameState.triggered_signs[sign_key])

	var converted_mobs_out: Dictionary = {}
	for mob_key: Variant in GameState.converted_mobs.keys():
		var mob_val: Variant = GameState.converted_mobs[mob_key]
		if typeof(mob_val) == TYPE_DICTIONARY:
			var md: Dictionary = mob_val as Dictionary
			converted_mobs_out[String(mob_key)] = {
				"x": float(md.get("x", 0.0)),
				"y": float(md.get("y", 0.0)),
				"facing": int(md.get("facing", -1)),
			}
		else:
			converted_mobs_out[String(mob_key)] = {}

	var world_extra: Dictionary = {}
	if _active_world != null and is_instance_valid(_active_world) and _active_world.has_method(&"export_world_save_state"):
		world_extra = _active_world.call(&"export_world_save_state") as Dictionary

	return {
		"schema_version": SCHEMA_VERSION,
		"saved_at_unix": int(Time.get_unix_time_from_system()),
		"world": {
			"world_seed": int(GameState.world_seed),
			"room_seeds": room_seeds_out,
			"current_room_id": String(GameState.current_room_id),
			"current_sector": String(SECTOR_NAMES.get(GameState.current_sector, "CAPSULE")),
		},
		"time": {
			"day_count": int(TimeManager.day_count),
			"phase": String(PHASE_NAMES.get(TimeManager.current_phase, "DAY")),
			"elapsed_time": float(TimeManager.elapsed_time),
		},
		"guide": {
			"is_terminated": bool(GuideManager.is_terminated),
			"current_mode": String(GUIDE_MODE_NAMES.get(GuideManager.current_mode, "PASSIVE")),
			"signal_integrity": float(GuideManager.signal_integrity),
			"directional_hint": GuideManager.get_directional_hint_state(),
		},
		"game_state": {
			"mobs_converted": int(GameState.mobs_converted),
			"total_surface_mobs": int(GameState.total_surface_mobs),
			"has_quantum_key": bool(GameState.has_quantum_key),
			"has_complementary_key": bool(GameState.has_complementary_key),
			"has_access_module": bool(GameState.has_access_module),
			"has_root_card": bool(GameState.has_root_card),
			"has_restore_drive": bool(GameState.has_restore_drive),
			"consolidation_completed": bool(GameState.consolidation_completed),
			"truth_discovered": bool(GameState.truth_discovered),
			"abyss_access_unlocked": bool(GameState.abyss_access_unlocked),
			"upper_bunker_access_unlocked": bool(GameState.upper_bunker_access_unlocked),
			"nexus_bridge_extended": bool(GameState.nexus_bridge_extended),
			"nexus_restoration_percent": int(GameState.nexus_restoration_percent),
			"nexus_interrupted_once": bool(GameState.nexus_interrupted_once),
			"obedience_ending_seen": bool(GameState.obedience_ending_seen),
			"last_safe_entry_room_id": String(GameState.last_safe_entry_room_id),
			"last_safe_entry_x": float(GameState.last_safe_entry_pos.x),
			"last_safe_entry_y": float(GameState.last_safe_entry_pos.y),
			"has_last_safe_entry": bool(GameState.has_last_safe_entry),
			"active_ending": String(ENDING_NAMES.get(GameState.active_ending, "NONE")),
			"collected_memories": memories_out,
			"collected_memory_texts": memory_texts_out,
			"collected_documents": documents_out,
			"decrypted_documents": decrypted_docs_out,
			"collected_relics": relics_out,
			"carried_item_stack": carried_out,
			"selected_item_index": int(GameState.selected_item_index),
			"dropped_items": dropped_out,
			"opened_doors": opened_doors_out,
			"mechanism_states": mechanisms_out,
			"terminal_states": terminals_out,
			"capsule_states": capsules_out,
			"triggered_signs": signs_out,
			"converted_mobs": converted_mobs_out,
		},
		"player": world_extra.get("player", {}),
		"guide_director": world_extra.get("guide_director", {}),
		"rsa_screen": world_extra.get("rsa_screen", {}),
		"sentries": world_extra.get("sentries", {}),
		"bossfight": world_extra.get("bossfight", {"active": false}),
	}


func save_game(reason: StringName = &"manual") -> bool:
	var payload: Dictionary = build_save_payload()
	var json_text: String = JSON.stringify(payload, "\t")
	var tmp_path: String = save_file_path + ".tmp"

	var tmp_file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if tmp_file == null:
		return false
	tmp_file.store_string(json_text)
	tmp_file.flush()
	tmp_file.close()

	var abs_tmp: String = ProjectSettings.globalize_path(tmp_path)
	var abs_dst: String = ProjectSettings.globalize_path(save_file_path)
	var rename_err: Error = DirAccess.rename_absolute(abs_tmp, abs_dst)
	if rename_err != OK:
		if FileAccess.file_exists(save_file_path):
			DirAccess.remove_absolute(abs_dst)
		rename_err = DirAccess.rename_absolute(abs_tmp, abs_dst)
		if rename_err != OK:
			var fallback_file: FileAccess = FileAccess.open(save_file_path, FileAccess.WRITE)
			if fallback_file == null:
				return false
			fallback_file.store_string(json_text)
			fallback_file.flush()
			fallback_file.close()
			DirAccess.remove_absolute(abs_tmp)

	save_written.emit(reason, save_file_path)
	return true


func load_save_data() -> Dictionary:
	if not FileAccess.file_exists(save_file_path):
		return {}
	var raw_text: String = FileAccess.get_file_as_string(save_file_path)
	if raw_text.strip_edges().is_empty():
		return {}
	return parse_and_normalize_save(raw_text)


func parse_and_normalize_save(raw_text: String) -> Dictionary:
	var json: JSON = JSON.new()
	if json.parse(raw_text) != OK:
		return {}
	var parsed: Variant = json.data
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}

	var root: Dictionary = parsed as Dictionary
	var version_var: Variant = root.get("schema_version", null)
	if not _is_numeric(version_var) or int(version_var) != SCHEMA_VERSION:
		return {}

	var world_raw: Variant = root.get("world", null)
	var time_raw: Variant = root.get("time", null)
	var guide_raw: Variant = root.get("guide", null)
	var gs_raw: Variant = root.get("game_state", null)
	if (
		typeof(world_raw) != TYPE_DICTIONARY
		or typeof(time_raw) != TYPE_DICTIONARY
		or typeof(guide_raw) != TYPE_DICTIONARY
		or typeof(gs_raw) != TYPE_DICTIONARY
	):
		return {}

	var world_dict: Dictionary = world_raw as Dictionary
	var time_dict: Dictionary = time_raw as Dictionary
	var guide_dict: Dictionary = guide_raw as Dictionary
	var gs_dict: Dictionary = gs_raw as Dictionary

	if not _is_numeric(world_dict.get("world_seed", null)):
		return {}
	if typeof(world_dict.get("current_room_id", null)) != TYPE_STRING:
		return {}

	var room_seeds_raw: Variant = world_dict.get("room_seeds", {})
	if typeof(room_seeds_raw) != TYPE_DICTIONARY:
		return {}
	var norm_room_seeds: Dictionary = {}
	for k: Variant in (room_seeds_raw as Dictionary).keys():
		var seed_v: Variant = (room_seeds_raw as Dictionary)[k]
		if _is_numeric(seed_v):
			var rk: StringName = StringName(String(k))
			if rk != &"":
				norm_room_seeds[rk] = int(round(float(seed_v)))

	var norm_memories: Array[StringName] = []
	var mem_raw: Variant = gs_dict.get("collected_memories", [])
	if typeof(mem_raw) != TYPE_ARRAY:
		return {}
	for m_item: Variant in (mem_raw as Array):
		var m_sn: StringName = StringName(String(m_item))
		if m_sn != &"" and not norm_memories.has(m_sn):
			norm_memories.append(m_sn)

	var norm_decrypted_docs: Dictionary = _normalize_bool_map(gs_dict.get("decrypted_documents", {}))
	var norm_docs: Dictionary = {}
	var docs_raw: Variant = gs_dict.get("collected_documents", {})
	if typeof(docs_raw) != TYPE_DICTIONARY:
		return {}
	for dk: Variant in (docs_raw as Dictionary).keys():
		var d_sn: StringName = StringName(String(dk))
		var d_val: Variant = (docs_raw as Dictionary)[dk]
		if d_sn != &"" and typeof(d_val) == TYPE_DICTIONARY:
			var d_dict: Dictionary = d_val as Dictionary
			var is_dec: bool = bool(d_dict.get("decrypted", false)) or bool(norm_decrypted_docs.get(d_sn, false))
			if is_dec:
				norm_decrypted_docs[d_sn] = true
			norm_docs[d_sn] = {
				"title": String(d_dict.get("title", "")),
				"doi": String(d_dict.get("doi", "")),
				"decrypted": is_dec,
			}

	var norm_relics: Dictionary = _normalize_relics_map(gs_dict.get("collected_relics", {}))
	var norm_doors: Dictionary = _normalize_bool_map(gs_dict.get("opened_doors", {}))
	var norm_mechs: Dictionary = _normalize_bool_map(gs_dict.get("mechanism_states", {}))
	var norm_signs: Dictionary = _normalize_bool_map(gs_dict.get("triggered_signs", {}))
	var norm_terminals: Dictionary = _normalize_string_name_map(gs_dict.get("terminal_states", {}))
	var norm_capsules: Dictionary = _normalize_string_name_map(gs_dict.get("capsule_states", {}))
	var norm_converted_mobs: Dictionary = _normalize_converted_mobs_map(gs_dict.get("converted_mobs", {}))
	var norm_mem_texts: Dictionary = _normalize_string_map(gs_dict.get("collected_memory_texts", {}))
	var norm_carried: Array[Dictionary] = _normalize_carried_stack(gs_dict.get("carried_item_stack", []))
	var norm_dropped: Dictionary = _normalize_dropped_items_map(gs_dict.get("dropped_items", {}))
	var norm_sentries: Dictionary = _normalize_sentries_map(root.get("sentries", {}))

	var hint_raw: Variant = guide_dict.get("directional_hint", {})
	var norm_hint: Dictionary = _normalize_directional_hint(hint_raw)
	var norm_player: Dictionary = _normalize_player_dict(root.get("player", {}))
	var norm_director: Dictionary = _normalize_director_dict(root.get("guide_director", {}))
	var norm_rsa: Dictionary = _normalize_rsa_dict(root.get("rsa_screen", {}))
	var norm_boss: Dictionary = _normalize_boss_dict(root.get("bossfight", {}))

	return {
		"schema_version": SCHEMA_VERSION,
		"saved_at_unix": int(round(float(root.get("saved_at_unix", 0)))),
		"world": {
			"world_seed": int(round(float(world_dict["world_seed"]))),
			"room_seeds": norm_room_seeds,
			"current_room_id": StringName(String(world_dict["current_room_id"])),
			"current_sector": _parse_sector_id(world_dict.get("current_sector", "CAPSULE")),
		},
		"time": {
			"day_count": maxi(int(round(float(time_dict.get("day_count", 1)))), 1),
			"phase": _parse_phase(time_dict.get("phase", "DAY")),
			"elapsed_time": maxf(float(time_dict.get("elapsed_time", 0.0)), 0.0),
		},
		"guide": {
			"is_terminated": bool(guide_dict.get("is_terminated", false)),
			"current_mode": _parse_guide_mode(guide_dict.get("current_mode", "PASSIVE")),
			"signal_integrity": clampf(float(guide_dict.get("signal_integrity", 100.0)), 0.0, 100.0),
			"directional_hint": norm_hint,
		},
		"game_state": {
			"mobs_converted": maxi(int(round(float(gs_dict.get("mobs_converted", 0)))), 0),
			"total_surface_mobs": maxi(int(round(float(gs_dict.get("total_surface_mobs", 0)))), 0),
			"has_quantum_key": bool(gs_dict.get("has_quantum_key", false)),
			"has_complementary_key": bool(gs_dict.get("has_complementary_key", false)),
			"has_access_module": bool(gs_dict.get("has_access_module", false)),
			"has_root_card": bool(gs_dict.get("has_root_card", false)),
			"has_restore_drive": bool(gs_dict.get("has_restore_drive", false)),
			"consolidation_completed": bool(gs_dict.get("consolidation_completed", false)),
			"truth_discovered": bool(gs_dict.get("truth_discovered", false)),
			"abyss_access_unlocked": bool(gs_dict.get("abyss_access_unlocked", bool(gs_dict.get("truth_discovered", false)))),
			"upper_bunker_access_unlocked": bool(gs_dict.get("upper_bunker_access_unlocked", bool(gs_dict.get("truth_discovered", false)))),
			"nexus_bridge_extended": bool(gs_dict.get("nexus_bridge_extended", false)),
			"nexus_restoration_percent": _normalize_nexus_percent(gs_dict.get("nexus_restoration_percent", 0)),
			"nexus_interrupted_once": bool(gs_dict.get("nexus_interrupted_once", false)),
			"obedience_ending_seen": bool(gs_dict.get("obedience_ending_seen", false)),
			"last_safe_entry_room_id": StringName(String(gs_dict.get("last_safe_entry_room_id", ""))),
			"last_safe_entry_x": float(gs_dict.get("last_safe_entry_x", 0.0)),
			"last_safe_entry_y": float(gs_dict.get("last_safe_entry_y", 0.0)),
			"has_last_safe_entry": bool(gs_dict.get("has_last_safe_entry", false)),
			"active_ending": _parse_ending_type(gs_dict.get("active_ending", "NONE")),
			"collected_memories": norm_memories,
			"collected_memory_texts": norm_mem_texts,
			"collected_documents": norm_docs,
			"decrypted_documents": norm_decrypted_docs,
			"collected_relics": norm_relics,
			"carried_item_stack": norm_carried,
			"selected_item_index": int(round(float(gs_dict.get("selected_item_index", -1)))),
			"dropped_items": norm_dropped,
			"opened_doors": norm_doors,
			"mechanism_states": norm_mechs,
			"terminal_states": norm_terminals,
			"capsule_states": norm_capsules,
			"triggered_signs": norm_signs,
			"converted_mobs": norm_converted_mobs,
		},
		"player": norm_player,
		"guide_director": norm_director,
		"rsa_screen": norm_rsa,
		"sentries": norm_sentries,
		"bossfight": norm_boss,
	}


func apply_autoload_state(data: Dictionary) -> void:
	if data.is_empty():
		return

	var world_data: Dictionary = data["world"]
	var time_data: Dictionary = data["time"]
	var guide_data: Dictionary = data["guide"]
	var gs_data: Dictionary = data["game_state"]

	GameState.reset_state(int(world_data["world_seed"]))
	for rk: Variant in (world_data["room_seeds"] as Dictionary).keys():
		GameState.set_room_seed(StringName(rk), int(world_data["room_seeds"][rk]))
	GameState.current_room_id = world_data["current_room_id"] as StringName
	GameState.current_sector = world_data["current_sector"] as GameState.SectorId

	GameState.mobs_converted = int(gs_data["mobs_converted"])
	GameState.total_surface_mobs = int(gs_data["total_surface_mobs"])
	GameState.has_quantum_key = bool(gs_data["has_quantum_key"])
	GameState.has_complementary_key = bool(gs_data.get("has_complementary_key", false))
	GameState.has_access_module = bool(gs_data.get("has_access_module", false))
	GameState.has_root_card = bool(gs_data.get("has_root_card", false))
	GameState.has_restore_drive = bool(gs_data.get("has_restore_drive", false))
	GameState.consolidation_completed = bool(gs_data.get("consolidation_completed", false))
	GameState.truth_discovered = bool(gs_data["truth_discovered"])
	GameState.abyss_access_unlocked = bool(gs_data.get("abyss_access_unlocked", GameState.truth_discovered))
	GameState.upper_bunker_access_unlocked = bool(gs_data.get("upper_bunker_access_unlocked", GameState.truth_discovered))
	GameState.nexus_bridge_extended = bool(gs_data.get("nexus_bridge_extended", false))
	GameState.nexus_restoration_percent = _normalize_nexus_percent(gs_data.get("nexus_restoration_percent", 0))
	GameState.nexus_interrupted_once = bool(gs_data.get("nexus_interrupted_once", false))
	GameState.obedience_ending_seen = bool(gs_data.get("obedience_ending_seen", false))
	GameState.last_safe_entry_room_id = gs_data.get("last_safe_entry_room_id", &"") as StringName
	GameState.last_safe_entry_pos = Vector2(
		float(gs_data.get("last_safe_entry_x", 0.0)),
		float(gs_data.get("last_safe_entry_y", 0.0))
	)
	GameState.has_last_safe_entry = bool(gs_data.get("has_last_safe_entry", false))
	GameState.active_ending = gs_data["active_ending"] as GameState.EndingType

	GameState.collected_memories.clear()
	for mem_sn: StringName in (gs_data["collected_memories"] as Array[StringName]):
		GameState.collected_memories.append(mem_sn)

	GameState.collected_memory_texts = (gs_data.get("collected_memory_texts", {}) as Dictionary).duplicate(true)
	GameState.collected_documents = (gs_data["collected_documents"] as Dictionary).duplicate(true)
	GameState.decrypted_documents = (gs_data.get("decrypted_documents", {}) as Dictionary).duplicate(true)
	for dk: Variant in GameState.collected_documents.keys():
		var d_sn: StringName = StringName(String(dk))
		var doc_entry: Dictionary = GameState.collected_documents[dk] as Dictionary
		var dec_flag: bool = bool(doc_entry.get("decrypted", false)) or bool(GameState.decrypted_documents.get(d_sn, false))
		doc_entry["decrypted"] = dec_flag
		GameState.collected_documents[dk] = doc_entry
		if dec_flag:
			GameState.decrypted_documents[d_sn] = true
	GameState.collected_relics = (gs_data.get("collected_relics", {}) as Dictionary).duplicate(true)
	GameState.carried_item_stack.clear()
	var carried_loaded: Variant = gs_data.get("carried_item_stack", [])
	if typeof(carried_loaded) == TYPE_ARRAY:
		for ce: Variant in (carried_loaded as Array):
			if typeof(ce) == TYPE_DICTIONARY:
				GameState.carried_item_stack.append((ce as Dictionary).duplicate(true))
	GameState.selected_item_index = int(gs_data.get("selected_item_index", GameState.carried_item_stack.size() - 1))
	GameState.dropped_items = (gs_data.get("dropped_items", {}) as Dictionary).duplicate(true)
	GameState.opened_doors = (gs_data["opened_doors"] as Dictionary).duplicate(true)
	GameState.mechanism_states = (gs_data["mechanism_states"] as Dictionary).duplicate(true)
	GameState.terminal_states = (gs_data["terminal_states"] as Dictionary).duplicate(true)
	GameState.capsule_states = (gs_data["capsule_states"] as Dictionary).duplicate(true)
	GameState.triggered_signs = (gs_data["triggered_signs"] as Dictionary).duplicate(true)
	GameState.converted_mobs = (gs_data.get("converted_mobs", {}) as Dictionary).duplicate(true)
	GameState.mobs_converted = maxi(GameState.mobs_converted, GameState.converted_mobs.size())

	TimeManager.restore_state(
		int(time_data["day_count"]),
		time_data["phase"] as TimeManager.Phase,
		float(time_data["elapsed_time"])
	)
	GuideManager.restore_state(
		bool(guide_data["is_terminated"]),
		guide_data["current_mode"] as GuideManager.GuideMode,
		float(guide_data["signal_integrity"])
	)
	var hint_data: Dictionary = guide_data.get("directional_hint", {}) as Dictionary
	if not hint_data.is_empty():
		GuideManager.restore_directional_hint(
			bool(hint_data.get("active", false)),
			Vector2(float(hint_data.get("dir_x", 0.0)), float(hint_data.get("dir_y", 0.0))),
			String(hint_data.get("label", ""))
		)

	save_loaded.emit(data)


func prepare_new_game(delete_existing_save: bool = false) -> void:
	_pending_continue_data.clear()
	_suppress_autosave = false
	if delete_existing_save:
		delete_save()
	GameState.reset_state(GameState.DEFAULT_WORLD_SEED)
	GuideManager.reset_state()
	TimeManager.reset_state()


func prepare_continue() -> bool:
	var data: Dictionary = load_save_data()
	if data.is_empty():
		_pending_continue_data.clear()
		return false
	_pending_continue_data = data
	_suppress_autosave = true
	apply_autoload_state(data)
	return true


func has_pending_continue() -> bool:
	return not _pending_continue_data.is_empty()


func consume_pending_continue() -> Dictionary:
	var out: Dictionary = _pending_continue_data
	_pending_continue_data = {}
	return out


# ==============================================================================
# AUTOSAVE TRIGGERS
# ==============================================================================

func request_autosave(reason: StringName) -> bool:
	if not _can_autosave():
		return false
	return save_game(reason)


func _can_autosave() -> bool:
	if not autosave_enabled or _suppress_autosave:
		return false
	if _active_world == null or not is_instance_valid(_active_world):
		return false
	var tree: SceneTree = get_tree()
	if tree == null:
		return false
	if not allow_autosave_when_embedded and tree.current_scene != _active_world:
		return false
	if GameState.current_room_id == &"":
		return false
	return true


func _on_mob_converted(_total_converted: int, _total_required: int) -> void:
	request_autosave(&"mob_converted")


func _on_quantum_key_acquired() -> void:
	request_autosave(&"quantum_key")


func _on_complementary_key_acquired() -> void:
	request_autosave(&"complementary_key")


func _on_access_module_acquired() -> void:
	request_autosave(&"access_module")


func _on_root_card_acquired() -> void:
	request_autosave(&"root_card")


func _on_restore_drive_acquired() -> void:
	request_autosave(&"restore_drive")


func _on_consolidation_completed_changed(completed: bool) -> void:
	if completed:
		request_autosave(&"consolidation_complete")


func _on_nexus_bridge_state_changed(_extended: bool) -> void:
	request_autosave(&"nexus_bridge_state")


func _on_nexus_restoration_changed(percent: int, _interrupted_once: bool) -> void:
	if percent >= 100:
		request_autosave(&"nexus_restoration_complete")
	elif percent >= 50:
		request_autosave(&"nexus_interrupted_50")


func _on_document_collected(_doc_id: StringName, _title: String, _doi: String, _total: int) -> void:
	request_autosave(&"document_collected")


func _on_document_decrypted(_doc_id: StringName, _doi: String, _total: int) -> void:
	request_autosave(&"document_decrypted")


func _on_truth_discovered_changed(discovered: bool) -> void:
	if discovered:
		request_autosave(&"truth_discovered")


func _on_relic_collected(_relic_id: StringName, _relic_data: Dictionary, _total: int) -> void:
	request_autosave(&"relic_collected")


func _on_false_memory_collected(_memory_id: StringName, _total_collected: int) -> void:
	request_autosave(&"false_memory_collected")


func _on_item_dropped(_entry: Dictionary) -> void:
	request_autosave(&"item_dropped")


func _on_rsa_terminal_interacted(_terminal_id: StringName, state: StringName, _has_key: bool) -> void:
	if state == &"decrypted" or state == &"sanctuary_truth" or state == &"consolidation_complete":
		request_autosave(&"rsa_decrypted")


func _on_guide_os_terminated() -> void:
	request_autosave(&"guide_os_terminated")


# ==============================================================================
# NORMALIZATION HELPERS
# ==============================================================================

func _is_numeric(val: Variant) -> bool:
	var t: int = typeof(val)
	return t == TYPE_INT or t == TYPE_FLOAT


func _normalize_bool_map(raw: Variant) -> Dictionary:
	var out: Dictionary = {}
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	for k: Variant in (raw as Dictionary).keys():
		var sn: StringName = StringName(String(k))
		if sn != &"":
			out[sn] = bool((raw as Dictionary)[k])
	return out


func _normalize_string_name_map(raw: Variant) -> Dictionary:
	var out: Dictionary = {}
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	for k: Variant in (raw as Dictionary).keys():
		var sn: StringName = StringName(String(k))
		if sn != &"":
			out[sn] = StringName(String((raw as Dictionary)[k]))
	return out


func _normalize_string_map(raw: Variant) -> Dictionary:
	var out: Dictionary = {}
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	for k: Variant in (raw as Dictionary).keys():
		var sn: StringName = StringName(String(k))
		if sn != &"":
			out[sn] = String((raw as Dictionary)[k])
	return out


func _normalize_relics_map(raw: Variant) -> Dictionary:
	var out: Dictionary = {}
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	for k: Variant in (raw as Dictionary).keys():
		var sn: StringName = StringName(String(k))
		var val: Variant = (raw as Dictionary)[k]
		if sn == &"" or typeof(val) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = val as Dictionary
		out[sn] = {
			"title": String(d.get("title", "Artefato de Alpha-5")),
			"guide_caption": String(d.get("guide_caption", "")),
			"truth_caption": String(d.get("truth_caption", "")),
			"icon_path": String(d.get("icon_path", "")),
			"art_path": String(d.get("art_path", "")),
			"frames_path": String(d.get("frames_path", "")),
		}
	return out


func _normalize_carried_stack(raw: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if typeof(raw) != TYPE_ARRAY:
		return out
	for item: Variant in (raw as Array):
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = item as Dictionary
		var t_sn: StringName = StringName(String(d.get("type", "")))
		var id_sn: StringName = StringName(String(d.get("id", "")))
		if t_sn == &"" or id_sn == &"":
			continue
		var meta_raw: Variant = d.get("meta", {})
		var meta_dict: Dictionary = (meta_raw as Dictionary).duplicate(true) if typeof(meta_raw) == TYPE_DICTIONARY else {}
		out.append({
			"type": t_sn,
			"id": id_sn,
			"meta": meta_dict,
		})
	return out


func _normalize_dropped_items_map(raw: Variant) -> Dictionary:
	var out: Dictionary = {}
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	for k: Variant in (raw as Dictionary).keys():
		var val: Variant = (raw as Dictionary)[k]
		if typeof(val) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = val as Dictionary
		var t_sn: StringName = StringName(String(d.get("type", "")))
		var id_sn: StringName = StringName(String(d.get("id", String(k))))
		var room_sn: StringName = StringName(String(d.get("room_id", "")))
		if t_sn == &"" or id_sn == &"" or room_sn == &"":
			continue
		if not (_is_numeric(d.get("x", null)) and _is_numeric(d.get("y", null))):
			continue
		var meta_raw: Variant = d.get("meta", {})
		var meta_dict: Dictionary = (meta_raw as Dictionary).duplicate(true) if typeof(meta_raw) == TYPE_DICTIONARY else {}
		out[id_sn] = {
			"type": t_sn,
			"id": id_sn,
			"room_id": room_sn,
			"x": float(d["x"]),
			"y": float(d["y"]),
			"meta": meta_dict,
		}
	return out


func _normalize_converted_mobs_map(raw: Variant) -> Dictionary:
	var out: Dictionary = {}
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	for k: Variant in (raw as Dictionary).keys():
		var sn: StringName = StringName(String(k))
		if sn == &"":
			continue
		var val: Variant = (raw as Dictionary)[k]
		if typeof(val) == TYPE_DICTIONARY:
			var d: Dictionary = val as Dictionary
			var entry: Dictionary = {}
			if d.has("x") and d.has("y") and _is_numeric(d["x"]) and _is_numeric(d["y"]):
				entry["x"] = float(d["x"])
				entry["y"] = float(d["y"])
			if d.has("facing") and _is_numeric(d["facing"]):
				entry["facing"] = int(round(float(d["facing"])))
			out[sn] = entry
		elif bool(val):
			out[sn] = {}
	return out


func _normalize_sentries_map(raw: Variant) -> Dictionary:
	var out: Dictionary = {}
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	for k: Variant in (raw as Dictionary).keys():
		var sn: StringName = StringName(String(k))
		var val: Variant = (raw as Dictionary)[k]
		if sn == &"" or typeof(val) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = val as Dictionary
		var entry: Dictionary = {
			"state": int(round(float(d.get("state", 0)))),
			"state_timer": maxf(float(d.get("state_timer", 0.5)), 0.01),
			"permanently_disabled": bool(d.get("permanently_disabled", false)),
		}
		if d.has("current_angle") and _is_numeric(d["current_angle"]):
			entry["current_angle"] = float(d["current_angle"])
		out[sn] = entry
	return out


func _normalize_directional_hint(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = raw as Dictionary
	return {
		"active": bool(d.get("active", false)),
		"dir_x": float(d.get("dir_x", 0.0)),
		"dir_y": float(d.get("dir_y", 0.0)),
		"label": String(d.get("label", "")),
	}


func _normalize_player_dict(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = raw as Dictionary
	var out: Dictionary = {}
	if d.has("x") and d.has("y") and _is_numeric(d["x"]) and _is_numeric(d["y"]):
		out["x"] = float(d["x"])
		out["y"] = float(d["y"])
	if d.has("facing") and _is_numeric(d["facing"]):
		out["facing"] = -1 if int(round(float(d["facing"]))) < 0 else 1
	if d.has("health") and _is_numeric(d["health"]):
		out["health"] = maxf(float(d["health"]), 1.0)
	if d.has("stamina") and _is_numeric(d["stamina"]):
		out["stamina"] = maxf(float(d["stamina"]), 0.0)
	if d.has("stamina_exhausted"):
		out["stamina_exhausted"] = bool(d["stamina_exhausted"])
	if d.has("stamina_regen_timer") and _is_numeric(d["stamina_regen_timer"]):
		out["stamina_regen_timer"] = maxf(float(d["stamina_regen_timer"]), 0.0)
	if d.has("dry_timer") and _is_numeric(d["dry_timer"]):
		out["dry_timer"] = maxf(float(d["dry_timer"]), 0.0)
	if d.has("hurt_shock_timer") and _is_numeric(d["hurt_shock_timer"]):
		out["hurt_shock_timer"] = maxf(float(d["hurt_shock_timer"]), 0.0)
	if d.has("invuln_timer") and _is_numeric(d["invuln_timer"]):
		out["invuln_timer"] = maxf(float(d["invuln_timer"]), 0.0)
	if d.has("pulse_energy") and _is_numeric(d["pulse_energy"]):
		out["pulse_energy"] = maxf(float(d["pulse_energy"]), 0.0)
	if d.has("pulse_energy_regen_timer") and _is_numeric(d["pulse_energy_regen_timer"]):
		out["pulse_energy_regen_timer"] = maxf(float(d["pulse_energy_regen_timer"]), 0.0)
	if d.has("pulse_damage_lock_timer") and _is_numeric(d["pulse_damage_lock_timer"]):
		out["pulse_damage_lock_timer"] = maxf(float(d["pulse_damage_lock_timer"]), 0.0)
	return out


func _normalize_director_dict(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = raw as Dictionary
	var visited_out: Array[int] = []
	if typeof(d.get("visited_sectors", [])) == TYPE_ARRAY:
		for s: Variant in (d["visited_sectors"] as Array):
			if _is_numeric(s):
				visited_out.append(int(round(float(s))))
	var evasions_out: Array[StringName] = []
	if typeof(d.get("triggered_evasions", [])) == TYPE_ARRAY:
		for e: Variant in (d["triggered_evasions"] as Array):
			var sn: StringName = StringName(String(e))
			if sn != &"":
				evasions_out.append(sn)
	return {
		"visited_sectors": visited_out,
		"triggered_evasions": evasions_out,
		"question_cycle_index": maxi(int(round(float(d.get("question_cycle_index", 0)))), 0),
		"conversion_praise_sent": bool(d.get("conversion_praise_sent", false)),
		"night_warning_sent": bool(d.get("night_warning_sent", false)),
		"post_truth_lie_sent": bool(d.get("post_truth_lie_sent", false)),
		"pending_hunger_timer": float(d.get("pending_hunger_timer", -1.0)),
		"forbidden_nag_timer": maxf(float(d.get("forbidden_nag_timer", 26.0)), 1.0),
		"forbidden_nag_index": maxi(int(round(float(d.get("forbidden_nag_index", 0)))), 0),
	}


func _normalize_rsa_dict(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = raw as Dictionary
	return {
		"played_decrypt_once": bool(d.get("played_decrypt_once", false)),
	}


func _normalize_boss_dict(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {"active": false}
	var d: Dictionary = raw as Dictionary
	if not bool(d.get("active", false)):
		return {"active": false}
	var core_raw: Variant = d.get("core", null)
	if typeof(core_raw) != TYPE_DICTIONARY:
		return {"active": false}
	var cd: Dictionary = core_raw as Dictionary
	var core_out: Dictionary = {
		"hp": maxi(int(round(float(cd.get("hp", 4)))), 1),
		"max_hp": maxi(int(round(float(cd.get("max_hp", 4)))), 1),
		"state": int(round(float(cd.get("state", 1)))),
		"state_timer": maxf(float(cd.get("state_timer", 1.0)), 0.05),
	}
	if cd.has("x") and cd.has("y") and _is_numeric(cd["x"]) and _is_numeric(cd["y"]):
		core_out["x"] = float(cd["x"])
		core_out["y"] = float(cd["y"])

	var minions_out: Array[Dictionary] = []
	if typeof(d.get("minions", [])) == TYPE_ARRAY:
		for item: Variant in (d["minions"] as Array):
			if typeof(item) != TYPE_DICTIONARY:
				continue
			var md: Dictionary = item as Dictionary
			var mo: Dictionary = {
				"hp": maxi(int(round(float(md.get("hp", 2)))), 1),
				"max_hp": maxi(int(round(float(md.get("max_hp", 2)))), 1),
				"state": int(round(float(md.get("state", 1)))),
				"state_timer": maxf(float(md.get("state_timer", 1.0)), 0.05),
			}
			if md.has("x") and md.has("y") and _is_numeric(md["x"]) and _is_numeric(md["y"]):
				mo["x"] = float(md["x"])
				mo["y"] = float(md["y"])
			minions_out.append(mo)

	return {
		"active": true,
		"reinforcement_spawned": bool(d.get("reinforcement_spawned", false)),
		"core": core_out,
		"minions": minions_out,
	}


func _normalize_nexus_percent(raw: Variant) -> int:
	if not _is_numeric(raw):
		return 0
	var val: int = int(round(float(raw)))
	if val >= 100:
		return 100
	if val >= 50:
		return 50
	return 0


func _parse_sector_id(raw: Variant) -> GameState.SectorId:
	if _is_numeric(raw):
		var iv: int = int(round(float(raw)))
		if SECTOR_NAMES.has(iv):
			return iv as GameState.SectorId
	var s: String = String(raw).to_upper()
	for enum_key: GameState.SectorId in SECTOR_NAMES.keys():
		if String(SECTOR_NAMES[enum_key]) == s:
			return enum_key
	return GameState.SectorId.CAPSULE


func _parse_phase(raw: Variant) -> TimeManager.Phase:
	if _is_numeric(raw):
		var iv: int = int(round(float(raw)))
		if PHASE_NAMES.has(iv):
			return iv as TimeManager.Phase
	var s: String = String(raw).to_upper()
	for enum_key: TimeManager.Phase in PHASE_NAMES.keys():
		if String(PHASE_NAMES[enum_key]) == s:
			return enum_key
	return TimeManager.Phase.DAY


func _parse_guide_mode(raw: Variant) -> GuideManager.GuideMode:
	if _is_numeric(raw):
		var iv: int = int(round(float(raw)))
		if GUIDE_MODE_NAMES.has(iv):
			return iv as GuideManager.GuideMode
	var s: String = String(raw).to_upper()
	for enum_key: GuideManager.GuideMode in GUIDE_MODE_NAMES.keys():
		if String(GUIDE_MODE_NAMES[enum_key]) == s:
			return enum_key
	return GuideManager.GuideMode.PASSIVE


func _parse_ending_type(raw: Variant) -> GameState.EndingType:
	if _is_numeric(raw):
		var iv: int = int(round(float(raw)))
		if ENDING_NAMES.has(iv):
			return iv as GameState.EndingType
	var s: String = String(raw).to_upper()
	for enum_key: GameState.EndingType in ENDING_NAMES.keys():
		if String(ENDING_NAMES[enum_key]) == s:
			return enum_key
	return GameState.EndingType.NONE
