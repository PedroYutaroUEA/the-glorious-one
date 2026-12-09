extends Node

const SCENE_BASE_ROOM: PackedScene = preload("res://world/base_room.tscn")
const SCENE_PLAYER: PackedScene = preload("res://entities/player.tscn")

var _failures: Array[String] = []


func _ready() -> void:
	call_deferred(&"_run")


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		printerr("[FAIL] ", msg)
	else:
		print("[PASS] ", msg)


func _run() -> void:
	var seeds_12: Array[int] = [
		GameState.get_room_seed(&"proc_room_01"),
		GameState.get_room_seed(&"proc_room_02"),
		GameState.get_room_seed(&"proc_room_03"),
		101, 202, 303, 404, 505, 606, 707, 808, 909,
	]
	var seeds_4: Array[int] = [1111, 2222, 3333, 4444]

	var room: BaseRoom = SCENE_BASE_ROOM.instantiate() as BaseRoom
	add_child(room)
	await get_tree().process_frame

	# 1. SurfaceGenerator (Sector 2, 81x15, NONE)
	var surf_sigs: Dictionary = {}
	for s: int in seeds_12:
		var r1: ProcGenCore.ProcGenResult = SurfaceGenerator.generate(s)
		var r2: ProcGenCore.ProcGenResult = SurfaceGenerator.generate(s)
		_assert(r1.compute_signature() == r2.compute_signature(), "Surface determinism seed=%d" % s)
		surf_sigs[r1.compute_signature()] = true

		SurfaceGenerator.apply_to_room(room, r1)
		_validate_applied_room(room, r1, "Surface(seed=%d)" % s, false, BaseRoom.FGProfile.NONE)
		_assert(r1.water_cells.size() > 0, "Surface(seed=%d) has >= 1 water basin" % s)
	_assert(surf_sigs.size() >= 8, "Surface produces diverse layouts across 12 seeds (%d unique)" % surf_sigs.size())

	# 2. CaveGenerator (Sector 1: 54x15, 27x45 shaft, 27x15 box, 54x30 multi-screen)
	var cave_sigs: Dictionary = {}
	var cave_seeds: Array[int] = seeds_12.duplicate()
	cave_seeds.append(1128311499)
	for s: int in cave_seeds:
		var r1: ProcGenCore.ProcGenResult = CaveGenerator.generate(s)
		var r2: ProcGenCore.ProcGenResult = CaveGenerator.generate(s)
		_assert(r1.compute_signature() == r2.compute_signature(), "Cave(54x15) determinism seed=%d" % s)
		cave_sigs[r1.compute_signature()] = true

		CaveGenerator.apply_to_room(room, r1)
		_validate_applied_room(room, r1, "Cave54x15(seed=%d)" % s, true, BaseRoom.FGProfile.FG_HORIZONTAL_CORRIDOR)
	_assert(cave_sigs.size() >= 8, "Cave produces diverse layouts across 13 seeds (%d unique)" % cave_sigs.size())

	for s: int in seeds_4:
		var r_shaft: ProcGenCore.ProcGenResult = CaveGenerator.generate(s, {"width_tiles": 27, "height_tiles": 45})
		CaveGenerator.apply_to_room(room, r_shaft)
		_validate_applied_room(room, r_shaft, "CaveShaft27x45(seed=%d)" % s, true, BaseRoom.FGProfile.FG_VERTICAL_SHAFT)

		var r_box: ProcGenCore.ProcGenResult = CaveGenerator.generate(s, {"width_tiles": 27, "height_tiles": 15})
		CaveGenerator.apply_to_room(room, r_box)
		_validate_applied_room(room, r_box, "CaveBox27x15(seed=%d)" % s, true, BaseRoom.FGProfile.FG_BOX)

		var r_multi: ProcGenCore.ProcGenResult = CaveGenerator.generate(s, {"width_tiles": 54, "height_tiles": 30})
		CaveGenerator.apply_to_room(room, r_multi)
		_validate_applied_room(room, r_multi, "Cave2D54x30(seed=%d)" % s, false, BaseRoom.FGProfile.NONE)

	# 3. RuinsGenerator (Sector 3: 54x30, 81x15, 27x15, and 54x30 with flat water basins)
	var ruins_sigs: Dictionary = {}
	for s: int in seeds_12:
		var r1: ProcGenCore.ProcGenResult = RuinsGenerator.generate(s)
		var r2: ProcGenCore.ProcGenResult = RuinsGenerator.generate(s)
		_assert(r1.compute_signature() == r2.compute_signature(), "Ruins(54x30) determinism seed=%d" % s)
		ruins_sigs[r1.compute_signature()] = true

		RuinsGenerator.apply_to_room(room, r1)
		_validate_applied_room(room, r1, "Ruins54x30(seed=%d)" % s, false, BaseRoom.FGProfile.NONE, true)
	_assert(ruins_sigs.size() >= 8, "Ruins produces diverse layouts across 12 seeds (%d unique)" % ruins_sigs.size())

	for s: int in seeds_4:
		var r_corr: ProcGenCore.ProcGenResult = RuinsGenerator.generate(s, {"width_tiles": 81, "height_tiles": 15})
		RuinsGenerator.apply_to_room(room, r_corr)
		_validate_applied_room(room, r_corr, "Ruins81x15(seed=%d)" % s, true, BaseRoom.FGProfile.FG_HORIZONTAL_CORRIDOR, true)

		var r_shaft: ProcGenCore.ProcGenResult = RuinsGenerator.generate(s, {"width_tiles": 27, "height_tiles": 45})
		RuinsGenerator.apply_to_room(room, r_shaft)
		_validate_applied_room(room, r_shaft, "RuinsShaft27x45(seed=%d)" % s, true, BaseRoom.FGProfile.FG_VERTICAL_SHAFT, true)

		var r_box: ProcGenCore.ProcGenResult = RuinsGenerator.generate(s, {"width_tiles": 27, "height_tiles": 15})
		RuinsGenerator.apply_to_room(room, r_box)
		_validate_applied_room(room, r_box, "RuinsBox27x15(seed=%d)" % s, true, BaseRoom.FGProfile.FG_BOX, true)

		var r_wet: ProcGenCore.ProcGenResult = RuinsGenerator.generate(s, {"width_tiles": 54, "height_tiles": 30, "enable_water": true})
		RuinsGenerator.apply_to_room(room, r_wet)
		_validate_applied_room(room, r_wet, "RuinsWet54x30(seed=%d)" % s, false, BaseRoom.FGProfile.NONE, true)
		_assert(r_wet.water_cells.size() > 0, "RuinsWet54x30(seed=%d) generated >= 1 flat water basin" % s)
		_validate_flat_water_floor(r_wet, "RuinsWet54x30(seed=%d)" % s)

	# 4. Single-gateway sealing check (non-gateway borders must remain solid)
	_validate_single_gateway_sealed(room, 1128311499)

	# 5. Physical Player smoke test in a SurfaceGenerator water basin (proves no void fall & escape)
	await _run_surface_water_physics_smoke_test(room, seeds_12[0])

	room.queue_free()

	# 6. Live main.tscn integration check for the 4 procedural mockup rooms + [R] re-seed
	await _run_main_scene_procgen_mockups_test()

	if _failures.is_empty():
		print("ALL_PROCGEN_VALIDATIONS_PASSED")
		get_tree().quit(0)
	else:
		printerr("PROCGEN_VALIDATION_FAILED (%d failures)" % _failures.size())
		get_tree().quit(1)


func _validate_applied_room(
	room: BaseRoom,
	res: ProcGenCore.ProcGenResult,
	label: String,
	expect_has_fg: bool,
	expect_fg_profile: BaseRoom.FGProfile,
	expect_quantum_key: bool = false
) -> void:
	var w: int = res.grid_size.x
	var h: int = res.grid_size.y
	var report: Dictionary = res.reachability_report

	_assert(bool(report.get("autotile_2x2_valid", false)), "%s 2x2 autotile solid invariant" % label)
	var all_conn: bool = bool(report.get("all_openings_connected", false))
	var bidir: bool = bool(report.get("bidirectional", false))
	var water_safe: bool = bool(report.get("water_basins_safe", false))
	var openings_clear: bool = bool(report.get("openings_clear_ok", false))
	var water_contained: bool = bool(report.get("water_contained_ok", false))
	if not (all_conn and bidir and water_safe and openings_clear and water_contained):
		print("  [DIAG] %s report=%s entry=%s" % [label, str(report), str(res.entry_zones)])
	_assert(all_conn, "%s all openings connected" % label)
	_assert(bidir, "%s bidirectional connectivity" % label)
	_assert(openings_clear, "%s openings clear to room edge" % label)
	_assert(water_contained, "%s water pools horizontally contained" % label)
	_assert(water_safe, "%s water basins safe" % label)

	_assert(room.has_foreground == expect_has_fg, "%s has_foreground == %s" % [label, str(expect_has_fg)])
	_assert(room.fg_profile == expect_fg_profile, "%s fg_profile == %d" % [label, int(expect_fg_profile)])
	var expect_static_cam: bool = (expect_has_fg and expect_fg_profile == BaseRoom.FGProfile.FG_BOX)
	_assert(room.uses_static_camera() == expect_static_cam, "%s uses_static_camera == %s" % [label, str(expect_static_cam)])

	# Verify TerrainLayer painted 100% of solid_cells without discarding any tile
	var missing_solids: int = 0
	var solid_lookup: Dictionary = {}
	for sc: Vector2i in res.solid_cells:
		solid_lookup[sc] = true
	for sc: Vector2i in res.solid_cells:
		if room.terrain_layer.get_cell_source_id(sc) == -1:
			missing_solids += 1
			print("  [DIAG] %s missing solid at %s" % [label, str(sc)])
			for dy: int in range(-1, 2):
				var row_str: String = ""
				for dx: int in range(-1, 2):
					row_str += "1" if solid_lookup.has(sc + Vector2i(dx, dy)) else "0"
				print("    ", row_str)
	_assert(missing_solids == 0, "%s TerrainLayer preserved 100%% of solid tiles (missing=%d)" % [label, missing_solids])

	# Verify HazardLayer water tiles + >= 2 solid rows beneath in actual TileMapLayer
	var water_floor_failures: int = 0
	for wc: Vector2i in res.water_cells:
		if room.hazard_layer.get_cell_source_id(wc) == -1:
			water_floor_failures += 1
			continue
		if room.terrain_layer.get_cell_source_id(wc) != -1:
			water_floor_failures += 1
			continue
		if room.hazard_layer.get_cell_source_id(wc + Vector2i(0, 1)) == -1:
			for dy: int in range(1, ProcGenCore.MIN_WATER_FLOOR_ROWS + 1):
				if room.terrain_layer.get_cell_source_id(wc + Vector2i(0, dy)) == -1:
					print("  [DIAG] %s water floor fail at wc=%s dy=%d" % [label, str(wc), dy])
					water_floor_failures += 1
					break
	_assert(water_floor_failures == 0, "%s HazardLayer water has >=2 solid rows beneath (err=%d)" % [label, water_floor_failures])

	# Verify player_spawn, mob_spawns, interactable_spawns have clear headroom & support
	var solid_grid: PackedByteArray = ProcGenCore.make_grid(w, h, 0)
	for sc: Vector2i in res.solid_cells:
		ProcGenCore.set_cell(solid_grid, w, h, sc.x, sc.y, 1)
	var ow_grid: PackedByteArray = ProcGenCore.build_one_way_grid(w, h, res.one_way_platforms)
	var water_grid: PackedByteArray = ProcGenCore.build_water_grid(w, h, res.water_cells)

	var ps_cell: Vector2i = _feet_px_to_cell(res.player_spawn)
	_assert(
		ProcGenCore.is_standable_dry_cell(solid_grid, ow_grid, water_grid, w, h, ps_cell.x, ps_cell.y),
		"%s player_spawn standable & dry" % label
	)

	for m_pos: Vector2 in res.mob_spawns:
		var mc: Vector2i = _feet_px_to_cell(m_pos)
		_assert(
			ProcGenCore.is_standable_dry_cell(solid_grid, ow_grid, water_grid, w, h, mc.x, mc.y)
			and not ProcGenCore._is_near_entry_zones(mc, res.entry_zones, 0),
			"%s mob_spawn %s safe" % [label, str(mc)]
		)

	for i_pos: Vector2 in res.interactable_spawns:
		var ic: Vector2i = _feet_px_to_cell(i_pos)
		_assert(
			ProcGenCore.is_standable_dry_cell(solid_grid, ow_grid, water_grid, w, h, ic.x, ic.y)
			and not ProcGenCore._is_near_entry_zones(ic, res.entry_zones, 0),
			"%s interactable_spawn %s safe" % [label, str(ic)]
		)

	if expect_quantum_key:
		_assert(res.quantum_key_spawn.is_finite(), "%s quantum_key_spawn finite" % label)
		_assert(bool(report.get("quantum_key_reachable", false)), "%s quantum_key_reachable == true" % label)
		var qk_cell: Vector2i = _feet_px_to_cell(res.quantum_key_spawn + Vector2(0.0, 12.0))
		_assert(
			ProcGenCore.is_standable_dry_cell(solid_grid, ow_grid, water_grid, w, h, qk_cell.x, qk_cell.y)
			and not ProcGenCore._is_near_entry_zones(qk_cell, res.entry_zones, 0),
			"%s quantum_key_spawn %s standable & outside entry_zones" % [label, str(qk_cell)]
		)


func _validate_flat_water_floor(res: ProcGenCore.ProcGenResult, label: String) -> void:
	if res.water_cells.is_empty():
		return
	var by_x: Dictionary = {}
	for wc: Vector2i in res.water_cells:
		if not by_x.has(wc.x) or wc.y > int(by_x[wc.x]):
			by_x[wc.x] = wc.y
	var xs: Array = by_x.keys()
	xs.sort()
	var uneven: bool = false
	for i: int in range(1, xs.size()):
		var prev_x: int = int(xs[i - 1])
		var cur_x: int = int(xs[i])
		if cur_x == prev_x + 1 and int(by_x[cur_x]) != int(by_x[prev_x]):
			uneven = true
			break
	_assert(not uneven, "%s water basin has flat submerged floor" % label)


func _feet_px_to_cell(feet_px: Vector2) -> Vector2i:
	return Vector2i(
		int(floorf(feet_px.x / float(ProcGenCore.TILE_SIZE))),
		int(floorf((feet_px.y - 1.0) / float(ProcGenCore.TILE_SIZE)))
	)


func _run_surface_water_physics_smoke_test(room: BaseRoom, seed_val: int) -> void:
	var res: ProcGenCore.ProcGenResult = SurfaceGenerator.generate(seed_val)
	SurfaceGenerator.apply_to_room(room, res)
	if res.water_cells.is_empty():
		_assert(false, "Smoke test requires water cell")
		return

	var target_water: Vector2i = res.water_cells[0]
	var player: Player = SCENE_PLAYER.instantiate() as Player
	add_child(player)
	await get_tree().process_frame

	player.respawn_at(Vector2(
		float(target_water.x * ProcGenCore.TILE_SIZE + 8),
		float(maxi(1, target_water.y - 2) * ProcGenCore.TILE_SIZE)
	))
	var landed_in_water: bool = false
	for _f: int in range(90):
		await get_tree().physics_frame
		if player.is_on_floor() and player.is_in_water():
			landed_in_water = true
			break
	_assert(landed_in_water, "Player lands safely on submerged floor in SurfaceGenerator basin (no void fall)")

	Input.action_press(&"move_left")
	var escaped_pool: bool = false
	for i: int in range(180):
		if i % 30 == 10:
			Input.action_press(&"jump")
		elif i % 30 == 25:
			Input.action_release(&"jump")
		await get_tree().physics_frame
		if player.is_on_floor() and not player.is_in_water():
			escaped_pool = true
			break
	Input.action_release(&"move_left")
	Input.action_release(&"jump")
	_assert(escaped_pool, "Player can jump out of SurfaceGenerator water basin onto dry bank")
	player.queue_free()


func _validate_single_gateway_sealed(room: BaseRoom, test_seed: int) -> void:
	var single_opts: Dictionary = {"openings": {&"left": 12}}
	for pair: Array in [
		["CaveSingle", CaveGenerator.generate(test_seed, single_opts), true],
		["RuinsSingle", RuinsGenerator.generate(test_seed, single_opts), true],
		["SurfaceSingle", SurfaceGenerator.generate(test_seed, single_opts), false],
	]:
		var lbl: String = pair[0]
		var res: ProcGenCore.ProcGenResult = pair[1]
		var check_top_bot: bool = bool(pair[2])
		ProcGenCore.apply_to_room(room, res)
		var w: int = res.grid_size.x
		var h: int = res.grid_size.y
		_assert(bool(res.reachability_report.get("openings_clear_ok", false)), "%s left gateway clear" % lbl)
		var right_sealed: bool = true
		for y: int in range(h):
			if room.terrain_layer.get_cell_source_id(Vector2i(w - 1, y)) == -1:
				right_sealed = false
				break
		_assert(right_sealed, "%s non-gateway right edge sealed" % lbl)
		if check_top_bot:
			var tb_sealed: bool = true
			for x: int in range(w):
				if room.terrain_layer.get_cell_source_id(Vector2i(x, 0)) == -1 or room.terrain_layer.get_cell_source_id(Vector2i(x, h - 1)) == -1:
					tb_sealed = false
					break
			_assert(tb_sealed, "%s non-gateway top/bottom edges sealed" % lbl)


func _run_main_scene_procgen_mockups_test() -> void:
	GameState.reset_state()
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_assert(main_packed != null, "main.tscn loads with procedural mockup rooms")
	if main_packed == null:
		return

	var main: WorldController = main_packed.instantiate() as WorldController
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame

	var expected_rooms: Array[StringName] = [
		&"s1_cave",
		&"s1_shaft",
		&"s2_surface_west",
		&"s2_surface_central",
		&"s2_surface_east",
		&"s2_ruins_detour",
		&"s2_ruins_depths",
	]
	for room_id: StringName in expected_rooms:
		var r: BaseRoom = main._rooms.get(room_id, null) as BaseRoom
		_assert(r != null and r.use_procedural_gen, "main.tscn contains procedural room %s" % String(room_id))
		if r == null:
			continue
		_assert(r.terrain_layer.get_used_cells().size() > 0, "%s TerrainLayer populated in main.tscn" % String(room_id))
		if room_id != &"s1_shaft":
			_assert(r.entities_container.get_child_count() > 0, "%s spawned real entities in main.tscn" % String(room_id))

		main._transition_cooldown = 0.0
		main._enter_room(r, r.get_spawn_position(&"default"), true)
		await get_tree().process_frame
		_assert(GameState.current_room_id == room_id, "Entered procedural room %s" % String(room_id))

		if room_id == &"s2_ruins_detour":
			var qkey_node: Node = r.entities_container.get_node_or_null(^"RuinsQuantumKey")
			_assert(qkey_node != null, "RoomS2RuinsDetour has QuantumKey entity spawned")

		var old_seed: int = int(main._proc_room_seeds.get(room_id, 0))
		main._reseed_active_procgen_room()
		await get_tree().process_frame
		var new_seed: int = int(main._proc_room_seeds.get(room_id, 0))
		_assert(new_seed != old_seed, "%s [R] re-seed updated seed (%d -> %d)" % [String(room_id), old_seed, new_seed])
		_assert(r.terrain_layer.get_used_cells().size() > 0, "%s TerrainLayer populated after re-seed" % String(room_id))

	main.queue_free()
	await get_tree().process_frame
