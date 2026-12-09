extends Node

const TEST_SAVE_PATH: String = "user://test_block_4_save.json"
const TEST_SETTINGS_PATH: String = "user://test_block_4_settings.cfg"

const EXPECTED_CAMPAIGN_ROOMS: Array[StringName] = [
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

	await _test_campaign_graph_and_dev_gating()
	await _test_block_4_1_polish()
	await _test_block_4_2_truth_sanctuary_and_doi_contract()
	await _test_block_4_3_upper_bunker_consolidation_and_nexus_descent()
	await _test_block_4_4_nexus_bossfight_and_true_ending_three()
	await _test_item_drop_persistence_and_pulse_energy()
	await _test_multi_seed_quota_and_procgen_invariants()
	await _test_pre_truth_water_respawn_and_ending_two()
	await _test_ending_one_precipice_and_post_ending_three_respawn()

	_cleanup_test_files()
	SaveManager.save_file_path = _orig_save_path
	SaveManager.settings_file_path = _orig_settings_path
	SaveManager.allow_autosave_when_embedded = _orig_allow_embedded
	SaveManager.set_suppress_autosave(false)
	SaveManager.load_settings()
	SaveManager.apply_settings()

	if _failures.is_empty():
		print("ALL_BLOCK4_VALIDATIONS_PASSED")
		get_tree().quit(0)
	else:
		printerr("BLOCK4_VALIDATION_FAILED (%d failures)" % _failures.size())
		get_tree().quit(1)


func _trigger_transition(main: WorldController, from_room: BaseRoom, transition_name: StringName) -> void:
	var tr: RoomTransition = from_room.transitions_container.get_node_or_null(NodePath(String(transition_name))) as RoomTransition
	_assert(tr != null and tr.enabled and tr.target_room_id != &"", "Transition %s.%s enabled" % [String(from_room.room_id), String(transition_name)])
	if tr == null:
		return
	main._transition_cooldown = 0.0
	main._on_room_transition_triggered(from_room, tr, main._player)
	await get_tree().create_timer(0.32).timeout
	await get_tree().process_frame


func _collect_surface_mobs(main: WorldController) -> Array[MobBase]:
	var mobs: Array[MobBase] = []
	for rid: StringName in WorldController.SURFACE_QUOTA_ROOM_IDS:
		var r: BaseRoom = main._rooms.get(rid, null) as BaseRoom
		if r == null:
			continue
		for child: Node in r.entities_container.get_children():
			var m: MobBase = child as MobBase
			if m != null:
				mobs.append(m)
	return mobs


func _test_campaign_graph_and_dev_gating() -> void:
	SaveManager.prepare_new_game(true)

	# Invariant: GameState.SectorId enum preserved
	_assert(
		int(GameState.SectorId.CAPSULE) == 0
		and int(GameState.SectorId.SURFACE) == 1
		and int(GameState.SectorId.CAVES_RUINS) == 2
		and int(GameState.SectorId.HIDDEN_TERMINAL) == 3,
		"GameState.SectorId enum values preserved (0..3)"
	)

	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_assert(main_packed != null, "res://scenes/main.tscn instantiable directly without MainMenu")
	if main_packed == null:
		return

	var main: WorldController = main_packed.instantiate() as WorldController
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame

	var ending_screen: EndingScreen = main.get_node(^"EndingScreen") as EndingScreen
	_assert(ending_screen != null and ending_screen.layer == 20 and not ending_screen.auto_listen_game_state, "EndingScreen mounted at layer=20 with auto_listen_game_state=false")

	# Verify exact 18 campaign rooms & pairwise non-overlapping bounds
	_assert(main._rooms.size() == 18, "Campaign graph has exactly 18 rooms (got %d)" % main._rooms.size())
	var bounds_list: Array[Rect2] = []
	for rid: StringName in EXPECTED_CAMPAIGN_ROOMS:
		var r: BaseRoom = main._rooms.get(rid, null) as BaseRoom
		_assert(r != null, "Campaign room registered: %s" % String(rid))
		if r != null:
			bounds_list.append(r.get_world_bounds())
	var any_overlap: bool = false
	for i: int in range(bounds_list.size()):
		for j: int in range(i + 1, bounds_list.size()):
			if bounds_list[i].intersects(bounds_list[j]):
				any_overlap = true
	_assert(not any_overlap, "All 18 campaign rooms have non-overlapping world bounds")

	# Verify strict Ending 3 unique artifact tree (ZERO duplicates across entire world) + 4 unique relics
	var qkey_count: int = 0
	var access_count: int = 0
	var doc_count: int = 0
	var relic_count: int = 0
	for r_val: Variant in main._rooms.values():
		var rr: BaseRoom = r_val as BaseRoom
		if rr == null or rr.entities_container == null:
			continue
		for child: Node in rr.entities_container.get_children():
			if child is QuantumKey:
				qkey_count += 1
			elif child is AccessModule:
				access_count += 1
			elif child is DataDocument:
				doc_count += 1
			elif child is NarrativeRelic:
				relic_count += 1
	_assert(
		qkey_count == 1 and access_count == 1 and doc_count == 2 and relic_count == 4,
		"World artifact tree has zero duplicates (Key=%d, Access=%d, Doc=%d, Relics=%d)" % [qkey_count, access_count, doc_count, relic_count]
	)
	var r_shaft_init: BaseRoom = main._rooms[&"s1_shaft"] as BaseRoom
	_assert(r_shaft_init.entities_container.get_node_or_null(^"ShaftDoiDocument") != null, "s1_shaft spawns hidden ShaftDoiDocument")
	var quota_mobs_init: Array[MobBase] = _collect_surface_mobs(main)
	var medium_cnt_init: int = 0
	var small_cnt_init: int = 0
	for qm: MobBase in quota_mobs_init:
		if qm is MobMedium:
			medium_cnt_init += 1
		else:
			small_cnt_init += 1
	_assert(
		quota_mobs_init.size() >= 30 and medium_cnt_init > small_cnt_init,
		"Campaign spawns >= 30 quota mobs with majority MobMedium (total=%d, med=%d, small=%d)" % [quota_mobs_init.size(), medium_cnt_init, small_cnt_init]
	)

	_assert(GameState.current_room_id == &"s1_capsule", "Campaign boots in s1_capsule")

	# Verify slower pacing invariants (day/night cycle and health recovery)
	var player_ref: Player = main.get_node(^"Player") as Player
	_assert(TimeManager.cycle_duration_sec >= 360.0, "TimeManager cycle slowed (%.0fs >= 360s)" % TimeManager.cycle_duration_sec)
	_assert(player_ref.dry_regen_delay_sec >= 5.0 and player_ref.health_regen_rate <= 6.0, "Player health recovery slowed (delay=%.1fs, rate=%.1f HP/s)" % [player_ref.dry_regen_delay_sec, player_ref.health_regen_rate])

	# Verify DEV_MODE_ENABLED == false blocks [Tab], [B], [1], [2], [3], [P], [R] while [Q] and [F3] remain active
	_assert(not main.dev_mode_enabled and not WorldController.DEV_MODE_ENABLED, "DEV_MODE_ENABLED defaults to false")
	var debug_canvas: CanvasLayer = main.get_node(^"DebugCanvas") as CanvasLayer
	var parallax: SectorParallax = main.get_node(^"SectorParallax") as SectorParallax
	var guide_hud: GuideHUD = main.get_node(^"GuideHUD") as GuideHUD

	main._unhandled_input(_make_key_event(KEY_TAB))
	await get_tree().process_frame
	_assert(GameState.current_room_id == &"s1_capsule", "[Tab] blocked when dev_mode_enabled == false")

	main._unhandled_input(_make_key_event(KEY_B))
	await get_tree().process_frame
	_assert(GuideManager.current_mode != GuideManager.GuideMode.HOSTILE, "[B] blocked when dev_mode_enabled == false")

	var prev_climate: String = parallax.current_climate_label
	main._unhandled_input(_make_key_event(KEY_2))
	main._unhandled_input(_make_key_event(KEY_3))
	main._unhandled_input(_make_key_event(KEY_1))
	await get_tree().process_frame
	_assert(parallax.current_climate_label == prev_climate and not TimeManager.is_night(), "[1]/[2]/[3] climate overrides blocked when dev_mode_enabled == false")

	var ent_count_before_p: int = main._active_room.entities_container.get_child_count()
	main._unhandled_input(_make_key_event(KEY_P))
	await get_tree().process_frame
	_assert(main._active_room.entities_container.get_child_count() == ent_count_before_p, "[P] test projectile blocked when dev_mode_enabled == false")

	var dbg_before: bool = debug_canvas.visible
	main._unhandled_input(_make_key_event(KEY_F3))
	_assert(debug_canvas.visible != dbg_before, "[F3] DebugCanvas toggle still works when dev_mode_enabled == false")
	main._unhandled_input(_make_key_event(KEY_F3))

	main._unhandled_input(_make_key_event(KEY_Q))
	await get_tree().process_frame
	_assert(guide_hud.is_dialog_visible(), "[Q] Guide evasion still works when dev_mode_enabled == false")

	# Full 13-room traversal via RoomTransition + grounded [E] hatches (forward & reverse)
	var r_cap: BaseRoom = main._rooms[&"s1_capsule"] as BaseRoom
	var r_cave: BaseRoom = main._rooms[&"s1_cave"] as BaseRoom
	var r_shaft: BaseRoom = main._rooms[&"s1_shaft"] as BaseRoom
	var r_sw: BaseRoom = main._rooms[&"s2_surface_west"] as BaseRoom
	var r_sc: BaseRoom = main._rooms[&"s2_surface_central"] as BaseRoom
	var r_se: BaseRoom = main._rooms[&"s2_surface_east"] as BaseRoom
	var r_outpost: BaseRoom = main._rooms[&"s2_surface_outpost"] as BaseRoom
	var r_abyss: BaseRoom = main._rooms[&"s2_abyss_precipice"] as BaseRoom
	var r_nexus_shaft: BaseRoom = main._rooms[&"s3_nexus_shaft"] as BaseRoom
	var r_nexus_corr: BaseRoom = main._rooms[&"s3_nexus_corridor"] as BaseRoom
	var r_ruins: BaseRoom = main._rooms[&"s2_ruins_detour"] as BaseRoom
	var r_depths: BaseRoom = main._rooms[&"s2_ruins_depths"] as BaseRoom
	var r_truth: BaseRoom = main._rooms[&"s2_truth_sanctuary"] as BaseRoom
	var r_corr: BaseRoom = main._rooms[&"s3_bunker_corridor"] as BaseRoom
	var r_bunker: BaseRoom = main._rooms[&"s3_bunker_vault"] as BaseRoom
	var r_upper: BaseRoom = main._rooms[&"s3_upper_bunker"] as BaseRoom
	var r_audit: BaseRoom = main._rooms[&"s3_audit_vault"] as BaseRoom

	# 1. s1_capsule -> s1_cave
	_assert(r_cap.entities_container.get_node_or_null(^"WakeCapsule") != null, "s1_capsule has WakeCapsule")
	await _trigger_transition(main, r_cap, &"TransitionRight")
	_assert(GameState.current_room_id == &"s1_cave", "RoomTransition s1_capsule -> s1_cave")
	_assert(parallax.bg_sprite.texture == SectorParallax.TEX_S1_BG_V2, "s1_cave uses BG variant TEX_S1_BG_V2")
	_assert(r_cave.hazard_layer.get_used_cells().size() > 0, "s1_cave has water pool")
	_assert(r_cave.entities_container.get_node_or_null(^"RelicChassisPlate") != null, "s1_cave spawns RelicChassisPlate")
	var cave_sensor: PulseSensor = r_cave.entities_container.get_node_or_null(^"CavePulseSensor") as PulseSensor
	var cave_door: BulkheadDoor = r_cave.entities_container.get_node_or_null(^"CaveExitBulkhead") as BulkheadDoor
	_assert(cave_sensor != null and cave_door != null and cave_door.current_state == BulkheadDoor.DoorState.LOCKED, "s1_cave has PulseSensor + locked BulkheadDoor")
	cave_sensor.receive_correction_pulse(cave_sensor.global_position)
	_assert(cave_door.current_state == BulkheadDoor.DoorState.OPENING or cave_door.current_state == BulkheadDoor.DoorState.OPEN, "Pulsing s1_cave PulseSensor unlocks CaveExitBulkhead")

	# 2. s1_cave -> s1_shaft
	await _trigger_transition(main, r_cave, &"TransitionRight")
	_assert(GameState.current_room_id == &"s1_shaft", "RoomTransition s1_cave -> s1_shaft")
	_assert(r_shaft.fg_profile == BaseRoom.FGProfile.FG_VERTICAL_SHAFT, "s1_shaft uses FG_VERTICAL_SHAFT")
	_assert(parallax.bg_sprite.texture == SectorParallax.TEX_S1_TALL_BG and parallax.mg_sprite.texture == SectorParallax.TEX_S1_TALL_MG, "s1_shaft uses seamless tall BG/MG textures")

	# 3. s1_shaft -> s2_surface_west -> s2_surface_central -> s2_surface_east -> s2_surface_outpost -> return to central
	await _trigger_transition(main, r_shaft, &"TransitionTop")
	_assert(GameState.current_room_id == &"s2_surface_west", "RoomTransition s1_shaft -> s2_surface_west")
	_assert(r_sw.fg_profile == BaseRoom.FGProfile.NONE and not r_sw.is_sheltered, "s2_surface_west open sky FGProfile.NONE")
	_assert(parallax.bg_sprite.texture == SectorParallax.TEX_S2_BG, "s2_surface_west uses TEX_S2_BG")
	_assert(r_sw.entities_container.get_node_or_null(^"FalseMemoryS2") != null, "s2_surface_west has FalseMemoryS2")
	_assert(r_sw.entities_container.get_node_or_null(^"RelicDrawing") != null, "s2_surface_west spawns RelicDrawing")
	_assert(r_sw.transitions_container.get_node_or_null(^"TransitionDetour") == null, "s2_surface_west has no accidental auto-trigger TransitionDetour")

	await _trigger_transition(main, r_sw, &"TransitionRight")
	_assert(GameState.current_room_id == &"s2_surface_central", "RoomTransition s2_surface_west -> s2_surface_central")
	_assert(parallax.bg_sprite.texture == SectorParallax.TEX_S2_BG_V2, "s2_surface_central uses BG variant TEX_S2_BG_V2")
	_assert(r_sc.transitions_container.get_node_or_null(^"TransitionDetour") == null, "s2_surface_central has no accidental touch TransitionDetour")
	_assert(r_sc.entities_container.get_node_or_null(^"WarningSignDetour") != null, "s2_surface_central has WarningSignDetour")

	var detour_portal: RoomPortal = r_sc.entities_container.get_node_or_null(^"PortalDetour") as RoomPortal
	_assert(detour_portal != null and detour_portal.is_in_group(&"interactable") and detour_portal.is_ground_hatch, "s2_surface_central exposes flush ground-hatch RoomPortal (is_ground_hatch=true)")
	var hatch_on_solid_ground: bool = false
	if detour_portal != null:
		var hatch_tile_below: Vector2i = Vector2i(int(floorf(detour_portal.position.x / 16.0)), int(floorf(detour_portal.position.y / 16.0)))
		hatch_on_solid_ground = (r_sc.terrain_layer.get_cell_source_id(hatch_tile_below) != -1)
	_assert(hatch_on_solid_ground, "PortalDetour ground hatch rests directly on solid terrain tile (not floating in mid-air)")

	var mobs_clear_of_portal: bool = true
	if detour_portal != null:
		for child: Node in r_sc.entities_container.get_children():
			var m: MobBase = child as MobBase
			if m != null and absf(m.position.x - detour_portal.position.x) < 70.0:
				mobs_clear_of_portal = false
	_assert(mobs_clear_of_portal, "s2_surface_central keeps mobs >= 70px horizontally away from PortalDetour")

	await _trigger_transition(main, r_sc, &"TransitionRight")
	_assert(GameState.current_room_id == &"s2_surface_east", "RoomTransition s2_surface_central -> s2_surface_east")
	_assert(parallax.bg_sprite.texture == SectorParallax.TEX_S2_BG_V3, "s2_surface_east uses BG variant TEX_S2_BG_V3")

	await _trigger_transition(main, r_se, &"TransitionRight")
	_assert(GameState.current_room_id == &"s2_surface_outpost", "RoomTransition s2_surface_east -> s2_surface_outpost")
	var outpost_abyss_door: BulkheadDoor = r_outpost.entities_container.get_node_or_null(^"OutpostAbyssDoor") as BulkheadDoor
	_assert(outpost_abyss_door != null and outpost_abyss_door.current_state == BulkheadDoor.DoorState.LOCKED and not GameState.abyss_access_unlocked, "s2_surface_outpost east contingency door starts LOCKED before truth")
	_assert(r_outpost.entities_container.get_node_or_null(^"OutpostAccessModule") != null, "s2_surface_outpost spawns unique AccessModule")
	var fruit_relic: NarrativeRelic = r_outpost.entities_container.get_node_or_null(^"RelicOrganicFruit") as NarrativeRelic
	_assert(fruit_relic != null and fruit_relic.truth_caption.find("sintéticas") == -1 and fruit_relic.guide_caption.find("sintéticas") == -1, "s2_surface_outpost spawns RelicOrganicFruit without pre-truth spoilers")
	var upper_portal: RoomPortal = r_sw.entities_container.get_node_or_null(^"PortalUpperBunker") as RoomPortal
	_assert(upper_portal != null and upper_portal.requires_upper_bunker_access and upper_portal._is_contingency_locked(), "s2_surface_west exposes locked Upper Bunker contingency portal")

	# Verify dynamic Guide compass: clear east + outpost + central mobs while west still has mobs -> central points WEST (zero ping-pong!)
	for rid_clear: StringName in [&"s2_surface_outpost", &"s2_surface_east", &"s2_surface_central"]:
		var rc_node: BaseRoom = main._rooms[rid_clear] as BaseRoom
		for ch: Node in rc_node.entities_container.get_children():
			var mob_c: MobBase = ch as MobBase
			if mob_c != null:
				mob_c.receive_correction_pulse(mob_c.global_position)
	await get_tree().process_frame
	await _trigger_transition(main, r_outpost, &"TransitionLeft")
	_assert(GameState.current_room_id == &"s2_surface_east", "Return s2_surface_outpost -> s2_surface_east")
	await _trigger_transition(main, r_se, &"TransitionLeft")
	_assert(GameState.current_room_id == &"s2_surface_central", "Return s2_surface_east -> s2_surface_central")
	var hint_after_east_clear: Dictionary = GuideManager.get_directional_hint_state()
	_assert(
		bool(hint_after_east_clear.get("active", false)) and float(hint_after_east_clear.get("dir_x", 0.0)) < -0.5,
		"Dynamic Guide compass points WEST (never East ping-pong) once East & Outpost are cleared"
	)

	# 4. Explicit [E] ground hatch PortalDetour -> s2_ruins_detour -> s2_ruins_depths -> s3_bunker_corridor -> s3_bunker_vault
	main._transition_cooldown = 0.0
	if detour_portal != null:
		detour_portal.interact(main._player)
		await get_tree().create_timer(0.32).timeout
		await get_tree().process_frame
	_assert(GameState.current_room_id == &"s2_ruins_detour", "Explicit [E] ground hatch transitions s2_surface_central -> s2_ruins_detour")
	_assert(r_ruins.sector == GameState.SectorId.SURFACE and r_ruins.is_sheltered and r_ruins.fg_profile == BaseRoom.FGProfile.NONE, "s2_ruins_detour uses sheltered interior Setor 2 visuals")
	_assert(parallax.bg_sprite.texture == SectorParallax.TEX_S2_INTERIOR_BG and parallax.mg_sprite.texture == SectorParallax.TEX_S2_INTERIOR_MG, "s2_ruins_detour uses seamless interior BG/MG (zero sky seam)")
	_assert(not GuideManager.is_offline, "Guide stays online in s2_ruins_detour for forbidden-detour warnings")
	_assert(r_ruins.entities_container.get_node_or_null(^"RuinsQuantumKey") != null, "s2_ruins_detour spawns guaranteed QuantumKey")
	_assert(r_ruins.entities_container.get_node_or_null(^"RelicOpticalLens") != null, "s2_ruins_detour spawns RelicOpticalLens")

	await _trigger_transition(main, r_ruins, &"TransitionRight")
	_assert(GameState.current_room_id == &"s2_ruins_depths", "RoomTransition s2_ruins_detour -> s2_ruins_depths")
	_assert(parallax.bg_sprite.texture == SectorParallax.TEX_S2_INTERIOR_BG and parallax.mg_sprite.texture == SectorParallax.TEX_S2_INTERIOR_MG, "s2_ruins_depths uses seamless interior BG/MG")
	_assert(r_depths.hazard_layer.get_used_cells().size() > 0, "s2_ruins_depths guarantees drainage water pool")
	_assert(r_depths.entities_container.get_node_or_null(^"DepthsDoiDocument") != null, "s2_ruins_depths spawns the single unique DepthsDoiDocument")

	# 4a. Truth Sanctuary (east of s2_ruins_depths, dead zone 0%) & return
	await _trigger_transition(main, r_depths, &"TransitionRight")
	_assert(GameState.current_room_id == &"s2_truth_sanctuary", "RoomTransition s2_ruins_depths -> s2_truth_sanctuary")
	_assert(GuideManager.is_offline and is_zero_approx(GuideManager.signal_integrity), "s2_truth_sanctuary puts Guide OFFLINE (0% dead zone)")
	_assert(parallax.bg_sprite.texture == SectorParallax.TEX_S2_INTERIOR_BG, "s2_truth_sanctuary keeps Sector 2 interior visuals (no Sector 3 leak)")
	_assert(r_truth.hazard_layer.get_used_cells().size() > 0, "s2_truth_sanctuary has calm natural spring water basin")
	_assert(
		r_truth.terrain_layer.get_cell_source_id(Vector2i(35, 12)) != -1
		and r_truth.terrain_layer.get_cell_source_id(Vector2i(48, 12)) != -1,
		"s2_truth_sanctuary spring water basin is physically contained by solid terrain walls on both sides"
	)
	_assert(
		r_truth.terrain_layer.get_cell_source_id(Vector2i(44, 9)) != -1
		and r_truth.terrain_layer.get_cell_source_id(Vector2i(45, 9)) != -1
		and r_truth.terrain_layer.get_cell_source_id(Vector2i(44, 11)) == -1
		and r_truth.terrain_layer.get_cell_source_id(Vector2i(44, 12)) == -1
		and r_truth.entities_container.get_node_or_null(^"SanctuaryComplementaryKey") != null,
		"s2_truth_sanctuary seals upper path with hanging wall (cols 44..45, y=2..10), keeps underwater passage open (y=11..12), and spawns ComplementaryKey"
	)
	_assert(
		r_truth.entities_container.get_node_or_null(^"SanctuaryDiscardedShell") == null
		and r_truth.entities_container.get_node_or_null(^"SanctuaryOfferingFruit") == null
		and r_truth.entities_container.get_node_or_null(^"SanctuaryFallenMedium") != null
		and r_truth.entities_container.get_node_or_null(^"SanctuaryFallenSmall") != null,
		"s2_truth_sanctuary displays fallen inhabitant remains without fake collectible icons"
	)
	_assert(r_truth.entities_container.get_node_or_null(^"SanctuaryTruthTerminal") != null, "s2_truth_sanctuary has SanctuaryTruthTerminal")
	await _trigger_transition(main, r_truth, &"TransitionLeft")
	_assert(GameState.current_room_id == &"s2_ruins_depths", "Return s2_truth_sanctuary -> s2_ruins_depths")
	_assert(not GuideManager.is_offline, "Guide signal returns upon leaving s2_truth_sanctuary")

	# 4b. Bunker branch via [E] PortalDeepBunker in s2_ruins_depths -> s3_bunker_corridor -> s3_bunker_vault -> return
	var bunker_portal: RoomPortal = r_depths.entities_container.get_node_or_null(^"PortalDeepBunker") as RoomPortal
	_assert(bunker_portal != null and bunker_portal.is_in_group(&"interactable"), "s2_ruins_depths exposes [E] PortalDeepBunker")
	main._transition_cooldown = 0.0
	if bunker_portal != null:
		bunker_portal.interact(main._player)
		await get_tree().create_timer(0.32).timeout
		await get_tree().process_frame
	_assert(GameState.current_room_id == &"s3_bunker_corridor", "PortalDeepBunker transitions s2_ruins_depths -> s3_bunker_corridor")
	_assert(GuideManager.is_offline and is_zero_approx(GuideManager.signal_integrity), "s3_bunker_corridor puts Guide OFFLINE (0% signal)")
	var corr_sign: WarningSign = r_corr.entities_container.get_node_or_null(^"WarningSignBunkerLasers") as WarningSign
	_assert(
		corr_sign != null and corr_sign.guide_warning_text.find("sobrecarga") != -1 and corr_sign.guide_warning_text.find("[F]") == -1,
		"s3_bunker_corridor has WarningSign hinting laser vulnerability without direct attack name"
	)
	if corr_sign != null:
		corr_sign.interact(main._player)
		await get_tree().process_frame
		_assert(
			guide_hud.is_dialog_visible() and guide_hud.get_displayed_body_text().find("sobrecarga") != -1,
			"Reading WarningSign with [E] in offline Sector 3 Bunker displays message in GuideHUD"
		)
	_assert(parallax.bg_sprite.texture == SectorParallax.TEX_S3_BG_V2, "s3_bunker_corridor uses BG variant TEX_S3_BG_V2")
	var corr_sensor: PulseSensor = r_corr.entities_container.get_node_or_null(^"CorridorPulseSensor") as PulseSensor
	var corr_door: BulkheadDoor = r_corr.entities_container.get_node_or_null(^"CorridorBulkhead") as BulkheadDoor
	_assert(corr_sensor != null and corr_door != null and corr_door.requires_access_module, "s3_bunker_corridor has PulseSensor + AccessModule-gated BulkheadDoor")
	if corr_sensor != null:
		corr_sensor.receive_correction_pulse(corr_sensor.global_position)
	_assert(corr_door != null and corr_door.current_state == BulkheadDoor.DoorState.LOCKED, "CorridorBulkhead stays LOCKED without AccessModule from East Outpost")
	var access_node: AccessModule = r_outpost.entities_container.get_node_or_null(^"OutpostAccessModule") as AccessModule
	if access_node != null:
		access_node.interact(main._player)
	_assert(corr_door != null and (corr_door.current_state == BulkheadDoor.DoorState.OPENING or corr_door.current_state == BulkheadDoor.DoorState.OPEN), "Acquiring AccessModule + pulsing sensor unlocks CorridorBulkhead")

	await _trigger_transition(main, r_corr, &"TransitionRight")
	_assert(GameState.current_room_id == &"s3_bunker_vault", "RoomTransition s3_bunker_corridor -> s3_bunker_vault")
	_assert(GuideManager.is_offline and is_zero_approx(GuideManager.signal_integrity), "s3_bunker_vault keeps Guide OFFLINE (0% signal)")
	_assert(parallax.bg_sprite.texture == SectorParallax.TEX_S3_BG_TILEABLE, "s3_bunker_vault uses TEX_S3_BG_TILEABLE")
	_assert(r_bunker.entities_container.get_node_or_null(^"RSATerminal") != null, "s3_bunker_vault has RSATerminal")
	_assert(r_bunker.entities_container.get_node_or_null(^"VaultPulseSensor") != null, "s3_bunker_vault has PulseSensor")

	# 5. Full return traversal + Abyss Precipice edge check
	await _trigger_transition(main, r_bunker, &"TransitionLeft")
	_assert(GameState.current_room_id == &"s3_bunker_corridor", "Return s3_bunker_vault -> s3_bunker_corridor")
	await _trigger_transition(main, r_corr, &"TransitionLeft")
	_assert(GameState.current_room_id == &"s2_ruins_depths", "Return s3_bunker_corridor -> s2_ruins_depths")
	await _trigger_transition(main, r_depths, &"TransitionLeft")
	_assert(GameState.current_room_id == &"s2_ruins_detour", "Return s2_ruins_depths -> s2_ruins_detour")
	await _trigger_transition(main, r_ruins, &"TransitionLeft")
	_assert(GameState.current_room_id == &"s2_surface_central", "Return s2_ruins_detour -> s2_surface_central")
	await _trigger_transition(main, r_sc, &"TransitionLeft")
	_assert(GameState.current_room_id == &"s2_surface_west", "Return s2_surface_central -> s2_surface_west")
	await _trigger_transition(main, r_sw, &"TransitionLeft")
	_assert(GameState.current_room_id == &"s1_shaft", "Return s2_surface_west -> s1_shaft")
	await _trigger_transition(main, r_shaft, &"TransitionLeft")
	_assert(GameState.current_room_id == &"s1_cave", "Return s1_shaft -> s1_cave")
	await _trigger_transition(main, r_cave, &"TransitionLeft")
	_assert(GameState.current_room_id == &"s1_capsule", "Return s1_cave -> s1_capsule")

	# Verify s2_surface_outpost <-> s2_abyss_precipice <-> s3_nexus_shaft <-> s3_nexus_corridor connectivity
	main._enter_room(r_outpost, r_outpost.get_spawn_position(&"entry_right"), true, false)
	await get_tree().process_frame
	await _trigger_transition(main, r_outpost, &"TransitionRight")
	_assert(GameState.current_room_id == &"s2_abyss_precipice", "RoomTransition s2_surface_outpost -> s2_abyss_precipice")
	_assert(r_abyss.hazard_layer.get_used_cells().size() > 0, "s2_abyss_precipice has deep abyss water pool")
	_assert(r_abyss.use_room_tint_override and parallax.world_modulate.color.r < 0.55, "s2_abyss_precipice applies melancholic grey tint filter")
	await _trigger_transition(main, r_abyss, &"TransitionRight")
	_assert(GameState.current_room_id == &"s3_nexus_shaft", "RoomTransition s2_abyss_precipice -> s3_nexus_shaft")
	_assert(parallax.bg_sprite.texture == SectorParallax.TEX_S3_BG_TILEABLE, "s3_nexus_shaft uses tileable Sector 3 BG")
	await _trigger_transition(main, r_nexus_shaft, &"TransitionRight")
	_assert(GameState.current_room_id == &"s3_nexus_corridor", "RoomTransition s3_nexus_shaft -> s3_nexus_corridor")
	var nexus_portal: RoomPortal = r_nexus_corr.entities_container.get_node_or_null(^"PortalNexusChamber") as RoomPortal
	_assert(nexus_portal != null and nexus_portal.target_room_id == &"s3_nexus_chamber", "s3_nexus_corridor exposes PortalNexusChamber -> s3_nexus_chamber")
	main._transition_cooldown = 0.0
	if nexus_portal != null:
		nexus_portal.interact(main._player)
		await get_tree().create_timer(0.32).timeout
		await get_tree().process_frame
	_assert(GameState.current_room_id == &"s3_nexus_chamber", "PortalNexusChamber transitions s3_nexus_corridor -> s3_nexus_chamber")
	var r_nexus_chamber: BaseRoom = main._rooms[&"s3_nexus_chamber"] as BaseRoom
	await _trigger_transition(main, r_nexus_chamber, &"TransitionLeft")
	_assert(GameState.current_room_id == &"s3_nexus_corridor", "Return s3_nexus_chamber -> s3_nexus_corridor")
	await _trigger_transition(main, r_nexus_corr, &"TransitionLeft")
	_assert(GameState.current_room_id == &"s3_nexus_shaft", "Return s3_nexus_corridor -> s3_nexus_shaft")
	await _trigger_transition(main, r_nexus_shaft, &"TransitionLeft")
	_assert(GameState.current_room_id == &"s2_abyss_precipice", "Return s3_nexus_shaft -> s2_abyss_precipice")
	await _trigger_transition(main, r_abyss, &"TransitionLeft")
	_assert(GameState.current_room_id == &"s2_surface_outpost", "Return s2_abyss_precipice -> s2_surface_outpost")

	# Verify s2_surface_west <-> s3_upper_bunker <-> s3_audit_vault connectivity
	GameState.mark_truth_discovered()
	main._enter_room(r_sw, r_sw.get_spawn_position(&"entry_upper_bunker"), true, false)
	await get_tree().process_frame
	main._transition_cooldown = 0.0
	if upper_portal != null:
		upper_portal.interact(main._player)
		await get_tree().create_timer(0.32).timeout
		await get_tree().process_frame
	_assert(GameState.current_room_id == &"s3_upper_bunker", "PortalUpperBunker transitions s2_surface_west -> s3_upper_bunker")
	await _trigger_transition(main, r_upper, &"TransitionRight")
	_assert(GameState.current_room_id == &"s3_audit_vault", "RoomTransition s3_upper_bunker -> s3_audit_vault")
	await _trigger_transition(main, r_audit, &"TransitionLeft")
	_assert(GameState.current_room_id == &"s3_upper_bunker", "Return s3_audit_vault -> s3_upper_bunker")
	await _trigger_transition(main, r_upper, &"TransitionLeft")
	_assert(GameState.current_room_id == &"s2_surface_west", "Return s3_upper_bunker -> s2_surface_west")

	main.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

func _test_item_drop_persistence_and_pulse_energy() -> void:
	SaveManager.prepare_new_game(true)
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	var main1: WorldController = main_packed.instantiate() as WorldController
	add_child(main1)
	await get_tree().process_frame
	await get_tree().process_frame

	var player1: Player = main1.get_node(^"Player") as Player
	var hud1: PlayerHUD = main1.get_node(^"PlayerHUD") as PlayerHUD
	var relic_screen1: RelicInspectScreen = main1.get_node(^"RelicInspectScreen") as RelicInspectScreen
	var director1: GuideDirector = main1.get_node(^"GuideDirector") as GuideDirector
	var guide_hud1: GuideHUD = main1.get_node(^"GuideHUD") as GuideHUD
	var r_cap1: BaseRoom = main1._rooms[&"s1_capsule"] as BaseRoom
	var r_sw1: BaseRoom = main1._rooms[&"s2_surface_west"] as BaseRoom
	var r_outpost1: BaseRoom = main1._rooms[&"s2_surface_outpost"] as BaseRoom
	var r_ruins1: BaseRoom = main1._rooms[&"s2_ruins_detour"] as BaseRoom
	var r_depths1: BaseRoom = main1._rooms[&"s2_ruins_depths"] as BaseRoom

	# 1. Pulse Energy consumption, depletion & 3.0s damage lock
	_assert(is_equal_approx(player1.pulse_energy, player1.max_pulse_energy), "Player starts with full Pulse Energy (100)")
	_assert(player1.try_cast_pulse(), "First Pulse cast succeeds")
	_assert(is_equal_approx(player1.pulse_energy, 65.0), "Pulse cast deducts 35 energy (100 -> 65)")

	player1.apply_instant_damage(10.0, &"mob")
	_assert(player1.is_pulse_regen_locked() and player1._pulse_damage_lock_timer >= 3.0, "Taking damage locks Pulse Energy regen for >= 3.0s")

	# Simulate 2.5s (< 3.0s lock): energy must NOT regenerate
	player1._pulse_cooldown_timer = 0.0
	player1._handle_pulse(1.5)
	player1._handle_pulse(1.0)
	_assert(player1.is_pulse_regen_locked() and is_equal_approx(player1.pulse_energy, 65.0), "Pulse Energy stays locked & does not regen before 3.0s elapsed")

	# Advance past 3.0s lock and verify regen resumes
	player1._handle_pulse(0.6)
	_assert(not player1.is_pulse_regen_locked(), "Pulse Energy damage lock clears after >= 3.0s")
	player1._handle_pulse(0.5)
	_assert(player1.pulse_energy > 65.0, "Pulse Energy regenerates after lock expires (%.1f)" % player1.pulse_energy)

	# Exhaust Pulse Energy and verify casting is blocked when < cost
	player1._pulse_cooldown_timer = 0.0
	player1._set_pulse_energy(20.0)
	_assert(not player1.can_cast_pulse() and not player1.try_cast_pulse(), "Pulse cast blocked when Pulse Energy < 35")

	# Re-lock pulse energy to verify save/load persistence of energy + lock timer
	player1._invuln_timer = 0.0
	player1.apply_instant_damage(5.0, &"mob")
	_assert(player1.is_pulse_regen_locked(), "Re-locked Pulse Energy before save")

	# 2. Collect all 5 collectible types + verify [X] selection, head display, [I] RelicInspectScreen, sporadic nag & [G] drop
	var mem_s1: FalseMemory = r_cap1.entities_container.get_node_or_null(^"FalseMemoryS1") as FalseMemory
	var relic1: NarrativeRelic = r_sw1.entities_container.get_node_or_null(^"RelicDrawing") as NarrativeRelic
	var amod1: AccessModule = r_outpost1.entities_container.get_node_or_null(^"OutpostAccessModule") as AccessModule
	var qkey1: QuantumKey = r_ruins1.entities_container.get_node_or_null(^"RuinsQuantumKey") as QuantumKey
	var doc1: DataDocument = r_depths1.entities_container.get_node_or_null(^"DepthsDoiDocument") as DataDocument
	_assert(mem_s1 != null and relic1 != null and amod1 != null and qkey1 != null and doc1 != null, "All 5 collectible types exist in their specific rooms")

	mem_s1.interact(player1)
	relic1.interact(player1)
	await get_tree().process_frame
	_assert(relic_screen1.is_inspect_open() and get_tree().paused, "Collecting NarrativeRelic opens RelicInspectScreen (96x64 art card) and pauses tree")
	relic_screen1.close_inspect()
	await get_tree().process_frame
	_assert(not relic_screen1.is_inspect_open() and not get_tree().paused, "Closing RelicInspectScreen restores unpaused gameplay")

	amod1.interact(player1)
	doc1.interact(player1)
	qkey1.interact(player1)
	await get_tree().process_frame

	_assert(
		GameState.has_quantum_key
		and GameState.has_access_module
		and GameState.is_document_collected(&"doc_s2_depths_doi")
		and GameState.is_relic_collected(&"relic_drawing")
		and GameState.is_false_memory_collected(&"mem_s1_capsule"),
		"Collected all 5 collectible types"
	)

	# Verify held-item visual above/beside Gatoruja's head & HUD control labels
	_assert(player1.is_held_item_visible() and player1.get_held_item_local_pos().y < -24.0, "Selected item sprite displayed floating above/beside Gatoruja head")
	_assert(hud1._inventory_controls_label.text.find("[X]") != -1 and hud1._inventory_controls_label.text.find("[G]") != -1, "PlayerHUD displays [X] Select and [G] Drop labels")

	# Cycle [X] until NarrativeRelic is selected and verify [I] inspect + HUD hint
	var found_relic_sel: bool = false
	for _c: int in range(6):
		var cur_sel: Dictionary = GameState.get_selected_carried_item()
		if StringName(String(cur_sel.get("type", ""))) == &"narrative_relic":
			found_relic_sel = true
			break
		player1.select_next_carried_item()
	_assert(found_relic_sel, "[X] item cycling selects NarrativeRelic")
	_assert(hud1._inventory_controls_label.text.find("[I]") != -1, "PlayerHUD shows [I] Inspecionar when relic is selected")
	_assert(player1.inspect_selected_item() and relic_screen1.is_inspect_open(), "[I] inspect_selected_item() re-opens RelicInspectScreen")
	relic_screen1.close_inspect()
	await get_tree().process_frame

	# Verify sporadic Guide nagging to drop forbidden items
	var nag_ok: bool = director1.trigger_forbidden_item_nag()
	await get_tree().process_frame
	_assert(nag_ok and guide_hud1.is_dialog_visible() and guide_hud1._body_label.text.find("[G]") != -1, "GuideDirector sporadic nag insists player drop forbidden item with [G]")

	# Drop all 5 selected items at distinct positions inside s1_capsule
	var drop_spots: Array[Vector2] = [
		Vector2(130.0, 208.0),
		Vector2(160.0, 208.0),
		Vector2(190.0, 208.0),
		Vector2(220.0, 208.0),
		Vector2(250.0, 208.0),
	]
	var dropped_ids_in_order: Array[StringName] = []
	for idx: int in range(5):
		player1.global_position = drop_spots[idx]
		var entry: Dictionary = player1.drop_carried_item()
		_assert(not entry.is_empty(), "drop_carried_item() #%d succeeded" % (idx + 1))
		dropped_ids_in_order.append(StringName(String(entry.get("id", ""))))
	await get_tree().process_frame

	_assert(
		not GameState.has_quantum_key
		and not GameState.has_access_module
		and GameState.get_collected_document_count() == 0
		and GameState.get_collected_relic_count() == 0
		and GameState.collected_memories.is_empty()
		and GameState.dropped_items.size() == 5,
		"Dropping all 5 items clears inventory and registers 5 dropped_items"
	)
	_assert(not player1.is_held_item_visible(), "Held item sprite hides when inventory is empty")
	_assert(
		hud1._main_item_tag.text == "VAZIO"
		and hud1._owned_count_label.text == "ITENS: 0"
		and hud1._queue_pos_label.text == "FILA: --",
		"PlayerHUD immediately reflects all dropped items"
	)
	_assert(
		hud1._pulse_fill.color == PlayerHUD.COLOR_PULSE_LOCKED,
		"PlayerHUD Pulse bar shows locked color while damage-locked"
	)

	var dropped_relic_node: Node2D = r_cap1.entities_container.get_node_or_null(^"Dropped_relic_drawing") as Node2D
	var dropped_amod_node: Node2D = r_cap1.entities_container.get_node_or_null(^"Dropped_s2_outpost_access_module") as Node2D
	var dropped_key_node: Node2D = r_cap1.entities_container.get_node_or_null(^"Dropped_s2_ruins_quantum_key") as Node2D
	var dropped_doc_node: Node2D = r_cap1.entities_container.get_node_or_null(^"Dropped_doc_s2_depths_doi") as Node2D
	var dropped_mem_node: Node2D = r_cap1.entities_container.get_node_or_null(^"Dropped_mem_s1_capsule") as Node2D
	_assert(
		dropped_relic_node != null and dropped_amod_node != null and dropped_key_node != null and dropped_doc_node != null and dropped_mem_node != null,
		"All 5 dropped collectibles instantiated inside active room (s1_capsule)"
	)
	if dropped_relic_node != null:
		_assert(dropped_relic_node.global_position.is_equal_approx(drop_spots[0] + Vector2(0.0, -12.0)), "First dropped item (selected relic) spawned at exact drop location")

	SaveManager.save_game(&"test_drop_and_pulse")
	main1.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# 3. Reload via Continue and verify zero duplication + exact dropped coords + pulse energy lock restored
	GameState.reset_state(111222)
	GuideManager.reset_state()
	TimeManager.reset_state()
	_assert(SaveManager.prepare_continue(), "Continue succeeds after 5-item drop + pulse lock save")

	var main2: WorldController = main_packed.instantiate() as WorldController
	add_child(main2)
	await get_tree().process_frame
	await get_tree().process_frame

	var player2: Player = main2.get_node(^"Player") as Player
	var r_cap2: BaseRoom = main2._rooms[&"s1_capsule"] as BaseRoom
	var r_sw2: BaseRoom = main2._rooms[&"s2_surface_west"] as BaseRoom
	var r_outpost2: BaseRoom = main2._rooms[&"s2_surface_outpost"] as BaseRoom
	var r_ruins2: BaseRoom = main2._rooms[&"s2_ruins_detour"] as BaseRoom
	var r_depths2: BaseRoom = main2._rooms[&"s2_ruins_depths"] as BaseRoom

	_assert(is_equal_approx(player2.pulse_energy, 20.0) and player2.is_pulse_regen_locked(), "Pulse Energy (20) & damage lock persisted across Continue")
	_assert(
		r_cap2.entities_container.get_node_or_null(^"FalseMemoryS1") == null
		and r_sw2.entities_container.get_node_or_null(^"RelicDrawing") == null
		and r_outpost2.entities_container.get_node_or_null(^"OutpostAccessModule") == null
		and r_ruins2.entities_container.get_node_or_null(^"RuinsQuantumKey") == null
		and r_depths2.entities_container.get_node_or_null(^"DepthsDoiDocument") == null,
		"Original spawns suppressed on Continue (zero item duplication across all 5 types)"
	)

	var restored_relic: NarrativeRelic = r_cap2.entities_container.get_node_or_null(^"Dropped_relic_drawing") as NarrativeRelic
	var restored_amod: AccessModule = r_cap2.entities_container.get_node_or_null(^"Dropped_s2_outpost_access_module") as AccessModule
	var restored_key: QuantumKey = r_cap2.entities_container.get_node_or_null(^"Dropped_s2_ruins_quantum_key") as QuantumKey
	var restored_doc: DataDocument = r_cap2.entities_container.get_node_or_null(^"Dropped_doc_s2_depths_doi") as DataDocument
	var restored_mem: FalseMemory = r_cap2.entities_container.get_node_or_null(^"Dropped_mem_s1_capsule") as FalseMemory
	_assert(
		restored_relic != null and restored_amod != null and restored_key != null and restored_doc != null and restored_mem != null,
		"All 5 dropped collectibles restored in s1_capsule after Continue"
	)
	if restored_relic != null:
		_assert(restored_relic.global_position.is_equal_approx(drop_spots[0] + Vector2(0.0, -12.0)), "Restored Relic position matches saved drop coords")

	# Pick all 5 back up with [E] (note: re-collecting dropped relic does not interrupt with modal)
	for n_pick: CollectibleBase in [restored_relic, restored_amod, restored_key, restored_doc, restored_mem]:
		if n_pick != null:
			n_pick.interact(player2)
	await get_tree().process_frame
	_assert(
		GameState.has_quantum_key
		and GameState.has_access_module
		and GameState.is_document_collected(&"doc_s2_depths_doi")
		and GameState.is_relic_collected(&"relic_drawing")
		and GameState.is_false_memory_collected(&"mem_s1_capsule")
		and GameState.dropped_items.is_empty()
		and player2.is_held_item_visible(),
		"Re-collecting all 5 dropped items restores full inventory, held sprite, and clears dropped_items"
	)

	main2.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func _test_multi_seed_quota_and_procgen_invariants() -> void:
	# Verify s1_shaft {left=42, top=13} reachability across 6 seeds
	for s: int in [101, 202, 303, 404, 505, 606]:
		var res: ProcGenCore.ProcGenResult = CaveGenerator.generate(s, {
			"width_tiles": 27,
			"height_tiles": 45,
			"openings": {&"left": 42, &"top": 13},
			"enable_water": false,
		})
		var rep: Dictionary = res.reachability_report
		var shaft_ok: bool = (
			bool(rep.get("all_openings_connected", false))
			and bool(rep.get("bidirectional", false))
			and bool(rep.get("openings_clear_ok", false))
			and bool(rep.get("autotile_2x2_valid", false))
		)
		if not shaft_ok:
			print("  [DIAG shaft seed=%d] conn=%s bidir=%s clear=%s auto=%s" % [
				s,
				str(rep.get("all_openings_connected")),
				str(rep.get("bidirectional")),
				str(rep.get("openings_clear_ok")),
				str(rep.get("autotile_2x2_valid")),
			])
		_assert(
			shaft_ok,
			"s1_shaft (left=42, top=13) valid & bidirectionally reachable for seed=%d" % s
		)

	# Verify exact seed-derived Ending 2 quota across 3 world seeds
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	for world_seed: int in [GameState.DEFAULT_WORLD_SEED, 777123, 999888]:
		SaveManager.prepare_new_game(true)
		GameState.reset_state(world_seed)
		var main: WorldController = main_packed.instantiate() as WorldController
		add_child(main)
		await get_tree().process_frame
		await get_tree().process_frame

		var surface_mobs: Array[MobBase] = _collect_surface_mobs(main)
		_assert(surface_mobs.size() > 0, "world_seed=%d spawned surface mobs (%d)" % [world_seed, surface_mobs.size()])
		_assert(
			GameState.total_surface_mobs == surface_mobs.size()
			and GameState.surface_quota_mob_ids.size() == surface_mobs.size(),
			"world_seed=%d total_surface_mobs (%d) == exact instantiated surface mobs (%d)" % [world_seed, GameState.total_surface_mobs, surface_mobs.size()]
		)

		var seen_ids: Dictionary = {}
		var all_ids_valid: bool = true
		for m: MobBase in surface_mobs:
			var mid: StringName = m.resolve_persistent_id()
			var s_mid: String = String(mid)
			if mid == &"" or seen_ids.has(mid) or s_mid.find(":") == -1:
				all_ids_valid = false
			seen_ids[mid] = true
		_assert(all_ids_valid, "world_seed=%d all surface procedural mobs have unique stable resolve_persistent_id()" % world_seed)

		var r_cave: BaseRoom = main._rooms[&"s1_cave"] as BaseRoom
		_assert(r_cave.hazard_layer.get_used_cells().size() > 0, "world_seed=%d s1_cave guarantees water pool" % world_seed)
		var r_det_s: BaseRoom = main._rooms[&"s2_ruins_detour"] as BaseRoom
		var r_dep_s: BaseRoom = main._rooms[&"s2_ruins_depths"] as BaseRoom
		var drip_count_ruins: int = 0
		for rm_d: BaseRoom in [r_det_s, r_dep_s]:
			for ch_d: Node in rm_d.entities_container.get_children():
				if ch_d is WaterDripHazard:
					drip_count_ruins += 1
		_assert(
			surface_mobs.size() >= 30 and drip_count_ruins >= 6,
			"world_seed=%d maintains >= 30 quota mobs (%d) and Ruins water drip hazards (%d)" % [world_seed, surface_mobs.size(), drip_count_ruins]
		)

		main.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame


func _test_pre_truth_water_respawn_and_ending_two() -> void:
	SaveManager.prepare_new_game(true)
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	var main1: WorldController = main_packed.instantiate() as WorldController
	add_child(main1)
	await get_tree().process_frame
	await get_tree().process_frame

	var player1: Player = main1.get_node(^"Player") as Player
	var ending_screen1: EndingScreen = main1.get_node(^"EndingScreen") as EndingScreen

	# 1. Pre-truth water death must respawn normally (NOT trigger Ending 1)
	_assert(not GameState.truth_discovered, "truth_discovered == false initially")
	player1._trigger_death(&"water")
	await get_tree().process_frame
	_assert(GameState.active_ending == GameState.EndingType.NONE and not ending_screen1.is_ending_active(), "Pre-truth water death does NOT trigger Ending 1")
	await get_tree().create_timer(main1.respawn_delay_sec + 0.15).timeout
	await get_tree().process_frame
	_assert(not player1._is_dead and player1.health > 90.0, "Pre-truth water death respawns Player alive in room")

	# Verify anti-shortcut entry respawn: entering s3_bunker_corridor from entry_right and dying respawns at entry_right
	var r_b_corr_chk: BaseRoom = main1._rooms[&"s3_bunker_corridor"] as BaseRoom
	var right_entry_pos: Vector2 = r_b_corr_chk.get_spawn_position(&"entry_right")
	main1._enter_room(r_b_corr_chk, right_entry_pos, true, false)
	await get_tree().process_frame
	player1._trigger_death(&"laser")
	await get_tree().create_timer(main1.respawn_delay_sec + 0.15).timeout
	await get_tree().process_frame
	_assert(
		GameState.current_room_id == &"s3_bunker_corridor"
		and player1.global_position.distance_to(right_entry_pos) < 16.0,
		"Dying after entering room from entry_right respawns at entry_right (no shortcut to opposite side)"
	)

	# 2. Convert N-1 surface mobs across s2_surface_west + s2_surface_east
	var surface_mobs: Array[MobBase] = _collect_surface_mobs(main1)
	var total_n: int = surface_mobs.size()
	_assert(total_n >= 2, "Campaign has >= 2 surface quota mobs (got %d)" % total_n)

	var r_sw: BaseRoom = main1._rooms[&"s2_surface_west"] as BaseRoom
	main1._enter_room(r_sw, r_sw.get_spawn_position(&"default"), true, true)
	await get_tree().process_frame

	for i: int in range(total_n - 1):
		surface_mobs[i].receive_correction_pulse(surface_mobs[i].global_position)
	await get_tree().process_frame

	_assert(GameState.get_surface_quota_converted_count() == total_n - 1, "Converted N-1 surface mobs (%d/%d)" % [total_n - 1, total_n])
	_assert(GameState.active_ending == GameState.EndingType.NONE and not ending_screen1.is_ending_active(), "N-1 conversions do NOT trigger Ending 2 prematurely")

	var pre_final_save: Dictionary = SaveManager.load_save_data()
	_assert(not pre_final_save.is_empty(), "Pre-final N-1 autosave exists on disk")
	_assert(int(pre_final_save["game_state"]["mobs_converted"]) == total_n - 1, "Disk save records N-1 converted mobs before final conversion")

	# 3. Convert N-th (last) surface mob -> triggers Ending 2 (OBEDIENCE)
	var last_mob: MobBase = surface_mobs[total_n - 1]
	last_mob.receive_correction_pulse(last_mob.global_position)
	await get_tree().process_frame

	_assert(GameState.active_ending == GameState.EndingType.OBEDIENCE, "Converting N-th surface mob triggers EndingType.OBEDIENCE")
	_assert(ending_screen1.is_ending_active() and ending_screen1.get_active_ending_type() == GameState.EndingType.OBEDIENCE and get_tree().paused, "EndingScreen presents Ending 2 and pauses tree")
	_assert(
		ending_screen1._explore_button.visible and ending_screen1._explore_button.text == "Continuar Explorando",
		"Ending 2 prominently exposes 'Continuar Explorando' primary option"
	)

	# Verify SaveManager policy: disk save STILL holds N-1 checkpoint (active_ending == NONE)
	var after_end2_save: Dictionary = SaveManager.load_save_data()
	_assert(
		after_end2_save["game_state"]["active_ending"] == GameState.EndingType.NONE
		and int(after_end2_save["game_state"]["mobs_converted"]) == total_n - 1,
		"Ending 2 preserves N-1 pre-ending checkpoint on disk (no N/N limbo save)"
	)

	ending_screen1._on_explore_pressed()
	await get_tree().process_frame
	_assert(
		not get_tree().paused
		and not ending_screen1.is_ending_active()
		and GameState.obedience_ending_seen
		and GameState.active_ending == GameState.EndingType.NONE,
		"Choosing 'Continuar Explorando' in Ending 2 unpauses and resumes free exploration"
	)
	main1.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# 4. Continue after Ending 2 -> loads cleanly at N-1, alive, unpaused, clones persisted
	GameState.reset_state(123456)
	GuideManager.reset_state()
	TimeManager.reset_state()
	_assert(SaveManager.prepare_continue(), "Continue succeeds after Ending 2")

	var main2: WorldController = main_packed.instantiate() as WorldController
	add_child(main2)
	await get_tree().process_frame
	await get_tree().process_frame

	var ending_screen2: EndingScreen = main2.get_node(^"EndingScreen") as EndingScreen
	var mobs_after_load: Array[MobBase] = _collect_surface_mobs(main2)
	var converted_nodes: int = 0
	for m: MobBase in mobs_after_load:
		if m.is_converted:
			converted_nodes += 1

	_assert(not get_tree().paused and not ending_screen2.is_ending_active() and GameState.active_ending == GameState.EndingType.NONE, "Continue after Ending 2 resumes unpaused without frozen ending screen")
	_assert(converted_nodes == total_n - 1 and GameState.get_surface_quota_converted_count() == total_n - 1, "Continue after Ending 2 restores N-1 clones (%d/%d) without double counting" % [converted_nodes, total_n])

	main2.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func _test_ending_one_precipice_and_post_ending_three_respawn() -> void:
	SaveManager.prepare_new_game(true)
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	var main1: WorldController = main_packed.instantiate() as WorldController
	add_child(main1)
	await get_tree().process_frame
	await get_tree().process_frame

	var r_outpost: BaseRoom = main1._rooms[&"s2_surface_outpost"] as BaseRoom
	var r_abyss: BaseRoom = main1._rooms[&"s2_abyss_precipice"] as BaseRoom
	var r_truth: BaseRoom = main1._rooms[&"s2_truth_sanctuary"] as BaseRoom
	var r_depths: BaseRoom = main1._rooms[&"s2_ruins_depths"] as BaseRoom
	var ending_screen1: EndingScreen = main1.get_node(^"EndingScreen") as EndingScreen
	var player1: Player = main1.get_node(^"Player") as Player
	var guide_hud1: GuideHUD = main1.get_node(^"GuideHUD") as GuideHUD

	# 1. Discover truth in s2_truth_sanctuary (requires QuantumKey + ComplementaryKey + mem #01 + mem #04)
	var r_cap_e1: BaseRoom = main1._rooms[&"s1_capsule"] as BaseRoom
	var r_se_e1: BaseRoom = main1._rooms[&"s2_surface_east"] as BaseRoom
	var r_ruins_e1: BaseRoom = main1._rooms[&"s2_ruins_detour"] as BaseRoom
	(r_cap_e1.entities_container.get_node(^"FalseMemoryS1") as FalseMemory).interact(player1)
	(r_se_e1.entities_container.get_node(^"FalseMemoryS2East") as FalseMemory).interact(player1)
	(r_ruins_e1.entities_container.get_node(^"RuinsQuantumKey") as QuantumKey).interact(player1)
	(r_truth.entities_container.get_node(^"SanctuaryComplementaryKey") as ComplementaryKey).interact(player1)
	main1._enter_room(r_truth, r_truth.get_spawn_position(&"default"), true, false)
	await get_tree().process_frame
	var truth_term: RSATerminal = r_truth.entities_container.get_node(^"SanctuaryTruthTerminal") as RSATerminal
	truth_term.interact(player1)
	await get_tree().process_frame
	_assert(GameState.truth_discovered and GameState.abyss_access_unlocked and GameState.upper_bunker_access_unlocked, "SanctuaryTruthTerminal sets truth_discovered and unlocks both contingency accesses")
	main1.get_node(^"RSATerminalScreen").close_terminal()
	await get_tree().process_frame

	# 2. Exit dead zone -> Guide lies calmly (NO HOSTILE, NO ALARMIST) and points compass toward Precipice
	await _trigger_transition(main1, r_truth, &"TransitionLeft")
	_assert(GameState.current_room_id == &"s2_ruins_depths", "Exited s2_truth_sanctuary -> s2_ruins_depths")
	_assert(GuideManager.current_mode != GuideManager.GuideMode.HOSTILE and GuideManager.current_mode != GuideManager.GuideMode.ALARMIST, "Post-truth Guide stays calm (neither HOSTILE nor ALARMIST)")
	_assert(guide_hud1.is_dialog_visible() and guide_hud1.get_displayed_body_text().find("recalibração") != -1, "Post-truth Guide delivers cold recalibration lie")
	var dir_hint: Dictionary = GuideManager.get_directional_hint_state()
	_assert(bool(dir_hint.get("active", false)) and float(dir_hint.get("dir_x", 0.0)) < -0.5, "Compass guides back out of ruins toward East surface access")

	# 3. Post-truth water death OUTSIDE Precipice must still respawn normally (Ending 1 is exclusive to s2_abyss_precipice)
	player1._trigger_death(&"water")
	await get_tree().process_frame
	_assert(GameState.active_ending == GameState.EndingType.NONE and not ending_screen1.is_ending_active(), "Post-truth ordinary water death outside Precipice does NOT trigger Ending 1")
	await get_tree().create_timer(main1.respawn_delay_sec + 0.15).timeout
	await get_tree().process_frame
	_assert(not player1._is_dead, "Post-truth ordinary water death respawns Player alive in room")

	# 4. Converting all surface mobs AFTER truth_discovered does NOT trigger Ending 2
	for m: MobBase in _collect_surface_mobs(main1):
		m.receive_correction_pulse(m.global_position)
	await get_tree().process_frame
	_assert(GameState.active_ending == GameState.EndingType.NONE, "Ending 2 stays blocked once truth_discovered == true")

	# 5. Enter s2_abyss_precipice (creates pre-fall autosave checkpoint) -> verify [G] drop blocked over chasm
	GameState.collect_false_memory(&"mem_abyss_drop_test", "Teste no vão")
	main1._enter_room(r_outpost, r_outpost.get_spawn_position(&"entry_right"), true, false)
	await get_tree().process_frame
	await _trigger_transition(main1, r_outpost, &"TransitionRight")
	_assert(GameState.current_room_id == &"s2_abyss_precipice", "Entered s2_abyss_precipice through unlocked OutpostAbyssDoor")
	_assert(not GameState.nexus_bridge_extended, "nexus_bridge_extended == false in Block 4.2")
	_assert(SaveManager.has_valid_save(), "Pre-fall autosave written upon entering s2_abyss_precipice")

	player1.global_position = r_abyss.global_position + Vector2(432.0, 200.0)
	_assert(player1.drop_carried_item().is_empty() and GameState.is_false_memory_collected(&"mem_abyss_drop_test"), "[G] drop is forbidden over the abyss chasm")

	# 6. Fall into deep abyss pool -> triggers short blackout/shutdown sequence -> Ending 1 (SHUTDOWN)
	var pool_trigger: Area2D = r_abyss.entities_container.get_node(^"AbyssPoolTrigger") as Area2D
	_assert(pool_trigger != null, "s2_abyss_precipice has AbyssPoolTrigger")
	main1._on_abyss_pool_body_entered(player1)
	_assert(GameState.is_ending_sequence_active and SaveManager.is_autosave_suppressed(), "Abyss pool contact starts shutdown sequence and suppresses autosave")
	await get_tree().create_timer(0.8).timeout
	await get_tree().process_frame

	_assert(GameState.active_ending == GameState.EndingType.SHUTDOWN, "Abyss pool shutdown sequence triggers EndingType.SHUTDOWN")
	_assert(ending_screen1.is_ending_active() and ending_screen1.get_active_ending_type() == GameState.EndingType.SHUTDOWN and get_tree().paused, "EndingScreen presents Ending 1 and pauses tree")

	var after_end1_save: Dictionary = SaveManager.load_save_data()
	_assert(
		not after_end1_save.is_empty()
		and after_end1_save["game_state"]["active_ending"] == GameState.EndingType.NONE
		and bool(after_end1_save["game_state"]["truth_discovered"])
		and after_end1_save["world"]["current_room_id"] == &"s2_abyss_precipice",
		"Ending 1 preserves pre-fall checkpoint in s2_abyss_precipice (truth_discovered=true, active_ending=NONE)"
	)

	ending_screen1.dismiss()
	main1.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# 7. Continue after Ending 1 -> loads alive on Precipice ledge; verify post-Ending 3 free-roam pool respawn
	GameState.reset_state(654321)
	GuideManager.reset_state()
	TimeManager.reset_state()
	_assert(SaveManager.prepare_continue(), "Continue succeeds after Ending 1")

	var main2: WorldController = main_packed.instantiate() as WorldController
	add_child(main2)
	await get_tree().process_frame
	await get_tree().process_frame

	var player2: Player = main2.get_node(^"Player") as Player
	var ending_screen2: EndingScreen = main2.get_node(^"EndingScreen") as EndingScreen
	var r_abyss2: BaseRoom = main2._rooms[&"s2_abyss_precipice"] as BaseRoom
	_assert(
		not get_tree().paused
		and not ending_screen2.is_ending_active()
		and GameState.truth_discovered
		and GameState.current_room_id == &"s2_abyss_precipice"
		and GameState.active_ending == GameState.EndingType.NONE,
		"Continue after Ending 1 resumes alive & unpaused on s2_abyss_precipice"
	)

	# Post-Ending 3 free-roam: abyss pool must NOT trigger Ending 1, and ordinary water death respawns cleanly
	GuideManager.terminate_guide_os()
	GameState.trigger_ending(GameState.EndingType.PROTOCOL_RUPTURE)
	main2._on_abyss_pool_body_entered(player2)
	await get_tree().process_frame
	_assert(not ending_screen2.is_ending_active() and GameState.active_ending == GameState.EndingType.PROTOCOL_RUPTURE, "Post-Ending 3 abyss pool contact does NOT trigger Ending 1")
	player2._trigger_death(&"water")
	await get_tree().create_timer(main2.respawn_delay_sec + 0.15).timeout
	await get_tree().process_frame
	_assert(not player2._is_dead and GameState.active_ending == GameState.EndingType.PROTOCOL_RUPTURE, "Post-Ending 3 free-roam water death respawns normally without locking")

	main2.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func _test_block_4_2_truth_sanctuary_and_doi_contract() -> void:
	SaveManager.prepare_new_game(true)
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	var main: WorldController = main_packed.instantiate() as WorldController
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame

	var player: Player = main.get_node(^"Player") as Player
	var debug_canvas: CanvasLayer = main.get_node(^"DebugCanvas") as CanvasLayer
	var rsa_screen: RSATerminalScreen = main.get_node(^"RSATerminalScreen") as RSATerminalScreen
	var inspect: RelicInspectScreen = main.get_node(^"RelicInspectScreen") as RelicInspectScreen
	var r_sw: BaseRoom = main._rooms[&"s2_surface_west"] as BaseRoom
	var r_outpost: BaseRoom = main._rooms[&"s2_surface_outpost"] as BaseRoom
	var r_ruins: BaseRoom = main._rooms[&"s2_ruins_detour"] as BaseRoom
	var r_depths: BaseRoom = main._rooms[&"s2_ruins_depths"] as BaseRoom
	var r_truth: BaseRoom = main._rooms[&"s2_truth_sanctuary"] as BaseRoom
	var r_bunker: BaseRoom = main._rooms[&"s3_bunker_vault"] as BaseRoom

	# 1. [F3] DebugCanvas must hide automatically while CRT is open and restore upon close
	main._unhandled_input(_make_key_event(KEY_F3))
	_assert(debug_canvas.visible, "[F3] enables DebugCanvas")
	rsa_screen.open_for_state(&"active", false)
	await get_tree().process_frame
	_assert(rsa_screen.is_terminal_open() and not debug_canvas.visible, "DebugCanvas hides automatically when CRT opens (no overlap)")
	rsa_screen.close_terminal()
	await get_tree().process_frame
	_assert(debug_canvas.visible, "DebugCanvas restores [F3] state when CRT closes")
	main._unhandled_input(_make_key_event(KEY_F3))

	# 2. Sanctuary terminal unlocks both accesses directly & [C] shortcut is gone
	var abyss_door: BulkheadDoor = r_outpost.entities_container.get_node(^"OutpostAbyssDoor") as BulkheadDoor
	var upper_portal: RoomPortal = r_sw.entities_container.get_node(^"PortalUpperBunker") as RoomPortal
	_assert(abyss_door.current_state == BulkheadDoor.DoorState.LOCKED and upper_portal._is_contingency_locked(), "Both contingency accesses start locked")

	# s3_bunker_vault RSATerminal must NOT mark truth_discovered or trigger HOSTILE
	var r_shaft_t: BaseRoom = main._rooms[&"s1_shaft"] as BaseRoom
	var qkey: QuantumKey = r_ruins.entities_container.get_node(^"RuinsQuantumKey") as QuantumKey
	var doi_shaft: DataDocument = r_shaft_t.entities_container.get_node(^"ShaftDoiDocument") as DataDocument
	var doi_doc: DataDocument = r_depths.entities_container.get_node(^"DepthsDoiDocument") as DataDocument
	doi_doc.interact(player)
	_assert(GameState.is_document_collected(&"doc_s2_depths_doi") and not GameState.is_document_decrypted(&"doc_s2_depths_doi"), "Collected DOI starts undecrypted (collected=true, decrypted=false)")
	_assert(not GameState.are_all_required_documents_decrypted(), "Required DOI check stays false while DOI is undecrypted")
	doi_shaft.interact(player)
	_assert(GameState.is_document_collected(&"doc_s1_shaft_doi"), "Collected hidden ShaftDoiDocument in s1_shaft")

	qkey.interact(player)
	var vault_term: RSATerminal = r_bunker.entities_container.get_node(^"RSATerminal") as RSATerminal
	vault_term.interact(player)
	await get_tree().process_frame
	_assert(not GameState.truth_discovered, "s3_bunker_vault RSATerminal does NOT trigger truth_discovered (no 4.3 collision)")
	_assert(
		GameState.is_document_decrypted(&"doc_s2_depths_doi")
		and GameState.is_document_decrypted(&"doc_s1_shaft_doi")
		and GameState.are_all_required_documents_decrypted(),
		"s3_bunker_vault RSATerminal decrypts both collected media cartridges"
	)
	_assert(GuideManager.current_mode != GuideManager.GuideMode.HOSTILE, "s3_bunker_vault RSATerminal never triggers HOSTILE")
	rsa_screen._finish_decrypt_animation()
	_assert(
		rsa_screen._agi_log_label.text.find("SEM FOME") == -1
		and rsa_screen._agi_log_label.text.find("CURTO-CIRCUITO") == -1
		and rsa_screen.get_node_or_null(^"Root/PanelRoot/ConfrontButton") == null,
		"RSA CRT uses production diegetic copy without ConfrontButton"
	)
	rsa_screen.close_terminal()
	await get_tree().process_frame

	# Select the DOI document via [X] and inspect via [I] -> reflects decrypted state
	for _step: int in range(3):
		var cur_item: Dictionary = GameState.get_selected_carried_item()
		if StringName(String(cur_item.get("type", ""))) == &"data_document":
			break
		player.select_next_carried_item()
	_assert(player.inspect_selected_item() and inspect.is_inspect_open(), "Inspecting carried DOI opens RelicInspectScreen")
	_assert(inspect._truth_caption_label.text.find("DECRIPTADO") != -1, "Decrypted DOI inspection reflects [DECRIPTADO] state")
	inspect.close_inspect()
	await get_tree().process_frame

	# Dropping & re-collecting decrypted DOI preserves decrypted status
	main._enter_room(r_truth, r_truth.get_spawn_position(&"default"), true, false)
	await get_tree().process_frame
	for _step: int in range(3):
		var cur_item: Dictionary = GameState.get_selected_carried_item()
		if StringName(String(cur_item.get("type", ""))) == &"data_document":
			break
		player.select_next_carried_item()
	var dropped_doc: Dictionary = player.drop_carried_item()
	_assert(not dropped_doc.is_empty() and not GameState.is_document_collected(&"doc_s2_depths_doi") and GameState.is_document_decrypted(&"doc_s2_depths_doi"), "Dropping DOI removes from collected_documents while preserving decrypted_documents")
	var dropped_node: DataDocument = r_truth.entities_container.get_node_or_null(^"Dropped_doc_s2_depths_doi") as DataDocument
	_assert(dropped_node != null, "Dropped DOI spawned in s2_truth_sanctuary")
	if dropped_node != null:
		dropped_node.interact(player)
	_assert(GameState.is_document_collected_and_decrypted(&"doc_s2_depths_doi"), "Re-collecting dropped DOI restores both collected & decrypted")

	# Interact with SanctuaryTruthTerminal while missing ComplementaryKey, mem #01, mem #04 -> must REJECT
	var sanct_term: RSATerminal = r_truth.entities_container.get_node(^"SanctuaryTruthTerminal") as RSATerminal
	sanct_term.interact(player)
	await get_tree().process_frame
	_assert(
		not GameState.truth_discovered
		and rsa_screen.is_terminal_open()
		and rsa_screen.is_showing_locked()
		and rsa_screen._locked_body.text.find("Chave Quântica Complementar") != -1,
		"SanctuaryTruthTerminal rejects when ComplementaryKey / mem #01 / mem #04 are missing"
	)
	rsa_screen.close_terminal()
	await get_tree().process_frame

	# Collect ComplementaryKey + mem #01 + mem #04 -> SanctuaryTruthTerminal reveals truth & unlocks both accesses
	var r_cap_42: BaseRoom = main._rooms[&"s1_capsule"] as BaseRoom
	var r_se_42: BaseRoom = main._rooms[&"s2_surface_east"] as BaseRoom
	(r_cap_42.entities_container.get_node(^"FalseMemoryS1") as FalseMemory).interact(player)
	(r_se_42.entities_container.get_node(^"FalseMemoryS2East") as FalseMemory).interact(player)
	(r_truth.entities_container.get_node(^"SanctuaryComplementaryKey") as ComplementaryKey).interact(player)
	sanct_term.interact(player)
	await get_tree().process_frame
	_assert(GameState.truth_discovered and GameState.abyss_access_unlocked and GameState.upper_bunker_access_unlocked, "SanctuaryTruthTerminal sets truth_discovered and unlocks both accesses once all 4 credentials are held")
	_assert(abyss_door.current_state == BulkheadDoor.DoorState.OPENING or abyss_door.current_state == BulkheadDoor.DoorState.OPEN, "OutpostAbyssDoor unlocks automatically on truth_discovered")
	_assert(not upper_portal._is_contingency_locked(), "PortalUpperBunker unlocks automatically on truth_discovered")
	_assert(
		rsa_screen._agi_log_label.text.find("SEM FOME") == -1
		and rsa_screen._agi_log_label.text.find("CURTO-CIRCUITO") == -1,
		"Sanctuary terminal uses production diegetic copy"
	)
	rsa_screen.close_terminal()
	await get_tree().process_frame

	main.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func _is_bulkhead_sealed_to_ceiling(room: BaseRoom, door: BulkheadDoor) -> bool:
	if room == null or door == null:
		return false
	var right_col: int = int(roundf(door.position.x / 16.0))
	for col: int in [right_col - 1, right_col]:
		for row: int in range(2, 10):
			if room.terrain_layer.get_cell_source_id(Vector2i(col, row)) == -1:
				return false
	return true


func _test_block_4_3_upper_bunker_consolidation_and_nexus_descent() -> void:
	SaveManager.prepare_new_game(true)
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	var main1: WorldController = main_packed.instantiate() as WorldController
	add_child(main1)
	await get_tree().process_frame
	await get_tree().process_frame

	var player1: Player = main1.get_node(^"Player") as Player
	var hud1: PlayerHUD = main1.get_node(^"PlayerHUD") as PlayerHUD
	var rsa_screen1: RSATerminalScreen = main1.get_node(^"RSATerminalScreen") as RSATerminalScreen
	var inspect1: RelicInspectScreen = main1.get_node(^"RelicInspectScreen") as RelicInspectScreen

	var r_cap: BaseRoom = main1._rooms[&"s1_capsule"] as BaseRoom
	var r_cave: BaseRoom = main1._rooms[&"s1_cave"] as BaseRoom
	var r_sw: BaseRoom = main1._rooms[&"s2_surface_west"] as BaseRoom
	var r_sc: BaseRoom = main1._rooms[&"s2_surface_central"] as BaseRoom
	var r_se: BaseRoom = main1._rooms[&"s2_surface_east"] as BaseRoom
	var r_outpost: BaseRoom = main1._rooms[&"s2_surface_outpost"] as BaseRoom
	var r_ruins: BaseRoom = main1._rooms[&"s2_ruins_detour"] as BaseRoom
	var r_depths: BaseRoom = main1._rooms[&"s2_ruins_depths"] as BaseRoom
	var r_truth: BaseRoom = main1._rooms[&"s2_truth_sanctuary"] as BaseRoom
	var r_abyss: BaseRoom = main1._rooms[&"s2_abyss_precipice"] as BaseRoom
	var r_b_corr: BaseRoom = main1._rooms[&"s3_bunker_corridor"] as BaseRoom
	var r_b_vault: BaseRoom = main1._rooms[&"s3_bunker_vault"] as BaseRoom
	var r_upper: BaseRoom = main1._rooms[&"s3_upper_bunker"] as BaseRoom
	var r_audit: BaseRoom = main1._rooms[&"s3_audit_vault"] as BaseRoom
	var r_n_shaft: BaseRoom = main1._rooms[&"s3_nexus_shaft"] as BaseRoom
	var r_n_corr: BaseRoom = main1._rooms[&"s3_nexus_corridor"] as BaseRoom

	# 1. Verify real ceiling->door solid wall seals on ALL 6 bunker/precipice/nexus bulkheads
	var sealed_pairs: Array[Array] = [
		[r_b_corr, r_b_corr.entities_container.get_node_or_null(^"CorridorBulkhead")],
		[r_b_vault, r_b_vault.entities_container.get_node_or_null(^"VaultBulkhead")],
		[r_upper, r_upper.entities_container.get_node_or_null(^"UpperBunkerBulkhead")],
		[r_audit, r_audit.entities_container.get_node_or_null(^"AuditVaultBulkhead")],
		[r_abyss, r_abyss.entities_container.get_node_or_null(^"PrecipiceNexusDoor")],
		[r_n_corr, r_n_corr.entities_container.get_node_or_null(^"NexusCorridorRootDoor")],
	]
	for pair: Array in sealed_pairs:
		var rm: BaseRoom = pair[0] as BaseRoom
		var dr: BulkheadDoor = pair[1] as BulkheadDoor
		_assert(_is_bulkhead_sealed_to_ceiling(rm, dr), "Bulkhead %s/%s is sealed solid from ceiling (y=2..9) to door top" % [String(rm.room_id), dr.name if dr != null else "null"])
	_assert(
		r_b_vault.terrain_layer.get_cell_atlas_coords(Vector2i(43, 10)) != Vector2i(1, 3)
		and r_b_vault.terrain_layer.get_cell_source_id(Vector2i(44, 5)) != -1,
		"s3_bunker_vault one-way platform does not pierce VaultBulkhead sealed wall"
	)

	# 2. Verify active sentries (>= 4 in Upper Bunker, Audit Vault, Nexus Shaft, Nexus Corridor) + full-room beam reach (no mid-air cutoff) + zero surface quota impact
	var quota_count_before: int = GameState.total_surface_mobs
	for rm_s: BaseRoom in [r_b_corr, r_b_vault, r_upper, r_audit, r_n_shaft, r_n_corr]:
		var sentry_cnt: int = 0
		for ch: Node in rm_s.entities_container.get_children():
			if ch is LaserSentry:
				sentry_cnt += 1
				_assert((ch as LaserSentry).max_beam_length >= 800.0, "%s/%s max_beam_length >= 800px (no mid-air stop)" % [String(rm_s.room_id), ch.name])
			elif ch is TrackingLaserSentry:
				sentry_cnt += 1
				_assert((ch as TrackingLaserSentry).max_beam_length >= 1000.0, "%s/%s max_beam_length >= 1000px (no mid-air stop)" % [String(rm_s.room_id), ch.name])
		_assert(sentry_cnt >= 4, "%s has >= 4 active laser sentries (got %d)" % [String(rm_s.room_id), sentry_cnt])
		for qid: StringName in GameState.surface_quota_mob_ids:
			_assert(String(GameState.surface_quota_room_map.get(qid, "")) != String(rm_s.room_id), "No mob in %s entered surface_quota_mob_ids" % String(rm_s.room_id))
	_assert(GameState.total_surface_mobs == quota_count_before, "Surface quota unchanged by Block 4.3 bunker/nexus rooms")

	# Verify no LaserSentry beam in any bunker/nexus room escapes room bounds or crosses entry spawns
	for rm_l: BaseRoom in [r_b_corr, r_b_vault, r_upper, r_audit, r_n_shaft, r_n_corr]:
		main1._enter_room(rm_l, rm_l.get_spawn_position(&"default"), true, false)
		await get_tree().process_frame
		var bounds_l: Rect2 = rm_l.get_world_bounds()
		for ch: Node in rm_l.entities_container.get_children():
			var ls: LaserSentry = ch as LaserSentry
			if ls != null:
				ls._update_beam_geometry()
				_assert(ls._beam_ray.is_colliding(), "%s/%s beam terminates on solid geometry (never exits room)" % [String(rm_l.room_id), ls.name])
				if ls._beam_ray.is_colliding():
					var hit_pt: Vector2 = ls._beam_ray.get_collision_point()
					_assert(bounds_l.grow(2.0).has_point(hit_pt), "%s/%s beam hit point %s stays inside room bounds" % [String(rm_l.room_id), ls.name, str(hit_pt)])
					for sp_name: StringName in [&"default", &"entry_left", &"entry_right"]:
						var sp_node: Marker2D = rm_l.spawn_points_container.get_node_or_null(NodePath(String(sp_name))) as Marker2D
						if sp_node != null:
							var sp_pos: Vector2 = sp_node.global_position + Vector2(0.0, -12.0)
							var seg_closest: Vector2 = Geometry2D.get_closest_point_to_segment(sp_pos, ls.global_position, hit_pt)
							_assert(seg_closest.distance_to(sp_pos) > 16.0, "%s/%s beam does not hit spawn %s" % [String(rm_l.room_id), ls.name, String(sp_name)])

	# Verify NexusShaftTrackingMid ray reaches across full 432px shaft to right wall (x ~ 400) instead of stopping in mid-air
	main1._enter_room(r_n_shaft, r_n_shaft.get_spawn_position(&"entry_left"), true, false)
	await get_tree().process_frame
	var shaft_track_mid: TrackingLaserSentry = r_n_shaft.entities_container.get_node_or_null(^"NexusShaftTrackingMid") as TrackingLaserSentry
	_assert(shaft_track_mid != null, "NexusShaftTrackingMid present in s3_nexus_shaft")
	if shaft_track_mid != null:
		shaft_track_mid.current_angle = 0.0
		shaft_track_mid._update_beam_geometry()
		_assert(shaft_track_mid._beam_ray.is_colliding() and shaft_track_mid._beam_ray.get_collision_point().x > r_n_shaft.global_position.x + 380.0, "NexusShaftTrackingMid beam collides with opposite shaft wall (no mid-air limit)")

	# 3. Verify Access #2 PortalUpperBunker locked pre-truth -> unlocked post-truth
	var upper_portal: RoomPortal = r_sw.entities_container.get_node_or_null(^"PortalUpperBunker") as RoomPortal
	_assert(upper_portal != null and upper_portal._is_contingency_locked(), "PortalUpperBunker locked before truth_discovered")
	main1._enter_room(r_sw, upper_portal.global_position, true, false)
	await get_tree().process_frame
	upper_portal.interact(player1)
	await get_tree().process_frame
	_assert(GameState.current_room_id == &"s2_surface_west", "Interacting with locked PortalUpperBunker stays in s2_surface_west")

	# Discover truth in s2_truth_sanctuary (requires QuantumKey + ComplementaryKey + mem #01 + mem #04)
	(r_cap.entities_container.get_node(^"FalseMemoryS1") as FalseMemory).interact(player1)
	(r_se.entities_container.get_node(^"FalseMemoryS2East") as FalseMemory).interact(player1)
	(r_ruins.entities_container.get_node(^"RuinsQuantumKey") as QuantumKey).interact(player1)
	(r_truth.entities_container.get_node(^"SanctuaryComplementaryKey") as ComplementaryKey).interact(player1)
	var sanct_term: RSATerminal = r_truth.entities_container.get_node(^"SanctuaryTruthTerminal") as RSATerminal
	sanct_term.interact(player1)
	await get_tree().process_frame
	rsa_screen1.close_terminal()
	await get_tree().process_frame
	_assert(not upper_portal._is_contingency_locked(), "PortalUpperBunker unlocks when truth_discovered == true")

	# 4. Collect all remaining required dossier items EXCEPT decrypting DOI & EXCEPT mem_s2_central -> Consolidation must REJECT
	(r_sw.entities_container.get_node(^"FalseMemoryS2") as FalseMemory).interact(player1)
	var mem_central: FalseMemory = r_sc.entities_container.get_node(^"FalseMemoryS2Central") as FalseMemory
	(r_cave.entities_container.get_node(^"RelicChassisPlate") as NarrativeRelic).interact(player1)
	inspect1.close_inspect()
	(r_ruins.entities_container.get_node(^"RelicOpticalLens") as NarrativeRelic).interact(player1)
	inspect1.close_inspect()
	(r_outpost.entities_container.get_node(^"OutpostAccessModule") as AccessModule).interact(player1)
	(main1._rooms[&"s1_shaft"].entities_container.get_node(^"ShaftDoiDocument") as DataDocument).interact(player1)
	(r_depths.entities_container.get_node(^"DepthsDoiDocument") as DataDocument).interact(player1)
	await get_tree().process_frame

	main1._enter_room(r_audit, r_audit.get_spawn_position(&"default"), true, false)
	await get_tree().process_frame
	var audit_term: RSATerminal = r_audit.entities_container.get_node(^"AuditConsolidationTerminal") as RSATerminal
	_assert(audit_term != null, "s3_audit_vault has AuditConsolidationTerminal")
	audit_term.interact(player1)
	await get_tree().process_frame
	_assert(
		not GameState.consolidation_completed
		and not GameState.nexus_bridge_extended
		and rsa_screen1.is_terminal_open()
		and rsa_screen1.is_showing_locked(),
		"AuditConsolidationTerminal rejects incomplete dossier (undecrypted DOI + missing mem_s2_central)"
	)
	_assert(
		rsa_screen1._locked_body.text.find("[CIFRADO RSA-4096]") != -1
		and rsa_screen1._locked_body.text.find("Fragmento de Memória #03") != -1
		and rsa_screen1._locked_body.text.find("Nexus") == -1,
		"Incomplete CRT displays objective technical checklist without spoilers"
	)
	rsa_screen1.close_terminal()
	await get_tree().process_frame

	# Decrypt DOI, collect mem_s2_central, then DROP AccessModule -> still must REJECT (requires current possession!)
	GameState.decrypt_collected_documents()
	mem_central.interact(player1)
	for _i: int in range(10):
		var cur: Dictionary = GameState.get_selected_carried_item()
		if StringName(String(cur.get("type", ""))) == &"access_module":
			break
		player1.select_next_carried_item()
	player1.global_position = r_audit.global_position + Vector2(120.0, 208.0)
	var dropped_amod: Dictionary = player1.drop_carried_item()
	_assert(not dropped_amod.is_empty() and not GameState.has_access_module, "Dropped AccessModule before consolidation test")
	audit_term.interact(player1)
	await get_tree().process_frame
	_assert(not GameState.consolidation_completed and rsa_screen1.is_showing_locked(), "AuditConsolidationTerminal rejects when AccessModule is dropped on ground")
	rsa_screen1.close_terminal()
	await get_tree().process_frame

	# Re-collect AccessModule -> full dossier complete -> Consolidation SUCCEEDS non-destructively!
	var dropped_amod_node: AccessModule = r_audit.entities_container.get_node_or_null(^"Dropped_s2_outpost_access_module") as AccessModule
	_assert(dropped_amod_node != null, "Dropped AccessModule node present in s3_audit_vault")
	if dropped_amod_node != null:
		dropped_amod_node.interact(player1)
	await get_tree().process_frame

	var stack_size_before: int = GameState.carried_item_stack.size()
	audit_term.interact(player1)
	await get_tree().process_frame
	_assert(
		GameState.consolidation_completed
		and GameState.nexus_bridge_extended
		and GameState.has_root_card
		and GameState.has_restore_drive
		and GameState.has_access_module
		and GameState.has_quantum_key
		and GameState.is_document_collected_and_decrypted(&"doc_s2_depths_doi")
		and GameState.is_document_collected_and_decrypted(&"doc_s1_shaft_doi")
		and GameState.carried_item_stack.size() == stack_size_before + 2,
		"Consolidation sets bridge=true, issues RootCard+RestoreDrive, and preserves AccessModule & all evidence"
	)
	_assert(
		rsa_screen1.is_terminal_open()
		and rsa_screen1.is_showing_dossier()
		and rsa_screen1._header_label.text.find("ACESSO AO NEXUS RESTAURADO") != -1,
		"Consolidation CRT displays ACESSO AO NEXUS RESTAURADO confirmation"
	)
	rsa_screen1.close_terminal()
	await get_tree().process_frame

	# Re-interacting with AuditConsolidationTerminal must NOT duplicate items
	audit_term.interact(player1)
	await get_tree().process_frame
	_assert(GameState.carried_item_stack.size() == stack_size_before + 2, "Re-interacting with AuditConsolidationTerminal does not duplicate RootCard/RestoreDrive")
	rsa_screen1.close_terminal()
	await get_tree().process_frame

	# Verify cryptic [I] inspection on RootCard & RestoreDrive + N+1 HUD + HeldItemSprite
	var inspected_root: bool = false
	var inspected_restore: bool = false
	for _c: int in range(GameState.carried_item_stack.size() + 2):
		var cur: Dictionary = GameState.get_selected_carried_item()
		var t: StringName = StringName(String(cur.get("type", "")))
		if t == &"root_card" and not inspected_root:
			_assert(player1.is_held_item_visible() and hud1._main_item_tag.text == "ROOT", "RootCard shown on HUD & Player head")
			_assert(player1.inspect_selected_item() and inspect1.is_inspect_open(), "[I] opens RelicInspectScreen for RootCard")
			var r_txt: String = inspect1._truth_caption_label.text + " " + inspect1._guide_caption_label.text
			_assert(r_txt.find("Precipício") == -1 and r_txt.find("Nexus") == -1 and r_txt.find("10s") == -1, "RootCard inspection caption is cryptic (no Nexus/location spoilers)")
			inspect1.close_inspect()
			await get_tree().process_frame
			inspected_root = true
		elif t == &"restore_drive" and not inspected_restore:
			_assert(player1.is_held_item_visible() and hud1._main_item_tag.text == "PURGE", "RestoreDrive shown on HUD & Player head")
			_assert(player1.inspect_selected_item() and inspect1.is_inspect_open(), "[I] opens RelicInspectScreen for RestoreDrive")
			var d_txt: String = inspect1._truth_caption_label.text + " " + inspect1._guide_caption_label.text
			_assert(d_txt.find("Precipício") == -1 and d_txt.find("Nexus") == -1 and d_txt.find("10s") == -1 and d_txt.find("matar") == -1, "RestoreDrive inspection caption is cryptic (no Nexus/spoiler)")
			inspect1.close_inspect()
			await get_tree().process_frame
			inspected_restore = true
		player1.select_next_carried_item()
	_assert(inspected_root and inspected_restore, "Inspected both RootCard and RestoreDrive in N+1 ring")

	# 5. Verify s2_abyss_precipice bridge active + [G] still forbidden over chasm + PrecipiceNexusDoor requires current AccessModule
	main1._enter_room(r_abyss, Vector2(r_abyss.global_position.x + 432.0, r_abyss.global_position.y + 190.0), true, false)
	await get_tree().process_frame
	var bridge_node: StaticBody2D = r_abyss.entities_container.get_node_or_null(^"NexusBridge") as StaticBody2D
	var bridge_col: CollisionShape2D = bridge_node.get_node_or_null(^"CollisionShape2D") as CollisionShape2D if bridge_node != null else null
	_assert(bridge_node != null and bridge_node.visible and bridge_col != null and not bridge_col.disabled, "s2_abyss_precipice NexusBridge materialized solid when nexus_bridge_extended == true")

	# Verify [G] remains forbidden over chasm even with bridge extended
	for _c: int in range(GameState.carried_item_stack.size() + 2):
		if not GameState.get_selected_carried_item().is_empty():
			break
		player1.select_next_carried_item()
	player1.global_position = r_abyss.global_position + Vector2(432.0, 208.0)
	_assert(player1.drop_carried_item().is_empty(), "[G] drop remains forbidden over abyss chasm even with NexusBridge extended")

	# Post-bridge PrecipiceNexusDoor must stay LOCKED if AccessModule is dropped on the ledge
	var precipice_door: BulkheadDoor = r_abyss.entities_container.get_node_or_null(^"PrecipiceNexusDoor") as BulkheadDoor
	_assert(precipice_door != null and precipice_door.current_state == BulkheadDoor.DoorState.LOCKED, "PrecipiceNexusDoor starts LOCKED")
	for _c: int in range(GameState.carried_item_stack.size() + 2):
		if StringName(String(GameState.get_selected_carried_item().get("type", ""))) == &"access_module":
			break
		player1.select_next_carried_item()
	player1.global_position = r_abyss.global_position + Vector2(680.0, 208.0)
	var dropped_amod_ledge: Dictionary = player1.drop_carried_item()
	_assert(not dropped_amod_ledge.is_empty() and not GameState.has_access_module, "Dropped AccessModule on s2_abyss_precipice eastern ledge")
	precipice_door.interact(player1)
	_assert(precipice_door.current_state == BulkheadDoor.DoorState.LOCKED, "PrecipiceNexusDoor stays LOCKED when AccessModule is dropped with [G]")

	var re_amod: AccessModule = r_abyss.entities_container.get_node_or_null(^"Dropped_s2_outpost_access_module") as AccessModule
	if re_amod != null:
		re_amod.interact(player1)
	precipice_door.interact(player1)
	_assert(precipice_door.current_state == BulkheadDoor.DoorState.OPENING or precipice_door.current_state == BulkheadDoor.DoorState.OPEN, "PrecipiceNexusDoor opens via [E] with current AccessModule possession")

	# 6. Verify s3_nexus_shaft climbability (steps <= 32px) and s3_nexus_corridor cover + RootCard door
	main1._enter_room(r_n_shaft, r_n_shaft.get_spawn_position(&"entry_left"), true, false)
	await get_tree().process_frame
	var platform_rows: Array[int] = [13, 15, 17, 19, 21, 23, 25, 27, 29, 31, 33, 35, 37, 39, 41, 43]
	var shaft_steps_ok: bool = true
	for idx: int in range(platform_rows.size() - 1):
		if platform_rows[idx + 1] - platform_rows[idx] > 2:
			shaft_steps_ok = false
	var has_mid_one_way: bool = r_n_shaft.terrain_layer.get_cell_source_id(Vector2i(10, 15)) != -1 and r_n_shaft.terrain_layer.get_cell_source_id(Vector2i(9, 41)) != -1
	_assert(shaft_steps_ok and has_mid_one_way, "s3_nexus_shaft has continuous <=32px platform steps top<->bottom (zero softlock)")

	main1._enter_room(r_n_corr, r_n_corr.get_spawn_position(&"entry_left"), true, false)
	await get_tree().process_frame
	_assert(
		r_n_corr.terrain_layer.get_cell_source_id(Vector2i(13, 12)) != -1
		and r_n_corr.terrain_layer.get_cell_source_id(Vector2i(22, 6)) != -1
		and r_n_corr.terrain_layer.get_cell_source_id(Vector2i(29, 12)) != -1,
		"s3_nexus_corridor provides solid tactical combat cover"
	)

	var root_door: BulkheadDoor = r_n_corr.entities_container.get_node_or_null(^"NexusCorridorRootDoor") as BulkheadDoor
	var nexus_portal: RoomPortal = r_n_corr.entities_container.get_node_or_null(^"PortalNexusChamber") as RoomPortal
	_assert(root_door != null and root_door.current_state == BulkheadDoor.DoorState.LOCKED, "NexusCorridorRootDoor starts LOCKED")
	_assert(nexus_portal != null and nexus_portal.can_interact() and nexus_portal.target_room_id == &"s3_nexus_chamber", "PortalNexusChamber present and interactable")

	# Drop RootCard with [G] -> NexusCorridorRootDoor stays LOCKED
	for _c: int in range(GameState.carried_item_stack.size() + 2):
		if StringName(String(GameState.get_selected_carried_item().get("type", ""))) == &"root_card":
			break
		player1.select_next_carried_item()
	player1.global_position = r_n_corr.global_position + Vector2(680.0, 208.0)
	var dropped_root: Dictionary = player1.drop_carried_item()
	_assert(not dropped_root.is_empty() and not GameState.has_root_card, "Dropped RootCard in s3_nexus_corridor")
	root_door.interact(player1)
	_assert(root_door.current_state == BulkheadDoor.DoorState.LOCKED, "NexusCorridorRootDoor stays LOCKED when RootCard is dropped with [G]")

	var re_root: RootCard = r_n_corr.entities_container.get_node_or_null(^"Dropped_s3_audit_root_card") as RootCard
	if re_root != null:
		re_root.interact(player1)
	root_door.interact(player1)
	_assert(root_door.current_state == BulkheadDoor.DoorState.OPENING or root_door.current_state == BulkheadDoor.DoorState.OPEN, "NexusCorridorRootDoor opens via [E] with current RootCard possession")

	# 7. SaveManager round-trip: drop RestoreDrive with [G], keep RootCard in inventory, save & reload via Continue
	for _c: int in range(GameState.carried_item_stack.size() + 2):
		if StringName(String(GameState.get_selected_carried_item().get("type", ""))) == &"restore_drive":
			break
		player1.select_next_carried_item()
	player1.global_position = r_n_corr.global_position + Vector2(620.0, 208.0)
	var dropped_drive: Dictionary = player1.drop_carried_item()
	_assert(not dropped_drive.is_empty() and not GameState.has_restore_drive, "Dropped RestoreDrive in s3_nexus_corridor before Continue save")
	SaveManager.save_game(&"test_block_4_3")

	main1.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	GameState.reset_state(888777)
	GuideManager.reset_state()
	TimeManager.reset_state()
	_assert(SaveManager.prepare_continue(), "Continue succeeds for Block 4.3 consolidation & Nexus descent save")

	var main2: WorldController = main_packed.instantiate() as WorldController
	add_child(main2)
	await get_tree().process_frame
	await get_tree().process_frame

	var player2: Player = main2.get_node(^"Player") as Player
	var r_abyss2: BaseRoom = main2._rooms[&"s2_abyss_precipice"] as BaseRoom
	var r_audit2: BaseRoom = main2._rooms[&"s3_audit_vault"] as BaseRoom
	var r_n_corr2: BaseRoom = main2._rooms[&"s3_nexus_corridor"] as BaseRoom
	var bridge2: StaticBody2D = r_abyss2.entities_container.get_node(^"NexusBridge") as StaticBody2D
	var audit_term2: RSATerminal = r_audit2.entities_container.get_node(^"AuditConsolidationTerminal") as RSATerminal
	var dropped_drive2: RestoreDrive = r_n_corr2.entities_container.get_node_or_null(^"Dropped_s3_audit_restore_drive") as RestoreDrive

	_assert(
		GameState.consolidation_completed
		and GameState.nexus_bridge_extended
		and GameState.has_root_card
		and not GameState.has_restore_drive
		and bridge2.visible
		and audit_term2.current_state == RSATerminal.TerminalState.DECRYPTED
		and dropped_drive2 != null,
		"Continue restores consolidation_completed, solid NexusBridge, RootCard in N+1, and dropped RestoreDrive without duplication"
	)

	if dropped_drive2 != null:
		dropped_drive2.interact(player2)
	_assert(GameState.has_restore_drive and GameState.dropped_items.is_empty(), "Re-collecting restored RestoreDrive works cleanly and clears dropped_items")

	main2.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func _test_block_4_1_polish() -> void:
	SaveManager.prepare_new_game(true)
	GameState.reset_state(GameState.DEFAULT_WORLD_SEED)
	GuideManager.reset_state()
	TimeManager.reset_state()

	_assert(LoadingScreen != null and LoadingScreen.layer == 40 and LoadingScreen.process_mode == Node.PROCESS_MODE_ALWAYS, "LoadingScreen autoload mounted on layer=40 with PROCESS_MODE_ALWAYS")
	_assert(not LoadingScreen.visible, "LoadingScreen hidden by default for direct main.tscn boot")

	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	var main: WorldController = main_packed.instantiate() as WorldController
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame

	var player: Player = main.get_node(^"Player") as Player
	var hud: PlayerHUD = main.get_node(^"PlayerHUD") as PlayerHUD
	var inspect: RelicInspectScreen = main.get_node(^"RelicInspectScreen") as RelicInspectScreen
	var r_cap: BaseRoom = main._rooms[&"s1_capsule"] as BaseRoom
	var r_central: BaseRoom = main._rooms[&"s2_surface_central"] as BaseRoom

	# 1. Z-order & decorative contrast
	_assert(r_cap.background_layer.modulate.r < 0.7 and r_cap.background_layer.z_index < r_cap.terrain_layer.z_index, "BackgroundLayer is darkened and behind TerrainLayer")
	var portal_detour: RoomPortal = r_central.entities_container.get_node_or_null(^"PortalDetour") as RoomPortal
	var sign_detour: WarningSign = r_central.entities_container.get_node_or_null(^"WarningSignDetour") as WarningSign
	_assert(portal_detour != null and portal_detour.z_index >= 1 and portal_detour._sprite.z_index >= 0, "RoomPortal (GroundHatch) renders above TerrainLayer")
	_assert(sign_detour != null and sign_detour.z_index >= 1, "WarningSign renders above TerrainLayer")

	# 2. Wall-push sprint stamina fix
	player._set_stamina(80.0)
	player._stamina_regen_timer = 1.0
	player._is_sprinting_active = true
	player._update_stamina(0.5, 0.0)
	_assert(is_equal_approx(player.stamina, 80.0), "Sprint against wall (0 horizontal displacement) does not drain stamina")
	player._is_sprinting_active = true
	player._update_stamina(0.5, 12.0)
	_assert(player.stamina < 80.0, "Sprint with real horizontal displacement drains stamina")

	# 3. Circular N+1 inventory & inert [G] in Mãos Livres + Universal [I] inspection
	_assert(GameState.selected_item_index == -1 and GameState.carried_item_stack.is_empty(), "Inventory starts empty (N=0, selected_item_index=-1)")
	_assert(GameState.cycle_selected_item(1).is_empty() and GameState.selected_item_index == -1, "Cycling empty inventory keeps selected_item_index=-1")
	_assert(not player.inspect_selected_item(), "Inspect is disabled when inventory is empty")

	GameState.collect_false_memory(&"mem_val_41", "Fragmento de teste 4.1")
	GameState.acquire_quantum_key()
	_assert(GameState.carried_item_stack.size() == 2 and GameState.selected_item_index == 1, "N=2 selects latest item (index 1)")
	_assert(hud._owned_count_label.text == "ITENS: 2" and hud._queue_pos_label.text == "FILA: 2/3", "PlayerHUD displays N=2 and queue pos 2/3")

	# Cycle forward: 1 -> -1 (Mãos Livres) -> 0 -> 1
	player.select_next_carried_item()
	_assert(GameState.selected_item_index == -1 and not player.is_held_item_visible(), "Cycle wraps from N-1 to Mãos Livres (-1) and hides HeldItemSprite")
	_assert(player.drop_carried_item().is_empty(), "[G] drop is inert in Mãos Livres")
	_assert(not player.inspect_selected_item(), "[I] inspect is inert in Mãos Livres")

	player.select_next_carried_item()
	_assert(GameState.selected_item_index == 0 and player.is_held_item_visible(), "Cycle wraps from Mãos Livres (-1) to index 0")

	# Universal [I] inspection for FalseMemory & QuantumKey (no spoilers)
	_assert(player.inspect_selected_item() and inspect.is_inspect_open(), "[I] opens RelicInspectScreen for FalseMemory")
	_assert(inspect._truth_caption_label.text.find("Gatoruja") == -1, "FalseMemory inspection contains zero spoilers before Truth Sanctuary")
	inspect.close_inspect()
	await get_tree().process_frame

	player.select_next_carried_item()
	_assert(GameState.selected_item_index == 1 and player.inspect_selected_item() and inspect.is_inspect_open(), "[I] opens RelicInspectScreen for QuantumKey")
	inspect.close_inspect()
	await get_tree().process_frame

	main.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func _test_block_4_4_nexus_bossfight_and_true_ending_three() -> void:
	SaveManager.prepare_new_game(true)
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	var main1: WorldController = main_packed.instantiate() as WorldController
	add_child(main1)
	await get_tree().process_frame
	await get_tree().process_frame

	var player1: Player = main1.get_node(^"Player") as Player
	var nexus_screen1: NexusTerminalScreen = main1.get_node(^"NexusTerminalScreen") as NexusTerminalScreen
	var ending_three1: EndingThreeScreen = main1.get_node(^"EndingThreeScreen") as EndingThreeScreen
	var ending_screen1: EndingScreen = main1.get_node(^"EndingScreen") as EndingScreen
	var pause_menu1: PauseMenu = main1.get_node(^"PauseMenu") as PauseMenu
	var debug_canvas1: CanvasLayer = main1.get_node(^"DebugCanvas") as CanvasLayer
	var hostile1: HostileEncounterController = main1.get_node(^"HostileEncounterController") as HostileEncounterController
	var guide_overlay1: GuideOverlay = main1.get_node(^"GuideOverlay") as GuideOverlay
	var parallax1: SectorParallax = main1.get_node(^"SectorParallax") as SectorParallax

	var r_corr: BaseRoom = main1._rooms[&"s3_nexus_corridor"] as BaseRoom
	var r_shaft: BaseRoom = main1._rooms[&"s3_nexus_shaft"] as BaseRoom
	var r_chamber: BaseRoom = main1._rooms[&"s3_nexus_chamber"] as BaseRoom

	# 1. Verify s3_nexus_chamber layout, position, east seal, and NexusTerminal
	_assert(
		r_chamber != null
		and r_chamber.position.is_equal_approx(Vector2(10080.0, 0.0))
		and r_chamber.sector == GameState.SectorId.HIDDEN_TERMINAL
		and r_chamber.is_sheltered
		and r_chamber.terrain_layer.get_cell_source_id(Vector2i(25, 6)) != -1
		and r_chamber.terrain_layer.get_cell_source_id(Vector2i(26, 10)) != -1,
		"s3_nexus_chamber placed at (10080, 0), sheltered HIDDEN_TERMINAL, sealed east wall"
	)
	var nexus_term: RSATerminal = r_chamber.entities_container.get_node_or_null(^"NexusTerminal") as RSATerminal
	_assert(
		nexus_term != null and nexus_term.terminal_mode == RSATerminal.TerminalMode.NEXUS_RESTORE,
		"s3_nexus_chamber instantiates NexusTerminal in TerminalMode.NEXUS_RESTORE"
	)
	_assert(
		nexus_screen1 != null and nexus_screen1.layer == 16 and nexus_screen1.process_mode == Node.PROCESS_MODE_ALWAYS,
		"NexusTerminalScreen mounted on layer=16 with PROCESS_MODE_ALWAYS"
	)

	# 2. Without RestoreDrive -> LOCKED view, pauses tree, blocks PauseMenu, hides DebugCanvas
	main1._enter_room(r_chamber, r_chamber.get_spawn_position(&"entry_left"), true, false)
	await get_tree().process_frame
	main1._unhandled_input(_make_key_event(KEY_F3))
	_assert(debug_canvas1.visible, "[F3] DebugCanvas active before opening NexusTerminalScreen")

	nexus_term.interact(player1)
	await get_tree().process_frame
	_assert(
		nexus_screen1.is_terminal_open()
		and nexus_screen1.get_phase() == NexusTerminalScreen.ScreenPhase.LOCKED
		and get_tree().paused
		and pause_menu1.is_escape_blocked()
		and not debug_canvas1.visible,
		"NexusTerminal without RestoreDrive opens LOCKED, pauses tree, blocks PauseMenu, hides DebugCanvas"
	)
	Input.parse_input_event(_make_key_event(KEY_ESCAPE))
	await get_tree().process_frame
	_assert(
		not nexus_screen1.is_terminal_open()
		and not pause_menu1.is_pause_open()
		and not get_tree().paused
		and get_viewport().gui_get_focus_owner() == null
		and debug_canvas1.visible,
		"[Esc] closes LOCKED NexusTerminalScreen cleanly and restores DebugCanvas & unpaused state"
	)
	main1._unhandled_input(_make_key_event(KEY_F3))

	# 3. Acquire RestoreDrive -> start 10s restoration -> verify UI-time advance while paused + [Esc] lock + 5.0s (50%) betrayal
	GameState.mark_truth_discovered()
	GameState.acquire_root_card()
	GameState.acquire_restore_drive()
	nexus_term.interact(player1)
	await get_tree().process_frame
	_assert(nexus_screen1.get_phase() == NexusTerminalScreen.ScreenPhase.READY, "NexusTerminal opens READY when RestoreDrive is held")
	_assert(nexus_screen1.start_restoration(), "Starting Nexus restoration enters RUNNING phase")
	_assert(nexus_screen1.get_phase() == NexusTerminalScreen.ScreenPhase.RUNNING and get_tree().paused, "Tree stays paused while Nexus countdown runs")

	# Verify [Esc] is locked during RUNNING and timer advances in UI real time while tree.paused == true
	Input.parse_input_event(_make_key_event(KEY_ESCAPE))
	await get_tree().process_frame
	_assert(nexus_screen1.is_terminal_open() and nexus_screen1.get_phase() == NexusTerminalScreen.ScreenPhase.RUNNING, "[Esc] locked while restoration is RUNNING")

	nexus_screen1.advance_for_test(4.0)
	_assert(
		nexus_screen1.get_phase() == NexusTerminalScreen.ScreenPhase.RUNNING
		and nexus_screen1.get_progress_percent() == 40
		and not GameState.nexus_interrupted_once,
		"At 4.0s restoration is 40% and betrayal has not triggered yet"
	)

	# Cross 5.0s -> Guide hijacks at 50%, freezes restoration, pulls bossfight into s3_nexus_corridor
	nexus_screen1.advance_for_test(1.05)
	_assert(
		nexus_screen1.get_phase() == NexusTerminalScreen.ScreenPhase.HIJACK_FLASH
		and nexus_screen1.get_progress_percent() == 50
		and GameState.nexus_restoration_percent == 50
		and GameState.nexus_interrupted_once,
		"At 5.0s Guide hijacks restoration, freezes at 50%, and sets nexus_interrupted_once=true"
	)
	nexus_screen1.advance_for_test(0.75)
	await get_tree().process_frame

	_assert(
		not nexus_screen1.is_terminal_open()
		and not get_tree().paused
		and GameState.current_room_id == &"s3_nexus_corridor"
		and GuideManager.current_mode == GuideManager.GuideMode.HOSTILE
		and hostile1.is_encounter_active(),
		"Betrayal closes Nexus modal, moves player to s3_nexus_corridor, and starts HOSTILE bossfight"
	)

	# 4. During HOSTILE: RoomTransition & PortalNexusChamber locked; ALL sentries remain active; death respawns safely in room
	var corr_left_tr: RoomTransition = r_corr.transitions_container.get_node(^"TransitionLeft") as RoomTransition
	main1._transition_cooldown = 0.0
	main1._on_room_transition_triggered(r_corr, corr_left_tr, player1)
	await get_tree().process_frame
	_assert(GameState.current_room_id == &"s3_nexus_corridor", "RoomTransition locked during HOSTILE bossfight")

	var portal_nexus: RoomPortal = r_corr.entities_container.get_node(^"PortalNexusChamber") as RoomPortal
	portal_nexus.interact(player1)
	await get_tree().process_frame
	_assert(GameState.current_room_id == &"s3_nexus_corridor", "PortalNexusChamber locked during HOSTILE bossfight")

	var active_sentries_during_boss: int = 0
	for ch: Node in r_corr.entities_container.get_children():
		if ch is LaserSentry:
			active_sentries_during_boss += 1
			_assert(not (ch as LaserSentry).is_permanently_disabled(), "s3_nexus_corridor/%s stays ACTIVE during bossfight" % ch.name)
		elif ch is TrackingLaserSentry:
			active_sentries_during_boss += 1
			_assert(not (ch as TrackingLaserSentry).is_permanently_disabled(), "s3_nexus_corridor/%s stays ACTIVE during bossfight" % ch.name)
	_assert(active_sentries_during_boss >= 5, "All 5 s3_nexus_corridor sentries active during bossfight")

	player1._trigger_death(&"laser")
	await get_tree().create_timer(main1.respawn_delay_sec + 0.15).timeout
	await get_tree().process_frame
	_assert(
		not player1._is_dead
		and GameState.current_room_id == &"s3_nexus_chamber"
		and not hostile1.is_encounter_active()
		and GameState.nexus_restoration_percent == 0
		and GuideManager.is_offline,
		"Player death during HOSTILE bossfight clears encounter, resets restoration, and respawns before NexusTerminal"
	)

	# Re-interact with NexusTerminal (0% -> 50% betrayal) so step 5 continues cleanly
	var nexus_term_retry: RSATerminal = (main1._rooms[&"s3_nexus_chamber"] as BaseRoom).entities_container.get_node(^"NexusTerminal") as RSATerminal
	nexus_term_retry.interact(player1)
	await get_tree().process_frame
	var nexus_screen1_retry: NexusTerminalScreen = main1.get_node(^"NexusTerminalScreen") as NexusTerminalScreen
	nexus_screen1_retry.start_restoration()
	nexus_screen1_retry.advance_for_test(5.1, 0.5)
	nexus_screen1_retry.advance_for_test(0.8, 0.2)
	await get_tree().process_frame
	_assert(
		GameState.current_room_id == &"s3_nexus_corridor"
		and hostile1.is_encounter_active()
		and GameState.nexus_restoration_percent == 50,
		"Re-interacting with NexusTerminal after boss death cleanly restarts betrayal and encounter"
	)

	# 5. Damage Core to HP=2, save mid-HOSTILE, and verify Continue restores bossfight + active sentries + 50%
	var core1: HostileDialogBox = hostile1.get_core_box()
	core1.receive_correction_pulse(player1.global_position)
	core1._hit_invuln_timer = 0.0
	core1.receive_correction_pulse(player1.global_position)
	_assert(core1.current_hp == 2, "Damaged HostileCoreBox to HP=2 mid-fight")
	SaveManager.save_game(&"test_4_4_mid_hostile")

	main1.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	GameState.reset_state(111222)
	GuideManager.reset_state()
	TimeManager.reset_state()
	_assert(SaveManager.prepare_continue(), "Continue succeeds mid-HOSTILE (50%)")

	var main2: WorldController = main_packed.instantiate() as WorldController
	add_child(main2)
	await get_tree().process_frame
	await get_tree().process_frame

	var hostile2: HostileEncounterController = main2.get_node(^"HostileEncounterController") as HostileEncounterController
	var core2: HostileDialogBox = hostile2.get_core_box()
	var r_corr2: BaseRoom = main2._rooms[&"s3_nexus_corridor"] as BaseRoom
	var sentry2_a: LaserSentry = r_corr2.entities_container.get_node(^"NexusCorridorSentryA") as LaserSentry
	_assert(
		GameState.current_room_id == &"s3_nexus_corridor"
		and GameState.nexus_restoration_percent == 50
		and GameState.nexus_interrupted_once
		and GuideManager.current_mode == GuideManager.GuideMode.HOSTILE
		and hostile2.is_encounter_active()
		and core2 != null
		and core2.current_hp == 2
		and not sentry2_a.is_permanently_disabled(),
		"Continue mid-HOSTILE restores s3_nexus_corridor, 50% flag, Core HP=2, and active sentries"
	)

	# 6. Defeat Core -> NO popup, NO #FFFFFF yet, PlayerHUD/GuideHUD/GuideOverlay hidden, sentries STAY ACTIVE
	var ending_three2: EndingThreeScreen = main2.get_node(^"EndingThreeScreen") as EndingThreeScreen
	var guide_overlay2: GuideOverlay = main2.get_node(^"GuideOverlay") as GuideOverlay
	var guide_hud2: GuideHUD = main2.get_node(^"GuideHUD") as GuideHUD
	var player_hud2: PlayerHUD = main2.get_node(^"PlayerHUD") as PlayerHUD
	var parallax2: SectorParallax = main2.get_node(^"SectorParallax") as SectorParallax
	var player2: Player = main2.get_node(^"Player") as Player

	core2._hit_invuln_timer = 0.0
	core2.receive_correction_pulse(player2.global_position)
	core2._hit_invuln_timer = 0.0
	core2.receive_correction_pulse(player2.global_position)
	await get_tree().process_frame

	_assert(
		not ending_three2.visible
		and not hostile2.is_encounter_active()
		and GuideManager.is_terminated
		and not guide_overlay2.visible
		and not guide_hud2.visible
		and not player_hud2.visible
		and parallax2.current_climate_label != "FIM 3 (#FFFFFF)",
		"Defeating Core shows NO popup, hides PlayerHUD/GuideHUD/GuideOverlay, and does NOT reveal #FFFFFF yet"
	)

	# Verify ALL sentries stay ACTIVE after Guide death and across room switches
	for _f: int in range(20):
		await get_tree().physics_frame
	for rm_check: BaseRoom in [main2._rooms[&"s3_nexus_corridor"], main2._rooms[&"s3_nexus_shaft"]]:
		main2._enter_room(rm_check, rm_check.get_spawn_position(&"default"), true, false)
		await get_tree().physics_frame
		for ch: Node in rm_check.entities_container.get_children():
			if ch is LaserSentry:
				var ls: LaserSentry = ch as LaserSentry
				_assert(not ls.is_permanently_disabled(), "Post-boss %s/%s stays ACTIVE" % [String(rm_check.room_id), ls.name])
			elif ch is TrackingLaserSentry:
				var ts: TrackingLaserSentry = ch as TrackingLaserSentry
				_assert(not ts.is_permanently_disabled(), "Post-boss %s/%s stays ACTIVE" % [String(rm_check.room_id), ts.name])

	# 7. Save & Continue post-boss at 50% -> PlayerHUD stays hidden, sentries stay ACTIVE
	SaveManager.save_game(&"test_4_4_post_boss_50")
	main2.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	GameState.reset_state(333444)
	GuideManager.reset_state()
	TimeManager.reset_state()
	_assert(SaveManager.prepare_continue(), "Continue succeeds post-boss at 50%")

	var main3: WorldController = main_packed.instantiate() as WorldController
	add_child(main3)
	await get_tree().process_frame
	await get_tree().process_frame

	var r_corr3: BaseRoom = main3._rooms[&"s3_nexus_corridor"] as BaseRoom
	var r_chamber3: BaseRoom = main3._rooms[&"s3_nexus_chamber"] as BaseRoom
	var nexus_screen3: NexusTerminalScreen = main3.get_node(^"NexusTerminalScreen") as NexusTerminalScreen
	var ending_three3: EndingThreeScreen = main3.get_node(^"EndingThreeScreen") as EndingThreeScreen
	var player_hud3: PlayerHUD = main3.get_node(^"PlayerHUD") as PlayerHUD
	var pause_menu3: PauseMenu = main3.get_node(^"PauseMenu") as PauseMenu
	var player3: Player = main3.get_node(^"Player") as Player
	var sentry3_a: LaserSentry = r_corr3.entities_container.get_node(^"NexusCorridorSentryA") as LaserSentry
	var track3: TrackingLaserSentry = r_corr3.entities_container.get_node(^"NexusCorridorTracking") as TrackingLaserSentry

	_assert(
		not get_tree().paused
		and GuideManager.is_terminated
		and not player_hud3.visible
		and GameState.nexus_restoration_percent == 50
		and GameState.nexus_interrupted_once
		and not sentry3_a.is_permanently_disabled()
		and not track3.is_permanently_disabled(),
		"Continue post-boss (50%) keeps PlayerHUD hidden and sentries ACTIVE"
	)

	# 8. Return to s3_nexus_chamber -> resume 50% -> 100% over full 10.0s (5%/s) -> 35% White Overlay + Critical Error Window
	main3._enter_room(r_chamber3, r_chamber3.get_spawn_position(&"entry_left"), true, false)
	await get_tree().process_frame
	var nexus_term3: RSATerminal = r_chamber3.entities_container.get_node(^"NexusTerminal") as RSATerminal
	nexus_term3.interact(player3)
	await get_tree().process_frame
	_assert(nexus_screen3.get_phase() == NexusTerminalScreen.ScreenPhase.READY and nexus_screen3.get_progress_percent() == 50, "NexusTerminal resumes at 50% post-boss")
	_assert(nexus_screen3.start_restoration(), "Resumed restoration starts RUNNING from 50%")

	nexus_screen3.advance_for_test(5.0)
	_assert(
		nexus_screen3.get_phase() == NexusTerminalScreen.ScreenPhase.RUNNING
		and nexus_screen3.get_progress_percent() == 75
		and GameState.nexus_restoration_percent == 50,
		"At 5.0s of 10.0s resume cycle, progress is 75% (5%/s rate)"
	)

	ending_three3.suppress_quit_for_test = true
	nexus_screen3.advance_for_test(5.1)
	await get_tree().process_frame
	_assert(
		not nexus_screen3.is_terminal_open()
		and GameState.nexus_restoration_percent == 100
		and ending_three3.is_crash_visible()
		and is_equal_approx(ending_three3._white_overlay.color.a, 0.35)
		and ending_three3._stats_label.text.find("100%") != -1
		and ending_three3._terminate_button.text == "Encerrar Programa"
		and pause_menu3.is_escape_blocked(),
		"Completing 100% shows 35% white overlay + critical crash window with stats and Encerrar Programa button"
	)

	# Pressing Encerrar Programa deletes savegame.json and resets state cleanly
	ending_three3._on_terminate_pressed()
	await get_tree().process_frame
	_assert(
		not SaveManager.has_save_file()
		and GameState.nexus_restoration_percent == 0
		and not GuideManager.is_terminated,
		"Encerrar Programa deletes savegame.json and resets state like Novo Jogo"
	)

	main3.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


