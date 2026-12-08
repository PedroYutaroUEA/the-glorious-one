extends Node

const TEST_SAVE_PATH: String = "user://test_block_3_5_save.json"
const TEST_SETTINGS_PATH: String = "user://test_block_3_5_settings.cfg"

var _failures: Array[String] = []
var _orig_save_path: String = ""
var _orig_settings_path: String = ""
var _orig_allow_embedded: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred(&"_run")


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		printerr("[FAIL] ", msg)
	else:
		print("[PASS] ", msg)


func _make_key_event(keycode: Key) -> InputEventKey:
	var ev: InputEventKey = InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = true
	ev.echo = false
	return ev


func _cleanup_test_files() -> void:
	for p: String in [TEST_SAVE_PATH, TEST_SAVE_PATH + ".tmp", TEST_SETTINGS_PATH]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _run() -> void:
	_orig_save_path = SaveManager.save_file_path
	_orig_settings_path = SaveManager.settings_file_path
	_orig_allow_embedded = SaveManager.allow_autosave_when_embedded

	SaveManager.save_file_path = TEST_SAVE_PATH
	SaveManager.settings_file_path = TEST_SETTINGS_PATH
	SaveManager.allow_autosave_when_embedded = true
	_cleanup_test_files()

	await _test_settings_roundtrip()
	await _test_missing_and_corrupted_saves()
	await _test_full_save_load_roundtrip()
	await _test_sector_pause_return_full_state_roundtrip()
	await _test_ending_three_roundtrip_and_new_game_reset()
	await _test_escape_precedence_and_ending_screen()

	_cleanup_test_files()
	SaveManager.save_file_path = _orig_save_path
	SaveManager.settings_file_path = _orig_settings_path
	SaveManager.allow_autosave_when_embedded = _orig_allow_embedded
	SaveManager.load_settings()
	SaveManager.apply_settings()

	if _failures.is_empty():
		print("ALL_BLOCK3_5_VALIDATIONS_PASSED")
		get_tree().quit(0)
	else:
		printerr("BLOCK3_5_VALIDATION_FAILED (%d failures)" % _failures.size())
		get_tree().quit(1)


func _test_settings_roundtrip() -> void:
	# Missing settings -> defaults
	SaveManager.load_settings()
	SaveManager.apply_settings()
	_assert(is_equal_approx(SaveManager.master_volume, 1.0), "Missing settings.cfg defaults master_volume=1.0")
	_assert(is_equal_approx(SaveManager.sfx_volume, 1.0), "Missing settings.cfg defaults sfx_volume=1.0")
	_assert(not SaveManager.fullscreen_enabled, "Missing settings.cfg defaults fullscreen=false")
	_assert(not SaveManager.debug_canvas_enabled, "Missing settings.cfg defaults debug_canvas_enabled=false")

	# Corrupted settings.cfg -> graceful fallback
	var bad_cfg: FileAccess = FileAccess.open(TEST_SETTINGS_PATH, FileAccess.WRITE)
	bad_cfg.store_string("[[[CORRUPTED_INI===!!!")
	bad_cfg.close()
	SaveManager.load_settings()
	_assert(is_equal_approx(SaveManager.master_volume, 1.0) and not SaveManager.debug_canvas_enabled, "Corrupted settings.cfg falls back cleanly to defaults")

	# Save custom values and reload
	SaveManager.set_master_volume(0.45, false)
	SaveManager.set_sfx_volume(0.0, false)
	SaveManager.set_fullscreen_enabled(true, false)
	SaveManager.set_debug_canvas_enabled(true, true)

	SaveManager.master_volume = 1.0
	SaveManager.sfx_volume = 1.0
	SaveManager.fullscreen_enabled = false
	SaveManager.debug_canvas_enabled = false
	SaveManager.load_settings()
	SaveManager.apply_settings()

	_assert(is_equal_approx(SaveManager.master_volume, 0.45), "settings.cfg round-trips master_volume=0.45")
	_assert(is_equal_approx(SaveManager.sfx_volume, 0.0), "settings.cfg round-trips sfx_volume=0.0")
	_assert(SaveManager.fullscreen_enabled, "settings.cfg round-trips fullscreen=true")
	_assert(SaveManager.debug_canvas_enabled, "settings.cfg round-trips debug_canvas_enabled=true")

	var master_idx: int = AudioServer.get_bus_index(&"Master")
	var sfx_idx: int = AudioServer.get_bus_index(&"SFX")
	_assert(master_idx != -1 and sfx_idx != -1, "Master and SFX audio buses exist")
	_assert(not AudioServer.is_bus_mute(master_idx), "Master bus unmuted at 0.45")
	_assert(AudioServer.is_bus_mute(sfx_idx), "SFX bus muted at 0.0")

	# Restore clean defaults for subsequent tests
	SaveManager.set_master_volume(1.0, false)
	SaveManager.set_sfx_volume(1.0, false)
	SaveManager.set_fullscreen_enabled(false, false)
	SaveManager.set_debug_canvas_enabled(false, true)


func _test_missing_and_corrupted_saves() -> void:
	var menu_packed: PackedScene = load("res://scenes/main_menu.tscn") as PackedScene
	_assert(menu_packed != null, "res://scenes/main_menu.tscn loads cleanly")
	if menu_packed == null:
		return

	var menu: MainMenu = menu_packed.instantiate() as MainMenu
	add_child(menu)
	await get_tree().process_frame

	var continue_btn: Button = menu.get_node(^"MenuCard/ButtonList/ContinueButton") as Button
	_assert(not SaveManager.has_valid_save() and continue_btn.disabled, "Missing save disables MainMenu Continue button")

	# Corrupted JSON
	var f1: FileAccess = FileAccess.open(TEST_SAVE_PATH, FileAccess.WRITE)
	f1.store_string("{not valid json!!!")
	f1.close()
	menu.refresh_save_state()
	_assert(not SaveManager.has_valid_save() and continue_btn.disabled, "Malformed JSON disables Continue without crash")
	_assert(not SaveManager.prepare_continue(), "prepare_continue() returns false on malformed JSON")

	# Wrong schema version
	var f2: FileAccess = FileAccess.open(TEST_SAVE_PATH, FileAccess.WRITE)
	f2.store_string("{\"schema_version\": 99, \"world\": {}, \"time\": {}, \"guide\": {}, \"game_state\": {}}")
	f2.close()
	menu.refresh_save_state()
	_assert(not SaveManager.has_valid_save() and continue_btn.disabled, "Wrong schema_version rejected")

	# Missing required section
	var f3: FileAccess = FileAccess.open(TEST_SAVE_PATH, FileAccess.WRITE)
	f3.store_string("{\"schema_version\": 1, \"world\": {\"world_seed\": 1, \"current_room_id\": \"sector_1\"}}")
	f3.close()
	menu.refresh_save_state()
	_assert(not SaveManager.has_valid_save() and continue_btn.disabled, "Missing required sections rejected")

	menu.queue_free()
	await get_tree().process_frame


func _test_full_save_load_roundtrip() -> void:
	SaveManager.prepare_new_game(true)
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_assert(main_packed != null, "res://scenes/main.tscn loads cleanly")
	if main_packed == null:
		return

	var main1: WorldController = main_packed.instantiate() as WorldController
	add_child(main1)
	await get_tree().process_frame
	await get_tree().process_frame

	# Verify exact CanvasLayer stack
	_assert((main1.get_node(^"GuideOverlay") as CanvasLayer).layer == 8, "CanvasLayer GuideOverlay == 8")
	_assert((main1.get_node(^"PlayerHUD") as CanvasLayer).layer == 9, "CanvasLayer PlayerHUD == 9")
	_assert((main1.get_node(^"GuideHUD") as CanvasLayer).layer == 10, "CanvasLayer GuideHUD == 10")
	_assert((main1.get_node(^"TransitionCurtain") as CanvasLayer).layer == 12, "CanvasLayer TransitionCurtain == 12")
	_assert((main1.get_node(^"RelicInspectScreen") as CanvasLayer).layer == 14, "CanvasLayer RelicInspectScreen == 14")
	_assert((main1.get_node(^"RSATerminalScreen") as CanvasLayer).layer == 15, "CanvasLayer RSATerminalScreen == 15")
	_assert((main1.get_node(^"EndingThreeScreen") as CanvasLayer).layer == 20, "CanvasLayer EndingThreeScreen == 20")
	_assert((main1.get_node(^"EndingScreen") as CanvasLayer).layer == 20, "CanvasLayer EndingScreen == 20")
	_assert((main1.get_node(^"PauseMenu") as CanvasLayer).layer == 25, "CanvasLayer PauseMenu == 25")
	_assert((main1.get_node(^"DebugCanvas") as CanvasLayer).layer == 30, "CanvasLayer DebugCanvas == 30")

	# Move to s1_cave and test [R] dev-mode guard
	var proc_cave: BaseRoom = main1._rooms.get(&"s1_cave", null) as BaseRoom
	main1._enter_room(proc_cave, proc_cave.get_spawn_position(&"default"), true, true)
	await get_tree().process_frame

	var seed_before_blocked_r: int = GameState.get_room_seed(&"s1_cave")
	_assert(not main1.dev_mode_enabled, "WorldController dev_mode_enabled defaults to false")
	main1._unhandled_input(_make_key_event(KEY_R))
	await get_tree().process_frame
	_assert(GameState.get_room_seed(&"s1_cave") == seed_before_blocked_r, "KEY_R ignored when dev_mode_enabled == false")

	# Enable dev_mode_enabled and trigger [R] re-seed
	main1.dev_mode_enabled = true
	main1._unhandled_input(_make_key_event(KEY_R))
	await get_tree().process_frame
	var reseeded_cave_seed: int = GameState.get_room_seed(&"s1_cave")
	_assert(reseeded_cave_seed != seed_before_blocked_r, "KEY_R re-seeds s1_cave when dev_mode_enabled == true")
	var cave_cells_before: Array[Vector2i] = proc_cave.terrain_layer.get_used_cells()
	cave_cells_before.sort()

	# Mutate GameState, TimeManager, GuideManager
	GameState.acquire_quantum_key()
	GameState.collect_false_memory(&"mem_s1_capsule")
	GameState.collect_document(&"doc_s2_depths_doi", "Pendrive DOI", "10.48550/arXiv.2026.ALPHA5-DOC01")
	GameState.mark_document_decrypted(&"doc_s2_depths_doi")
	GameState.set_mechanism_state(&"s1_exit_lever", true)
	GameState.mark_door_opened(&"s1_exit_door")
	GameState.set_terminal_state(&"s3_rsa_terminal", &"decrypted")
	GameState.mark_truth_discovered()
	GameState.set_nexus_bridge_extended(false)
	GameState.mark_warning_sign_triggered(&"s2_forbidden_sign")
	GameState.set_capsule_state(&"s1_wake_capsule", &"open")
	TimeManager.restore_state(3, TimeManager.Phase.NIGHT, 135.0)
	GuideManager.restore_state(false, GuideManager.GuideMode.INTERFERENCE, 54.0)

	# Trigger room transition autosave back to s1_cave via TransitionCurtain
	var room_s2: BaseRoom = main1._rooms.get(&"s2_surface_west", null) as BaseRoom
	main1._enter_room(room_s2, room_s2.get_spawn_position(&"default"), true, true)
	await get_tree().process_frame
	var captured_integrity_at_save: Array[float] = [-1.0]
	var capture_cb: Callable = func(_reason: StringName, _path: String) -> void:
		captured_integrity_at_save[0] = GuideManager.signal_integrity
	SaveManager.save_written.connect(capture_cb, CONNECT_ONE_SHOT)
	main1._enter_room(proc_cave, proc_cave.get_spawn_position(&"default"), false, true)
	await get_tree().create_timer(0.35).timeout
	await get_tree().process_frame

	_assert(SaveManager.has_valid_save(), "Autosave produced valid savegame.json")
	var saved_snapshot: Dictionary = SaveManager.load_save_data()
	_assert(
		captured_integrity_at_save[0] >= 0.0 and is_equal_approx(float(saved_snapshot["guide"]["signal_integrity"]), captured_integrity_at_save[0]),
		"savegame.json persisted exact GuideManager signal_integrity at autosave time"
	)
	var raw_json: String = FileAccess.get_file_as_string(TEST_SAVE_PATH)
	_assert(raw_json.find("terrain_layer") == -1 and raw_json.find("solid_cells") == -1, "savegame.json stores no TileMapLayer grid data")

	# Check MainMenu Continue enabled + ConfirmNewGameOverlay on New Game
	var menu_packed: PackedScene = load("res://scenes/main_menu.tscn") as PackedScene
	var menu: MainMenu = menu_packed.instantiate() as MainMenu
	add_child(menu)
	await get_tree().process_frame
	var continue_btn: Button = menu.get_node(^"MenuCard/ButtonList/ContinueButton") as Button
	_assert(not continue_btn.disabled, "MainMenu enables Continue when valid save exists")
	menu._on_new_game_pressed()
	_assert(menu.is_confirm_dialog_visible(), "MainMenu opens confirmation dialog on Novo Jogo when valid save exists")
	menu._on_cancel_new_game_pressed()
	_assert(not menu.is_confirm_dialog_visible(), "Cancel closes confirmation dialog")
	menu.queue_free()

	# Tear down main1 and wipe all Autoloads to simulate fresh process boot
	main1.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	GameState.reset_state(999999)
	GuideManager.reset_state()
	TimeManager.reset_state()
	_assert(GameState.world_seed == 999999 and not GameState.has_quantum_key, "Autoloads wiped before Continue load")

	# Continue into fresh main2
	var prepared: bool = SaveManager.prepare_continue()
	_assert(prepared, "SaveManager.prepare_continue() succeeded")
	var main2: WorldController = main_packed.instantiate() as WorldController
	add_child(main2)
	await get_tree().process_frame
	await get_tree().process_frame

	# Verify normalized StringName lookups and exact restored state
	_assert(GameState.world_seed == GameState.DEFAULT_WORLD_SEED, "Restored world_seed == DEFAULT_WORLD_SEED")
	_assert(GameState.get_room_seed(&"s1_cave") == reseeded_cave_seed, "Restored [R] re-seeded s1_cave room_seed")
	_assert(GameState.current_room_id == &"s1_cave", "Restored current_room_id == s1_cave")
	_assert(TimeManager.day_count == 3 and TimeManager.current_phase == TimeManager.Phase.NIGHT, "Restored TimeManager Day 3 NIGHT")
	_assert(TimeManager.is_raining, "Restored night rain state")
	_assert(GuideManager.current_mode == GuideManager.GuideMode.INTERFERENCE, "Restored GuideMode.INTERFERENCE")
	_assert(GuideManager.signal_integrity >= 44.0 and GuideManager.signal_integrity <= 71.0, "Restored GuideManager signal_integrity within INTERFERENCE band (%.1f)" % GuideManager.signal_integrity)
	_assert(GameState.has_quantum_key and GameState.truth_discovered, "Restored has_quantum_key & truth_discovered")
	_assert(GameState.abyss_access_unlocked and GameState.upper_bunker_access_unlocked, "Restored contingency access unlocks")
	_assert(not GameState.nexus_bridge_extended, "Restored nexus_bridge_extended == false")
	_assert(GameState.is_false_memory_collected(&"mem_s1_capsule"), "StringName lookup works for collected_memories")
	_assert(GameState.is_document_collected(&"doc_s2_depths_doi") and GameState.is_document_decrypted(&"doc_s2_depths_doi"), "StringName lookup works for collected & decrypted documents")
	_assert(GameState.is_door_opened(&"s1_exit_door"), "StringName lookup works for opened_doors")
	_assert(GameState.is_mechanism_active(&"s1_exit_lever"), "StringName lookup works for mechanism_states")
	_assert(GameState.get_terminal_state(&"s3_rsa_terminal") == &"decrypted", "StringName lookup & value work for terminal_states")
	_assert(GameState.is_warning_sign_triggered(&"s2_forbidden_sign"), "StringName lookup works for triggered_signs")

	# Verify exact procedural TileMapLayer reconstruction from reseeded room_seed
	var proc_cave2: BaseRoom = main2._rooms.get(&"s1_cave", null) as BaseRoom
	var cave_cells_after: Array[Vector2i] = proc_cave2.terrain_layer.get_used_cells()
	cave_cells_after.sort()
	_assert(cave_cells_after == cave_cells_before, "s1_cave TileMapLayer reconstructed identically from saved room_seed")

	# Verify physical entity auto-despawn & restoration (Armadilha #1 check)
	var room_s1_2: BaseRoom = main2._rooms.get(&"s1_capsule", null) as BaseRoom
	var room_s3_2: BaseRoom = main2._rooms.get(&"s3_bunker_vault", null) as BaseRoom
	var room_ruins_2: BaseRoom = main2._rooms.get(&"s2_ruins_detour", null) as BaseRoom
	var room_depths_2: BaseRoom = main2._rooms.get(&"s2_ruins_depths", null) as BaseRoom
	_assert(room_s1_2.entities_container.get_node_or_null(^"FalseMemoryS1") == null, "Collected FalseMemoryS1 auto-despawned on Continue")
	_assert(room_depths_2.entities_container.get_node_or_null(^"DepthsDoiDocument") == null, "Collected DepthsDoiDocument auto-despawned on Continue")
	_assert(room_ruins_2.entities_container.get_node_or_null(^"RuinsQuantumKey") == null, "Procedural QuantumKey auto-despawned when has_quantum_key=true")

	var door_s1_2: BulkheadDoor = room_s1_2.entities_container.get_node_or_null(^"ExitBulkhead") as BulkheadDoor
	var term_s3_2: RSATerminal = room_s3_2.entities_container.get_node_or_null(^"RSATerminal") as RSATerminal
	_assert(door_s1_2 != null and door_s1_2.current_state == BulkheadDoor.DoorState.OPEN, "ExitBulkhead restored to OPEN state")
	_assert(term_s3_2 != null and term_s3_2.current_state == RSATerminal.TerminalState.DECRYPTED, "RSATerminal restored to DECRYPTED state")

	main2.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func _test_sector_pause_return_full_state_roundtrip() -> void:
	SaveManager.prepare_new_game(true)
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	var main_a: WorldController = main_packed.instantiate() as WorldController
	add_child(main_a)
	await get_tree().process_frame
	await get_tree().process_frame

	# 1. Enter s2_surface_west, convert two mobs (1 Small + 1 Medium), set custom player state
	var room_s2_a: BaseRoom = main_a._rooms.get(&"s2_surface_west", null) as BaseRoom
	main_a._enter_room(room_s2_a, room_s2_a.get_spawn_position(&"default"), true, false)
	await get_tree().process_frame

	var mob_small_a: MobSmall = null
	var mob_med_a: MobMedium = null
	for child: Node in room_s2_a.entities_container.get_children():
		if mob_small_a == null and child is MobSmall:
			mob_small_a = child as MobSmall
		elif mob_med_a == null and child is MobMedium:
			mob_med_a = child as MobMedium
	_assert(mob_small_a != null and mob_med_a != null, "s2_surface_west spawned both MobSmall and MobMedium")
	var mob_small_name: StringName = mob_small_a.name
	var mob_med_name: StringName = mob_med_a.name
	mob_small_a.receive_correction_pulse(mob_small_a.global_position + Vector2(-12.0, 0.0))
	mob_med_a.receive_correction_pulse(mob_med_a.global_position + Vector2(12.0, 0.0))
	_assert(GameState.mobs_converted == 2, "Converted 2 mobs in s2_surface_west (count=2)")

	# Ask Guide a hard question so GuideDirector advances state
	var guide_dir_a: GuideDirector = main_a.get_node(^"GuideDirector") as GuideDirector
	guide_dir_a.ask_next_hard_question()
	var saved_q_idx: int = int(guide_dir_a.export_state()["question_cycle_index"])

	# 2. Enter s3_bunker_vault (exact player pos mid-bunker, facing left, partial HP & stamina)
	var room_s3_a: BaseRoom = main_a._rooms.get(&"s3_bunker_vault", null) as BaseRoom
	main_a._enter_room(room_s3_a, room_s3_a.get_spawn_position(&"default"), true, false)
	await get_tree().process_frame

	var player_a: Player = main_a.get_node(^"Player") as Player
	var custom_pos: Vector2 = room_s3_a.global_position + Vector2(660.0, 208.0) # Near TrackingSentryCeiling inside s3_bunker_vault
	player_a.global_position = custom_pos
	player_a.facing_direction = -1
	player_a._set_health(43.0)
	player_a._set_stamina(27.0)
	player_a._stamina_exhausted = false
	player_a._stamina_regen_timer = 0.5

	# Disable LaserSentryA and TrackingSentryCeiling
	var sentry_a: LaserSentry = room_s3_a.entities_container.get_node(^"LaserSentryA") as LaserSentry
	var tracking_a: TrackingLaserSentry = room_s3_a.entities_container.get_node(^"TrackingSentryCeiling") as TrackingLaserSentry
	sentry_a.receive_correction_pulse(custom_pos)
	tracking_a.receive_correction_pulse(custom_pos)
	tracking_a.current_angle = tracking_a.get_base_angle() + 0.35
	_assert(sentry_a.current_state == LaserSentry.State.DISABLED, "LaserSentryA disabled before save")
	_assert(tracking_a.current_state == TrackingLaserSentry.State.DISABLED, "TrackingSentryCeiling disabled before save")

	# Decrypt RSA terminal & mark RSA decrypt anim played
	var rsa_screen_a: RSATerminalScreen = main_a.get_node(^"RSATerminalScreen") as RSATerminalScreen
	GameState.acquire_quantum_key()
	GameState.set_terminal_state(&"s3_rsa_terminal", &"decrypted")
	GameState.mark_truth_discovered()
	rsa_screen_a.set_played_decrypt_anim(true)

	# Trigger active bossfight and damage Core to HP=2 (spawns reinforcement)
	GuideManager.trigger_hostile_mode(custom_pos)
	await get_tree().process_frame
	var hostile_a: HostileEncounterController = main_a.get_node(^"HostileEncounterController") as HostileEncounterController
	var core_a: HostileDialogBox = hostile_a.get_core_box()
	_assert(hostile_a.is_encounter_active() and core_a != null, "Bossfight active before Pause -> Return to Menu")
	core_a.receive_correction_pulse(custom_pos)
	core_a._hit_invuln_timer = 0.0
	core_a.receive_correction_pulse(custom_pos)
	_assert(core_a.current_hp == 2 and hostile_a.get_active_minions().size() >= 2, "Core HP=2 and reinforcement spawned before save")

	# 3. Simulate [Esc] -> PauseMenu -> Voltar ao Menu (triggers return_to_menu save without changing scene in test)
	var pause_a: PauseMenu = main_a.get_node(^"PauseMenu") as PauseMenu
	_assert(pause_a.open_pause(), "PauseMenu opens during active bossfight")
	SaveManager.request_autosave(&"return_to_menu")
	pause_a.close_pause()
	_assert(SaveManager.has_valid_save(), "Voltar ao Menu saved valid savegame.json even during HOSTILE mode")

	main_a.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# Wipe all autoloads
	GameState.reset_state(111222)
	GuideManager.reset_state()
	TimeManager.reset_state()

	# 4. Continue into fresh main_b
	_assert(SaveManager.prepare_continue(), "Continue loads full sector/pause save")
	var main_b: WorldController = main_packed.instantiate() as WorldController
	add_child(main_b)
	await get_tree().process_frame
	await get_tree().process_frame

	# Verify exact Player position, facing, HP, stamina & PlayerHUD sync
	var player_b: Player = main_b.get_node(^"Player") as Player
	var hud_pct_b: Label = main_b.get_node(^"PlayerHUD/Root/BatteryGroup/BatteryPercent") as Label
	_assert(player_b.global_position.distance_to(custom_pos) < 1.0, "Restored exact Player position in sector_3 (%s)" % str(player_b.global_position))
	_assert(player_b.facing_direction == -1, "Restored Player facing_direction == -1")
	_assert(absf(player_b.health - 43.0) < 0.1, "Restored Player health == 43.0 (got %.1f)" % player_b.health)
	_assert(absf(player_b.stamina - 27.0) < 0.1, "Restored Player stamina == 27.0 (got %.1f)" % player_b.stamina)
	_assert(hud_pct_b.text == "43%", "PlayerHUD synced immediately to restored 43% HP")

	# Verify Mob conversions persisted without double-counting
	var room_s2_b: BaseRoom = main_b._rooms.get(&"s2_surface_west", null) as BaseRoom
	var mob_small_b: MobSmall = room_s2_b.entities_container.get_node(NodePath(String(mob_small_name))) as MobSmall
	var mob_med_b: MobMedium = room_s2_b.entities_container.get_node(NodePath(String(mob_med_name))) as MobMedium
	_assert(mob_small_b.is_converted and mob_small_b.clone_sprite.visible, "Surface MobSmall restored as converted Gatoruja clone")
	_assert(mob_med_b.is_converted and mob_med_b.clone_sprite.visible and mob_med_b.melee_shape.disabled, "Surface MobMedium restored as converted clone with MeleeHitbox disabled")
	_assert(GameState.mobs_converted == 2, "GameState.mobs_converted preserved == 2 without double counting")

	# Verify GuideManager + GuideDirector + RSATerminal + RSATerminalScreen
	var guide_dir_b: GuideDirector = main_b.get_node(^"GuideDirector") as GuideDirector
	var rsa_screen_b: RSATerminalScreen = main_b.get_node(^"RSATerminalScreen") as RSATerminalScreen
	var term_s3_b: RSATerminal = main_b._rooms[&"s3_bunker_vault"].entities_container.get_node(^"RSATerminal") as RSATerminal
	_assert(GuideManager.current_mode == GuideManager.GuideMode.HOSTILE, "Restored GuideMode.HOSTILE during active bossfight")
	_assert(int(guide_dir_b.export_state()["question_cycle_index"]) == saved_q_idx, "Restored GuideDirector question_cycle_index")
	_assert(term_s3_b.current_state == RSATerminal.TerminalState.DECRYPTED, "Restored RSATerminal DECRYPTED")
	_assert(rsa_screen_b.has_played_decrypt_anim(), "Restored RSATerminalScreen played_decrypt_once == true")

	# Verify LaserSentries restored state + angle
	var room_s3_b: BaseRoom = main_b._rooms.get(&"s3_bunker_vault", null) as BaseRoom
	var sentry_b: LaserSentry = room_s3_b.entities_container.get_node(^"LaserSentryA") as LaserSentry
	var tracking_b: TrackingLaserSentry = room_s3_b.entities_container.get_node(^"TrackingSentryCeiling") as TrackingLaserSentry
	_assert(sentry_b.current_state == LaserSentry.State.DISABLED, "Restored LaserSentryA State.DISABLED")
	_assert(tracking_b.current_state == TrackingLaserSentry.State.DISABLED, "Restored TrackingSentryCeiling State.DISABLED")
	_assert(absf(tracking_b.current_angle - (tracking_b.get_base_angle() + 0.35)) < 0.05, "Restored TrackingSentryCeiling head angle")

	# Verify active Bossfight restored with exact Core HP=2, crack stage 2, and minions
	var hostile_b: HostileEncounterController = main_b.get_node(^"HostileEncounterController") as HostileEncounterController
	var core_b: HostileDialogBox = hostile_b.get_core_box()
	_assert(hostile_b.is_encounter_active() and core_b != null, "Restored active Bossfight encounter")
	_assert(core_b.current_hp == 2 and core_b.get_crack_stage() == 2, "Restored Core HP == 2 and crack stage == 2")
	_assert(hostile_b.get_active_minions().size() >= 2, "Restored active bossfight escort & reinforcement minions")

	main_b.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func _test_ending_three_roundtrip_and_new_game_reset() -> void:
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	SaveManager.prepare_continue()
	var main3: WorldController = main_packed.instantiate() as WorldController
	add_child(main3)
	await get_tree().process_frame
	await get_tree().process_frame

	GameState.trigger_ending(GameState.EndingType.PROTOCOL_RUPTURE)
	GuideManager.terminate_guide_os()
	await get_tree().process_frame
	main3.queue_free()
	await get_tree().process_frame

	GameState.reset_state()
	GuideManager.reset_state()
	TimeManager.reset_state()

	_assert(SaveManager.prepare_continue(), "Continue loads post-Ending 3 save")
	var main4: WorldController = main_packed.instantiate() as WorldController
	add_child(main4)
	await get_tree().process_frame
	await get_tree().process_frame

	var overlay4: GuideOverlay = main4.get_node(^"GuideOverlay") as GuideOverlay
	var parallax4: SectorParallax = main4.get_node(^"SectorParallax") as SectorParallax
	_assert(GuideManager.is_terminated, "Post-Ending 3 reload preserves GuideManager.is_terminated == true")
	_assert(not overlay4.visible, "Post-Ending 3 reload keeps GuideOverlay OFF")
	_assert(parallax4.current_climate_label == "FIM 3 (#FFFFFF)", "Post-Ending 3 reload keeps SectorParallax in FIM 3 (#FFFFFF)")

	main4.queue_free()
	await get_tree().process_frame

	# Test Novo Jogo full clean reset
	SaveManager.prepare_new_game(true)
	_assert(not SaveManager.has_save_file(), "Novo Jogo deletes previous savegame.json")
	_assert(GameState.world_seed == GameState.DEFAULT_WORLD_SEED, "Novo Jogo sets DEFAULT_WORLD_SEED")
	_assert(GameState.room_seeds.is_empty(), "Novo Jogo clears room_seeds")
	_assert(not GameState.has_quantum_key and not GameState.truth_discovered, "Novo Jogo clears GameState flags")
	_assert(GameState.collected_memories.is_empty() and GameState.opened_doors.is_empty(), "Novo Jogo clears GameState collections")
	_assert(not GuideManager.is_terminated and GuideManager.current_mode == GuideManager.GuideMode.PASSIVE, "Novo Jogo resets GuideManager")
	_assert(TimeManager.day_count == 1 and TimeManager.current_phase == TimeManager.Phase.DAY, "Novo Jogo resets TimeManager")


func _test_escape_precedence_and_ending_screen() -> void:
	SaveManager.prepare_new_game(false)
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	var main5: WorldController = main_packed.instantiate() as WorldController
	add_child(main5)
	await get_tree().process_frame
	await get_tree().process_frame

	var pause_menu: PauseMenu = main5.get_node(^"PauseMenu") as PauseMenu
	var rsa_screen: RSATerminalScreen = main5.get_node(^"RSATerminalScreen") as RSATerminalScreen
	var ending_three: EndingThreeScreen = main5.get_node(^"EndingThreeScreen") as EndingThreeScreen
	var ending_screen: EndingScreen = main5.get_node(^"EndingScreen") as EndingScreen
	var curtain: TransitionCurtain = main5.get_node(^"TransitionCurtain") as TransitionCurtain

	# 1. Normal gameplay [Esc] -> Pause -> Settings -> [Esc] -> Pause -> [Esc] -> Unpaused & clean focus
	Input.parse_input_event(_make_key_event(KEY_ESCAPE))
	await get_tree().process_frame
	_assert(pause_menu.is_pause_open() and get_tree().paused, "[Esc] opens PauseMenu and pauses tree")

	pause_menu.open_settings()
	_assert(pause_menu.is_settings_open(), "SettingsPanel opens inside PauseMenu")
	Input.parse_input_event(_make_key_event(KEY_ESCAPE))
	await get_tree().process_frame
	_assert(pause_menu.is_pause_open() and not pause_menu.is_settings_open() and get_tree().paused, "[Esc] closes SettingsPanel first while keeping PauseMenu open")

	Input.parse_input_event(_make_key_event(KEY_ESCAPE))
	await get_tree().process_frame
	_assert(not pause_menu.is_pause_open() and not get_tree().paused and get_viewport().gui_get_focus_owner() == null, "[Esc] closes PauseMenu, unpauses tree, and leaves focus null")

	# 2. RSATerminalScreen blocks PauseMenu
	rsa_screen.open_for_state(&"active", false)
	await get_tree().process_frame
	_assert(pause_menu.is_escape_blocked() and not pause_menu.open_pause(), "PauseMenu blocked while RSATerminalScreen is open")
	Input.parse_input_event(_make_key_event(KEY_ESCAPE))
	await get_tree().process_frame
	_assert(not rsa_screen.is_terminal_open() and not pause_menu.is_pause_open() and not get_tree().paused, "[Esc] closes RSATerminalScreen without opening PauseMenu")

	# 3. TransitionCurtain blocks PauseMenu
	var room_s2: BaseRoom = main5._rooms.get(&"s2_surface_west", null) as BaseRoom
	main5._enter_room(room_s2, room_s2.get_spawn_position(&"default"), false, false)
	await get_tree().process_frame
	_assert(curtain.is_active() and pause_menu.is_escape_blocked(), "PauseMenu blocked while TransitionCurtain is active")
	Input.parse_input_event(_make_key_event(KEY_ESCAPE))
	await get_tree().process_frame
	_assert(not pause_menu.is_pause_open(), "[Esc] ignored during TransitionCurtain")
	await get_tree().create_timer(0.35).timeout
	await get_tree().process_frame

	# 4. EndingThreeScreen blocks PauseMenu (phase 1 & phase 3)
	ending_three.start_shutdown_sequence()
	await get_tree().process_frame
	_assert(pause_menu.is_escape_blocked(), "PauseMenu blocked during EndingThreeScreen shutdown")
	Input.parse_input_event(_make_key_event(KEY_ESCAPE))
	await get_tree().process_frame
	_assert(not pause_menu.is_pause_open(), "[Esc] does not open PauseMenu during EndingThreeScreen phase 1")
	ending_three.finish_immediately_for_test()
	await get_tree().process_frame
	Input.parse_input_event(_make_key_event(KEY_ESCAPE))
	await get_tree().process_frame
	_assert(not ending_three.visible and not pause_menu.is_pause_open() and not get_tree().paused, "[Esc] on EndingThreeScreen phase 3 exits to explore without opening PauseMenu")

	# 5. Unified EndingScreen contract (Ending 1 & 2 ready, Ending 3 delegated)
	_assert(not ending_screen.present_ending(GameState.EndingType.PROTOCOL_RUPTURE), "EndingScreen rejects PROTOCOL_RUPTURE (owned by EndingThreeScreen)")
	_assert(ending_screen.present_ending(GameState.EndingType.SHUTDOWN), "EndingScreen presents Ending 1 (SHUTDOWN)")
	await get_tree().process_frame
	_assert(ending_screen.is_ending_active() and get_tree().paused and pause_menu.is_escape_blocked(), "EndingScreen pauses tree and blocks PauseMenu")
	Input.parse_input_event(_make_key_event(KEY_ESCAPE))
	await get_tree().process_frame
	_assert(ending_screen.is_ending_active() and not pause_menu.is_pause_open(), "[Esc] consumed by EndingScreen without opening PauseMenu")
	ending_screen.dismiss()
	_assert(not ending_screen.is_ending_active() and not get_tree().paused, "EndingScreen dismiss restores unpaused state")

	main5.queue_free()
	await get_tree().process_frame
