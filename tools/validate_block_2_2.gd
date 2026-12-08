extends Node

const VIEW_W: float = 1280.0
const VIEW_H: float = 720.0
const TILE_W: float = 432.0
const TILE_H: float = 240.0

var _failures: Array[String] = []


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		push_error("[FAIL] " + msg)
	else:
		print("[PASS] " + msg)


func _assert_layer_covers_screen(
	parallax: Parallax2D,
	sprite: Sprite2D,
	label: String,
	expect_full_x: bool = true,
	expect_full_y: bool = true
) -> void:
	_assert(parallax.visible and sprite.visible, "%s visible" % label)
	_assert(sprite.texture != null, "%s texture assigned" % label)
	if sprite.texture == null:
		return

	var xform: Transform2D = sprite.get_global_transform_with_canvas()
	var sx: float = xform.x.length()
	var sy: float = xform.y.length()
	var origin: Vector2 = xform.origin
	var tile_w_px: float = sprite.texture.get_size().x * sx
	var tile_h_px: float = sprite.texture.get_size().y * sy

	if expect_full_x:
		var rep_x: float = parallax.repeat_size.x * sx
		if rep_x > 0.0:
			# Primary copy starts at or left of 0, and repeated copies extend past VIEW_W.
			var copies_right: int = maxi(1, parallax.repeat_times - 1)
			var left_cov: float = origin.x
			var right_cov: float = origin.x + float(copies_right) * rep_x + tile_w_px
			_assert(
				left_cov <= 1.0 and right_cov >= VIEW_W - 1.0,
				"%s X coverage [%.1f .. %.1f] covers [0 .. %.0f]" % [label, left_cov, right_cov, VIEW_W]
			)
		else:
			_assert(
				origin.x <= 1.0 and (origin.x + tile_w_px) >= VIEW_W - 1.0,
				"%s fixed X coverage [%.1f .. %.1f] covers [0 .. %.0f]" % [label, origin.x, origin.x + tile_w_px, VIEW_W]
			)

	if expect_full_y:
		var rep_y: float = parallax.repeat_size.y * sy
		if rep_y > 0.0:
			var copies_down: int = maxi(1, parallax.repeat_times - 1)
			var top_cov: float = origin.y
			var bot_cov: float = origin.y + float(copies_down) * rep_y + tile_h_px
			_assert(
				top_cov <= 1.0 and bot_cov >= VIEW_H - 1.0,
				"%s Y coverage [%.1f .. %.1f] covers [0 .. %.0f]" % [label, top_cov, bot_cov, VIEW_H]
			)
		else:
			_assert(
				absf(origin.y) <= 1.0 and absf((origin.y + tile_h_px) - VIEW_H) <= 1.0,
				"%s exact Y coverage [%.1f .. %.1f] == [0 .. %.0f]" % [label, origin.y, origin.y + tile_h_px, VIEW_H]
			)


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	# 0. Verify all Block 2.2 background & FG assets and sector tilesets
	var bg_assets: Array[String] = [
		"res://assets/backgrounds/sector1_bg.png",
		"res://assets/backgrounds/sector1_mg.png",
		"res://assets/backgrounds/sector1_bg_v2.png",
		"res://assets/backgrounds/sector1_mg_v2.png",
		"res://assets/backgrounds/sector1_tall_bg.png",
		"res://assets/backgrounds/sector1_tall_mg.png",
		"res://assets/backgrounds/sector2_bg.png",
		"res://assets/backgrounds/sector2_mg.png",
		"res://assets/backgrounds/sector2_bg_v2.png",
		"res://assets/backgrounds/sector2_mg_v2.png",
		"res://assets/backgrounds/sector2_bg_v3.png",
		"res://assets/backgrounds/sector2_mg_v3.png",
		"res://assets/backgrounds/sector2_interior_bg.png",
		"res://assets/backgrounds/sector2_interior_mg.png",
		"res://assets/backgrounds/sector3_bg.png",
		"res://assets/backgrounds/sector3_bg_tileable.png",
		"res://assets/backgrounds/sector3_mg.png",
		"res://assets/backgrounds/sector3_bg_v2.png",
		"res://assets/backgrounds/sector3_mg_v2.png",
		"res://assets/backgrounds/fg_framing_universal.png",
		"res://assets/backgrounds/fg_vertical_shaft.png",
		"res://assets/backgrounds/fg_horizontal_corridor.png",
	]
	for path: String in bg_assets:
		var tex: Texture2D = load(path) as Texture2D
		_assert(tex != null and tex.get_size() == Vector2(TILE_W, TILE_H), "Asset %s == 432x240" % path.get_file())

	for ts_path: String in [
		"res://world/tileset_sector1.tres",
		"res://world/tileset_sector2.tres",
		"res://world/tileset_sector3.tres",
	]:
		var ts: TileSet = load(ts_path) as TileSet
		_assert(ts != null and ts.tile_size == Vector2i(16, 16), "TileSet %s loaded (16x16)" % ts_path.get_file())

	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_assert(main_packed != null, "main.tscn loads cleanly")
	if main_packed == null:
		_finish()
		return

	var main: WorldController = main_packed.instantiate() as WorldController
	get_tree().root.add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame

	# 1. CanvasLayer ordering check
	var guide_overlay: CanvasLayer = main.get_node("GuideOverlay") as CanvasLayer
	var player_hud: CanvasLayer = main.get_node("PlayerHUD") as CanvasLayer
	var guide_hud: CanvasLayer = main.get_node("GuideHUD") as CanvasLayer
	var curtain: TransitionCurtain = main.get_node("TransitionCurtain") as TransitionCurtain
	var rsa_screen: CanvasLayer = main.get_node("RSATerminalScreen") as CanvasLayer
	var ending_screen: CanvasLayer = main.get_node("EndingThreeScreen") as CanvasLayer
	var debug_canvas: CanvasLayer = main.get_node("DebugCanvas") as CanvasLayer

	_assert(guide_overlay.layer == 8, "GuideOverlay layer == 8")
	_assert(player_hud.layer == 9, "PlayerHUD layer == 9 (2.6 preserved)")
	_assert(guide_hud.layer == 10, "GuideHUD layer == 10 (2.6 preserved)")
	_assert(curtain.layer == 12, "TransitionCurtain layer == 12 (>8 and <15)")
	_assert(rsa_screen.layer == 15, "RSATerminalScreen layer == 15 (2.6 preserved)")
	_assert(ending_screen.layer == 20, "EndingThreeScreen layer == 20 (2.6 preserved)")
	_assert(debug_canvas.layer == 30, "DebugCanvas layer == 30")

	var parallax: SectorParallax = main.get_node("SectorParallax") as SectorParallax
	var cam: RoomCamera = main.get_node("RoomCamera") as RoomCamera
	var player: Player = main.get_node("Player") as Player
	var room_s1: BaseRoom = main.get_node("Rooms/RoomS1Capsule") as BaseRoom
	var room_s2: BaseRoom = main.get_node("Rooms/RoomS2SurfaceWest") as BaseRoom
	var room_s3: BaseRoom = main.get_node("Rooms/RoomS3BunkerVault") as BaseRoom

	# 2. Initial Sector 1 (432x240, FG_BOX, static camera) — verify screen-space coverage!
	_assert(cam.is_static_framing(), "S1 locks RoomCamera in static framing mode")
	_assert(cam.global_position.is_equal_approx(Vector2(216.0, 120.0)), "S1 camera centered at (216, 120)")
	_assert(is_zero_approx(parallax.bg_parallax.scroll_scale.y), "S1 BG scroll_scale.y == 0.0")
	_assert(is_zero_approx(parallax.mg_parallax.scroll_scale.y), "S1 MG scroll_scale.y == 0.0")
	_assert(parallax.bg_parallax.repeat_times >= 4, "S1 BG repeat_times >= 4")
	_assert(parallax.current_fg_profile == BaseRoom.FGProfile.FG_BOX, "S1 FGProfile == FG_BOX")
	_assert(parallax.fg_parallax.repeat_size == Vector2.ZERO, "S1 FG_BOX has repeat_size == ZERO")
	_assert(parallax.fg_parallax.scroll_scale == Vector2(1.0, 1.0), "S1 FG_BOX scroll_scale == (1,1)")
	_assert(RenderingServer.get_default_clear_color().is_equal_approx(SectorParallax.CLEAR_COLOR_S1), "S1 clear color == #141A21")
	_assert(parallax.current_room_seed == GameState.get_room_seed(&"s1_capsule"), "S1 room_seed matches GameState")
	_assert(parallax.bg_sprite.texture == SectorParallax.TEX_S1_BG, "S1 BG texture index 0 preserved")
	_assert_layer_covers_screen(parallax.bg_parallax, parallax.bg_sprite, "S1(initial) BG")
	_assert_layer_covers_screen(parallax.mg_parallax, parallax.mg_sprite, "S1(initial) MG")
	_assert_layer_covers_screen(parallax.fg_parallax, parallax.fg_sprite, "S1(initial) FG_BOX")

	# 3. Deterministic variant hook test (Item 3)
	var pool: Array[Texture2D] = [SectorParallax.TEX_S1_BG, SectorParallax.TEX_S2_BG]
	var seed_a: int = GameState.get_room_seed(&"proc_room_42")
	var pick_1: Texture2D = parallax._pick_variant(pool, SectorParallax.TEX_S1_BG, seed_a, 11)
	var pick_2: Texture2D = parallax._pick_variant(pool, SectorParallax.TEX_S1_BG, seed_a, 11)
	_assert(pick_1 == pick_2, "Deterministic variant hook returns identical texture for same room_seed")

	# 4. Transition S1 -> S2 (1296x240, open surface, no FG) — check left, mid & right camera scroll!
	main._enter_room(room_s2, room_s2.get_spawn_position(&"default"), false)
	await get_tree().process_frame
	_assert(curtain.is_active(), "TransitionCurtain active during transition S1->S2")
	_assert(player._transition_frozen, "Player frozen during TransitionCurtain fade")

	await get_tree().create_timer(0.35).timeout
	await get_tree().process_frame
	_assert(not curtain.is_active(), "TransitionCurtain finished after fade-out")
	_assert(not player._transition_frozen, "Player unfrozen after TransitionCurtain fade-out")
	_assert(not cam.is_static_framing(), "S2 unlocks RoomCamera for scrolling")
	_assert(not parallax.fg_parallax.visible, "S2 disables FGParallax (open surface)")
	_assert(parallax.bg_sprite.texture == SectorParallax.TEX_S2_BG, "S2 BG texture == sector2_bg.png")
	_assert(parallax.mg_sprite.texture == SectorParallax.TEX_S2_MG, "S2 MG texture == sector2_mg.png")
	_assert(RenderingServer.get_default_clear_color().is_equal_approx(SectorParallax.CLEAR_COLOR_S2), "S2 clear color == #6A777A")
	_assert_layer_covers_screen(parallax.bg_parallax, parallax.bg_sprite, "S2(left) BG")
	_assert_layer_covers_screen(parallax.mg_parallax, parallax.mg_sprite, "S2(left) MG")

	# Scroll player across Sector 2 middle and far right
	for offset_x: float in [648.0, 1248.0]:
		var test_x: float = room_s2.global_position.x + offset_x
		player.global_position = Vector2(test_x, room_s2.global_position.y + 160.0)
		cam.snap_to_bounds(room_s2.get_world_bounds(), true)
		parallax.sync_to_camera()
		await get_tree().process_frame
		_assert_layer_covers_screen(parallax.bg_parallax, parallax.bg_sprite, "S2(x=%.0f) BG" % test_x)
		_assert_layer_covers_screen(parallax.mg_parallax, parallax.mg_sprite, "S2(x=%.0f) MG" % test_x)

	# 5. Bug #2 regression check: Return S2 -> S1 and verify BG, MG, AND FG_BOX all remain visible & aligned!
	main._transition_cooldown = 0.0
	main._enter_room(room_s1, Vector2(412.0, 208.0), false)
	await get_tree().create_timer(0.35).timeout
	await get_tree().process_frame
	_assert(cam.is_static_framing(), "S1(return) re-locks RoomCamera in static framing")
	_assert(cam.global_position.is_equal_approx(Vector2(216.0, 120.0)), "S1(return) camera centered at (216, 120)")
	_assert(parallax.bg_sprite.texture == SectorParallax.TEX_S1_BG, "S1(return) BG texture == sector1_bg.png")
	_assert(parallax.mg_sprite.texture == SectorParallax.TEX_S1_MG, "S1(return) MG texture == sector1_mg.png")
	_assert_layer_covers_screen(parallax.bg_parallax, parallax.bg_sprite, "S1(return) BG")
	_assert_layer_covers_screen(parallax.mg_parallax, parallax.mg_sprite, "S1(return) MG")
	_assert_layer_covers_screen(parallax.fg_parallax, parallax.fg_sprite, "S1(return) FG_BOX")

	# 6. Transition to Sector 3 (864x240, FG_HORIZONTAL_CORRIDOR) — check left & right!
	main._transition_cooldown = 0.0
	main._enter_room(room_s3, room_s3.get_spawn_position(&"default"), false)
	await get_tree().create_timer(0.35).timeout
	await get_tree().process_frame
	_assert(GameState.current_room_id == &"s3_bunker_vault", "Reached s3_bunker_vault")
	_assert(not cam.is_static_framing(), "S3 keeps RoomCamera movable for corridor")
	_assert(parallax.current_fg_profile == BaseRoom.FGProfile.FG_HORIZONTAL_CORRIDOR, "S3 FGProfile == FG_HORIZONTAL_CORRIDOR")
	_assert(parallax.bg_sprite.texture == SectorParallax.TEX_S3_BG_TILEABLE, "S3 uses sector3_bg_tileable.png")
	_assert(parallax.mg_sprite.texture == SectorParallax.TEX_S3_MG, "S3 uses sector3_mg.png")
	_assert(parallax.fg_sprite.texture == SectorParallax.TEX_FG_HORIZONTAL_CORRIDOR, "S3 uses fg_horizontal_corridor.png")
	_assert(parallax.fg_parallax.repeat_size == Vector2(TILE_W, 0.0), "S3 FG_HORIZONTAL_CORRIDOR repeats horizontally")
	_assert(is_zero_approx(parallax.fg_parallax.scroll_scale.y), "S3 FG_HORIZONTAL_CORRIDOR scroll_scale.y == 0.0")
	_assert(RenderingServer.get_default_clear_color().is_equal_approx(SectorParallax.CLEAR_COLOR_S3), "S3 clear color == #161B1F")
	_assert_layer_covers_screen(parallax.bg_parallax, parallax.bg_sprite, "S3(left) BG")
	_assert_layer_covers_screen(parallax.mg_parallax, parallax.mg_sprite, "S3(left) MG")
	_assert_layer_covers_screen(parallax.fg_parallax, parallax.fg_sprite, "S3(left) FG_HORIZONTAL_CORRIDOR")

	player.global_position = room_s3.global_position + Vector2(792.0, 208.0)
	cam.snap_to_bounds(room_s3.get_world_bounds(), true)
	parallax.sync_to_camera()
	await get_tree().process_frame
	_assert_layer_covers_screen(parallax.bg_parallax, parallax.bg_sprite, "S3(right) BG")
	_assert_layer_covers_screen(parallax.mg_parallax, parallax.mg_sprite, "S3(right) MG")
	_assert_layer_covers_screen(parallax.fg_parallax, parallax.fg_sprite, "S3(right) FG_HORIZONTAL_CORRIDOR")

	# 7. Simulated Vertical Shaft (432x720, FG_VERTICAL_SHAFT) at top, middle & bottom
	var shaft_bounds: Rect2 = Rect2(0.0, 0.0, 432.0, 720.0)
	cam.set_static_framing(false)
	cam.request_instant_next_snap()
	parallax.set_pending_foreground_profile(true, BaseRoom.FGProfile.FG_VERTICAL_SHAFT)
	GameState.set_current_room(&"shaft_test", GameState.SectorId.CAVES_RUINS, shaft_bounds)
	for test_y: float in [120.0, 360.0, 600.0]:
		player.global_position = Vector2(216.0, test_y)
		cam.snap_to_bounds(shaft_bounds, true)
		parallax.sync_to_camera()
		await get_tree().process_frame
		_assert_layer_covers_screen(parallax.bg_parallax, parallax.bg_sprite, "Shaft(y=%.0f) BG" % test_y)
		_assert_layer_covers_screen(parallax.mg_parallax, parallax.mg_sprite, "Shaft(y=%.0f) MG" % test_y)
		_assert_layer_covers_screen(parallax.fg_parallax, parallax.fg_sprite, "Shaft(y=%.0f) FG_VERTICAL_SHAFT" % test_y)

	# 8. Simulated off-origin FG_BOX room (ProcGen test: Rect2(1728, 240, 432, 240))
	var box_bounds: Rect2 = Rect2(1728.0, 240.0, 432.0, 240.0)
	cam.set_static_framing(true)
	cam.request_instant_next_snap()
	parallax.set_pending_foreground_profile(true, BaseRoom.FGProfile.FG_BOX)
	GameState.set_current_room(&"proc_shelter_99", GameState.SectorId.CAPSULE, box_bounds)
	parallax.sync_to_camera()
	await get_tree().process_frame
	_assert_layer_covers_screen(parallax.bg_parallax, parallax.bg_sprite, "OffOriginBox BG")
	_assert_layer_covers_screen(parallax.mg_parallax, parallax.mg_sprite, "OffOriginBox MG")
	_assert_layer_covers_screen(parallax.fg_parallax, parallax.fg_sprite, "OffOriginBox FG_BOX")

	# 9. Sector 2 submerged water basin floor & escape check (prevents void fall)
	var s2_water_cells: Array[Vector2i] = room_s2.hazard_layer.get_used_cells()
	_assert(not s2_water_cells.is_empty(), "S2 has generated water basin cells")
	if not s2_water_cells.is_empty():
		var target_water: Vector2i = s2_water_cells[0]
		var drop_pos: Vector2 = room_s2.global_position + Vector2(float(target_water.x * 16 + 8), float(maxi(1, target_water.y - 2) * 16))
		main._enter_room(room_s2, drop_pos, true)
		await get_tree().process_frame
		var landed_in_water: bool = false
		for _i: int in range(90):
			await get_tree().physics_frame
			if player.is_on_floor() and player.is_in_water():
				landed_in_water = true
				break
		_assert(landed_in_water, "S2 water basin floor catches player in water at y=%.2f" % player.global_position.y)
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
		_assert(escaped_pool, "Player can jump out of S2 water basin onto bank")

	main.queue_free()
	_finish()


func _finish() -> void:
	if _failures.is_empty():
		print("ALL_BLOCK2_2_REFINEMENTS_PASSED")
		get_tree().quit(0)
	else:
		print("BLOCK2_2_VALIDATION_FAILED (%d errors)" % _failures.size())
		get_tree().quit(1)
