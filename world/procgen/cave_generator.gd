class_name CaveGenerator
extends RefCounted


static func generate(seed: int, options: Dictionary = {}) -> ProcGenCore.ProcGenResult:
	var w: int = maxi(int(options.get("width_tiles", 54)), ProcGenCore.SCREEN_TILES_W)
	var h: int = maxi(int(options.get("height_tiles", ProcGenCore.SCREEN_TILES_H)), ProcGenCore.SCREEN_TILES_H)
	var is_shaft_layout: bool = (w == ProcGenCore.SCREEN_TILES_W and h > ProcGenCore.SCREEN_TILES_H)

	var default_openings: Dictionary = {}
	if is_shaft_layout:
		default_openings = {
			&"top": w / 2,
			&"bottom": w / 2,
		}
	else:
		var def_y: int = clampi(h - 3, 5, h - 2)
		default_openings = {
			&"left": def_y,
			&"right": def_y,
		}

	var openings: Dictionary = options.get("openings", default_openings)
	var initial_fill_prob: float = clampf(float(options.get("initial_fill_prob", 0.46)), 0.25, 0.65)
	var ca_iterations: int = clampi(int(options.get("ca_iterations", 4)), 2, 8)
	var birth_limit: int = clampi(int(options.get("birth_limit", 5)), 3, 7)
	var death_limit: int = clampi(int(options.get("death_limit", 3)), 1, 5)
	var enable_water: bool = bool(options.get("enable_water", true))
	var max_water_pools: int = maxi(int(options.get("max_water_pools", 2)), 1)
	var max_mobs: int = maxi(int(options.get("max_mobs", 4)), 1)
	var fg_override: int = int(options.get("fg_profile_override", -1))

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed

	var solid: PackedByteArray = ProcGenCore.make_grid(w, h, 1)
	var protected_air: PackedByteArray = ProcGenCore.make_grid(w, h, 0)
	var protected_solid: PackedByteArray = ProcGenCore.make_grid(w, h, 0)
	var platforms: Array[Dictionary] = []
	var one_way_occ: PackedByteArray = ProcGenCore.make_grid(w, h, 0)

	# 1. Outer 2-tile shell is solid
	for y: int in range(2, h - 2):
		for x: int in range(2, w - 2):
			ProcGenCore.set_cell(solid, w, h, x, y, 1 if rng.randf() < initial_fill_prob else 0)

	for y: int in range(h):
		for x: int in range(w):
			if x < 2 or x >= w - 2 or y < 2 or y >= h - 2:
				ProcGenCore.set_cell(protected_solid, w, h, x, y, 1)

	# 2. Carve opening zones & landing pads
	var entry_zones: Dictionary = _setup_entry_zones(
		solid,
		protected_air,
		protected_solid,
		platforms,
		one_way_occ,
		w,
		h,
		openings
	)

	var anchor_list: Array[Vector2i] = _sorted_anchors(entry_zones)

	# 3. Run initial CA smoothing (half iterations), carve guide tunnels, then finish CA
	var pre_iters: int = ca_iterations / 2
	var post_iters: int = ca_iterations - pre_iters
	for _i: int in range(pre_iters):
		solid = _step_ca(solid, protected_air, protected_solid, w, h, birth_limit, death_limit)

	var guide_paths: Array[Array] = []
	if anchor_list.size() >= 2:
		for i: int in range(anchor_list.size() - 1):
			var path: Array[Vector2i] = _carve_drunken_tunnel(
				solid,
				protected_air,
				w,
				h,
				anchor_list[i],
				anchor_list[i + 1],
				rng
			)
			guide_paths.append(path)
	elif anchor_list.size() == 1:
		var center: Vector2i = Vector2i(w / 2, h / 2)
		var path_single: Array[Vector2i] = _carve_drunken_tunnel(
			solid,
			protected_air,
			w,
			h,
			anchor_list[0],
			center,
			rng
		)
		guide_paths.append(path_single)

	for _i: int in range(post_iters):
		solid = _step_ca(solid, protected_air, protected_solid, w, h, birth_limit, death_limit)

	# Re-enforce 2-tile outer shell and entry zones after final CA pass (protected_air wins on gateways)
	for y: int in range(h):
		for x: int in range(w):
			if ProcGenCore.get_cell(protected_air, w, h, x, y, 0) == 1:
				ProcGenCore.set_cell(solid, w, h, x, y, 0)
			elif ProcGenCore.get_cell(protected_solid, w, h, x, y, 0) == 1:
				ProcGenCore.set_cell(solid, w, h, x, y, 1)

	ProcGenCore.sanitize_solid_2x2(solid, w, h, protected_air)

	# 4. Deterministic connectivity repair loop (rock carving + zigzag one-way platforms)
	var water_mask: PackedByteArray = ProcGenCore.make_grid(w, h, 0)
	_ensure_bidirectional_connectivity(
		solid,
		protected_air,
		water_mask,
		platforms,
		one_way_occ,
		w,
		h,
		entry_zones,
		anchor_list,
		guide_paths,
		rng
	)

	# 5. Optional shallow cave water pools with >= 2 solid rows beneath and guaranteed dry bypass/escape
	if enable_water:
		_add_safe_cave_water_pools(
			solid,
			water_mask,
			platforms,
			one_way_occ,
			w,
			h,
			entry_zones,
			rng,
			max_water_pools
		)

	var one_way_grid: PackedByteArray = ProcGenCore.build_one_way_grid(w, h, platforms)
	var reach: Dictionary = ProcGenCore.validate_reachability(solid, one_way_grid, water_mask, w, h, entry_zones)
	var decoratives: Array[Dictionary] = _generate_cave_decoratives(solid, water_mask, w, h, entry_zones, rng)
	var anchors: Dictionary = ProcGenCore.extract_safe_anchors(
		solid,
		one_way_grid,
		water_mask,
		w,
		h,
		entry_zones,
		reach.get("primary_dist", {}),
		rng,
		max_mobs,
		2
	)
	reach.erase("primary_dist")

	var fg_cfg: Dictionary = ProcGenCore.resolve_fg_profile(Vector2i(w, h), true, fg_override)

	var result: ProcGenCore.ProcGenResult = ProcGenCore.ProcGenResult.new()
	result.seed = seed
	result.generator_id = &"cave"
	result.grid_size = Vector2i(w, h)
	result.room_size_px = Vector2(float(w * ProcGenCore.TILE_SIZE), float(h * ProcGenCore.TILE_SIZE))
	result.sector = GameState.SectorId.CAVES_RUINS
	result.is_sheltered = true
	result.has_foreground = bool(fg_cfg["has_foreground"])
	result.fg_profile = fg_cfg["fg_profile"] as BaseRoom.FGProfile
	result.solid_cells = ProcGenCore.grid_to_cells(solid, w, h, 1)
	result.one_way_platforms = platforms
	result.water_cells = ProcGenCore.grid_to_cells(water_mask, w, h, 1)
	result.decorative_cells = decoratives
	result.entry_zones = entry_zones
	result.player_spawn = anchors["player_spawn"]
	result.mob_spawns = anchors["mob_spawns"]
	result.interactable_spawns = anchors["interactable_spawns"]
	result.reachability_report = reach
	return result


static func apply_to_room(room: BaseRoom, result: ProcGenCore.ProcGenResult, tileset: TileSet = null) -> void:
	ProcGenCore.apply_to_room(room, result, tileset)


static func generate_into_room(room: BaseRoom, seed: int, options: Dictionary = {}) -> ProcGenCore.ProcGenResult:
	var res: ProcGenCore.ProcGenResult = generate(seed, options)
	apply_to_room(room, res)
	return res


static func _setup_entry_zones(
	solid: PackedByteArray,
	protected_air: PackedByteArray,
	protected_solid: PackedByteArray,
	platforms: Array[Dictionary],
	one_way_occ: PackedByteArray,
	w: int,
	h: int,
	openings: Dictionary
) -> Dictionary:
	var entry_zones: Dictionary = {}

	if openings.has(&"left"):
		var raw_ly: int = int(openings[&"left"])
		var ly: int = clampi(h - 3 if raw_ly < 0 else raw_ly, 5, h - 2)
		var rect_l: Rect2i = Rect2i(0, ly - ProcGenCore.OPENING_HEIGHT_TILES, ProcGenCore.TRANSITION_SAFE_DEPTH + 1, ProcGenCore.OPENING_HEIGHT_TILES)
		ProcGenCore.fill_rect(protected_solid, w, h, rect_l, 0)
		ProcGenCore.fill_rect(protected_air, w, h, rect_l, 1)
		ProcGenCore.fill_rect(solid, w, h, rect_l, 0)
		var floor_l: Rect2i = Rect2i(0, ly, ProcGenCore.TRANSITION_SAFE_DEPTH + 2, 2)
		ProcGenCore.fill_rect(protected_solid, w, h, floor_l, 1)
		ProcGenCore.fill_rect(solid, w, h, floor_l, 1)
		entry_zones[&"left"] = {
			"rect": Rect2i(0, ly - ProcGenCore.OPENING_HEIGHT_TILES, ProcGenCore.TRANSITION_SAFE_DEPTH, ProcGenCore.OPENING_HEIGHT_TILES),
			"anchor_cell": Vector2i(3, ly - 1),
		}

	if openings.has(&"right"):
		var raw_ry: int = int(openings[&"right"])
		var ry: int = clampi(h - 3 if raw_ry < 0 else raw_ry, 5, h - 2)
		var rect_r: Rect2i = Rect2i(w - ProcGenCore.TRANSITION_SAFE_DEPTH - 1, ry - ProcGenCore.OPENING_HEIGHT_TILES, ProcGenCore.TRANSITION_SAFE_DEPTH + 1, ProcGenCore.OPENING_HEIGHT_TILES)
		ProcGenCore.fill_rect(protected_solid, w, h, rect_r, 0)
		ProcGenCore.fill_rect(protected_air, w, h, rect_r, 1)
		ProcGenCore.fill_rect(solid, w, h, rect_r, 0)
		var floor_r: Rect2i = Rect2i(w - ProcGenCore.TRANSITION_SAFE_DEPTH - 2, ry, ProcGenCore.TRANSITION_SAFE_DEPTH + 2, 2)
		ProcGenCore.fill_rect(protected_solid, w, h, floor_r, 1)
		ProcGenCore.fill_rect(solid, w, h, floor_r, 1)
		entry_zones[&"right"] = {
			"rect": Rect2i(w - ProcGenCore.TRANSITION_SAFE_DEPTH, ry - ProcGenCore.OPENING_HEIGHT_TILES, ProcGenCore.TRANSITION_SAFE_DEPTH, ProcGenCore.OPENING_HEIGHT_TILES),
			"anchor_cell": Vector2i(w - 4, ry - 1),
		}

	if openings.has(&"top"):
		var raw_tx: int = int(openings[&"top"])
		var tx: int = clampi(w / 2 if raw_tx < 0 else raw_tx, 4, w - 5)
		var rect_t: Rect2i = Rect2i(tx - 2, 0, ProcGenCore.SHAFT_OPENING_WIDTH_TILES, 6)
		ProcGenCore.fill_rect(protected_solid, w, h, rect_t, 0)
		ProcGenCore.fill_rect(protected_air, w, h, rect_t, 1)
		ProcGenCore.fill_rect(solid, w, h, rect_t, 0)
		# Place 2-tile one-way landing step on left half, leaving 2-tile shaft drop open on right half
		platforms.append({"start": Vector2i(tx - 2, 4), "width": 2})
		ProcGenCore.set_cell(one_way_occ, w, h, tx - 2, 4, 1)
		ProcGenCore.set_cell(one_way_occ, w, h, tx - 1, 4, 1)
		# Reserve right-half drop lane (tx..tx+1) at y=4..5 so zigzag repair never seals the shaft
		ProcGenCore.set_cell(one_way_occ, w, h, tx, 4, 2)
		ProcGenCore.set_cell(one_way_occ, w, h, tx + 1, 4, 2)
		ProcGenCore.set_cell(one_way_occ, w, h, tx, 5, 2)
		ProcGenCore.set_cell(one_way_occ, w, h, tx + 1, 5, 2)
		entry_zones[&"top"] = {
			"rect": Rect2i(tx - 2, 0, ProcGenCore.SHAFT_OPENING_WIDTH_TILES, ProcGenCore.TRANSITION_SAFE_DEPTH),
			"anchor_cell": Vector2i(tx - 2, 3),
		}

	if openings.has(&"bottom"):
		var raw_bx: int = int(openings[&"bottom"])
		var bx: int = clampi(w / 2 if raw_bx < 0 else raw_bx, 4, w - 5)
		var rect_b: Rect2i = Rect2i(bx - 2, h - 6, ProcGenCore.SHAFT_OPENING_WIDTH_TILES, 6)
		ProcGenCore.fill_rect(protected_solid, w, h, rect_b, 0)
		ProcGenCore.fill_rect(protected_air, w, h, rect_b, 1)
		ProcGenCore.fill_rect(solid, w, h, rect_b, 0)
		# Place 2-tile one-way landing step on left half, leaving 2-tile exit drop open on right half
		platforms.append({"start": Vector2i(bx - 2, h - 2), "width": 2})
		ProcGenCore.set_cell(one_way_occ, w, h, bx - 2, h - 2, 1)
		ProcGenCore.set_cell(one_way_occ, w, h, bx - 1, h - 2, 1)
		# Reserve right-half drop lane (bx..bx+1) near bottom
		ProcGenCore.set_cell(one_way_occ, w, h, bx, h - 2, 2)
		ProcGenCore.set_cell(one_way_occ, w, h, bx + 1, h - 2, 2)
		ProcGenCore.set_cell(one_way_occ, w, h, bx, h - 3, 2)
		ProcGenCore.set_cell(one_way_occ, w, h, bx + 1, h - 3, 2)
		entry_zones[&"bottom"] = {
			"rect": Rect2i(bx - 2, h - ProcGenCore.TRANSITION_SAFE_DEPTH, ProcGenCore.SHAFT_OPENING_WIDTH_TILES, ProcGenCore.TRANSITION_SAFE_DEPTH),
			"anchor_cell": Vector2i(bx - 2, h - 3),
		}

	return entry_zones


static func _sorted_anchors(entry_zones: Dictionary) -> Array[Vector2i]:
	var keys: Array = entry_zones.keys()
	keys.sort()
	var anchors: Array[Vector2i] = []
	for k_var: Variant in keys:
		anchors.append(entry_zones[k_var]["anchor_cell"])
	return anchors


static func _step_ca(
	solid: PackedByteArray,
	protected_air: PackedByteArray,
	protected_solid: PackedByteArray,
	w: int,
	h: int,
	birth_limit: int,
	death_limit: int
) -> PackedByteArray:
	var next_grid: PackedByteArray = solid.duplicate()
	for y: int in range(2, h - 2):
		for x: int in range(2, w - 2):
			if ProcGenCore.get_cell(protected_solid, w, h, x, y, 0) == 1:
				ProcGenCore.set_cell(next_grid, w, h, x, y, 1)
				continue
			if ProcGenCore.get_cell(protected_air, w, h, x, y, 0) == 1:
				ProcGenCore.set_cell(next_grid, w, h, x, y, 0)
				continue

			var neighbors: int = 0
			for dy: int in range(-1, 2):
				for dx: int in range(-1, 2):
					if dx == 0 and dy == 0:
						continue
					neighbors += ProcGenCore.get_cell(solid, w, h, x + dx, y + dy, 1)

			var currently_solid: bool = (ProcGenCore.get_cell(solid, w, h, x, y, 1) == 1)
			if currently_solid:
				ProcGenCore.set_cell(next_grid, w, h, x, y, 1 if neighbors >= death_limit else 0)
			else:
				ProcGenCore.set_cell(next_grid, w, h, x, y, 1 if neighbors >= birth_limit else 0)
	return next_grid


static func _carve_drunken_tunnel(
	solid: PackedByteArray,
	protected_air: PackedByteArray,
	w: int,
	h: int,
	start_cell: Vector2i,
	end_cell: Vector2i,
	rng: RandomNumberGenerator
) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	var cur: Vector2i = start_cell
	var max_steps: int = (w + h) * 4
	for _step: int in range(max_steps):
		path.append(cur)
		_carve_brush_3x3(solid, protected_air, w, h, cur)
		if cur == end_cell:
			break
		var dx: int = end_cell.x - cur.x
		var dy: int = end_cell.y - cur.y
		var move_dir: Vector2i = Vector2i.ZERO
		if rng.randf() < 0.72:
			if absi(dx) >= absi(dy):
				move_dir = Vector2i(1 if dx > 0 else -1, 0)
			else:
				move_dir = Vector2i(0, 1 if dy > 0 else -1)
		else:
			if dy != 0 and (dx == 0 or rng.randf() < 0.5):
				move_dir = Vector2i(0, 1 if dy > 0 else -1)
			elif dx != 0:
				move_dir = Vector2i(1 if dx > 0 else -1, 0)
			else:
				move_dir = Vector2i(rng.randi_range(-1, 1), rng.randi_range(-1, 1))
		cur = Vector2i(
			clampi(cur.x + move_dir.x, 3, w - 4),
			clampi(cur.y + move_dir.y, 3, h - 3)
		)
	path.append(end_cell)
	_carve_brush_3x3(solid, protected_air, w, h, end_cell)
	return path


static func _carve_brush_3x3(
	solid: PackedByteArray,
	protected_air: PackedByteArray,
	w: int,
	h: int,
	center: Vector2i
) -> void:
	for dy: int in range(-2, 1):
		for dx: int in range(-1, 3):
			var cx: int = center.x + dx
			var cy: int = center.y + dy
			if cx >= 2 and cx < w - 2 and cy >= 2 and cy < h - 2:
				ProcGenCore.set_cell(solid, w, h, cx, cy, 0)
				ProcGenCore.set_cell(protected_air, w, h, cx, cy, 1)


static func _ensure_bidirectional_connectivity(
	solid: PackedByteArray,
	protected_air: PackedByteArray,
	water_mask: PackedByteArray,
	platforms: Array[Dictionary],
	one_way_occ: PackedByteArray,
	w: int,
	h: int,
	entry_zones: Dictionary,
	anchor_list: Array[Vector2i],
	guide_paths: Array[Array],
	rng: RandomNumberGenerator
) -> void:
	if anchor_list.size() < 2:
		return

	# Seed initial zigzag platforms along vertical segments of guide_paths
	for gp: Array in guide_paths:
		_add_zigzag_platforms_for_path(solid, water_mask, platforms, one_way_occ, w, h, gp, entry_zones)

	var primary: Vector2i = anchor_list[0]
	for attempt: int in range(10):
		var one_way_grid: PackedByteArray = ProcGenCore.build_one_way_grid(w, h, platforms)
		var report: Dictionary = ProcGenCore.validate_reachability(solid, one_way_grid, water_mask, w, h, entry_zones)
		if bool(report["all_openings_connected"]) and bool(report["bidirectional"]) and bool(report["autotile_2x2_valid"]):
			return

		var primary_dist: Dictionary = report.get("primary_dist", {})
		for idx: int in range(1, anchor_list.size()):
			var target: Vector2i = anchor_list[idx]
			if not primary_dist.has(target):
				# Carve rock tunnel between closest reachable node and target
				var start_from: Vector2i = _closest_cell_in_dict(primary_dist, target, primary)
				var carved: Array[Vector2i] = _carve_dijkstra_tunnel(solid, protected_air, w, h, start_from, target)
				ProcGenCore.sanitize_solid_2x2(solid, w, h, protected_air)
				_add_zigzag_platforms_for_path(solid, water_mask, platforms, one_way_occ, w, h, carved, entry_zones)
			else:
				# Forward works, check reverse reachability (need return platforms up drops)
				var rev_bfs: Dictionary = ProcGenCore.compute_platformer_bfs(solid, one_way_grid, water_mask, w, h, target)
				var rev_dist: Dictionary = rev_bfs["dist"]
				if not rev_dist.has(primary):
					var low_cell: Vector2i = _closest_cell_in_dict(rev_dist, primary, target)
					var high_cell: Vector2i = _closest_cell_in_dict(primary_dist, low_cell, primary)
					var bridge_path: Array[Vector2i] = _carve_dijkstra_tunnel(solid, protected_air, w, h, low_cell, high_cell)
					ProcGenCore.sanitize_solid_2x2(solid, w, h, protected_air)
					_add_zigzag_platforms_for_path(solid, water_mask, platforms, one_way_occ, w, h, bridge_path, entry_zones)
					_place_return_ladder_near(solid, water_mask, platforms, one_way_occ, w, h, low_cell, high_cell, entry_zones, attempt, rng)


static func _closest_cell_in_dict(dist_dict: Dictionary, target: Vector2i, fallback: Vector2i) -> Vector2i:
	if dist_dict.is_empty():
		return fallback
	var best: Vector2i = fallback
	var best_d: float = INF
	for k_var: Variant in dist_dict.keys():
		var c: Vector2i = k_var
		var d: float = c.distance_squared_to(target)
		if d < best_d:
			best_d = d
			best = c
	return best


static func _carve_dijkstra_tunnel(
	solid: PackedByteArray,
	protected_air: PackedByteArray,
	w: int,
	h: int,
	start_cell: Vector2i,
	end_cell: Vector2i
) -> Array[Vector2i]:
	var s: Vector2i = Vector2i(clampi(start_cell.x, 3, w - 4), clampi(start_cell.y, 3, h - 3))
	var e: Vector2i = Vector2i(clampi(end_cell.x, 3, w - 4), clampi(end_cell.y, 3, h - 3))

	var costs: PackedInt32Array = PackedInt32Array()
	costs.resize(w * h)
	costs.fill(2147483647)
	var parent: PackedInt32Array = PackedInt32Array()
	parent.resize(w * h)
	parent.fill(-1)

	var s_idx: int = s.y * w + s.x
	var e_idx: int = e.y * w + e.x
	costs[s_idx] = 0
	parent[s_idx] = s_idx

	var open_list: Array[int] = [s_idx]
	while not open_list.is_empty():
		var best_pos: int = 0
		var best_cost: int = costs[open_list[0]]
		for i: int in range(1, open_list.size()):
			if costs[open_list[i]] < best_cost:
				best_cost = costs[open_list[i]]
				best_pos = i
		var cur_idx: int = open_list[best_pos]
		open_list.remove_at(best_pos)
		if cur_idx == e_idx:
			break
		var cx: int = cur_idx % w
		var cy: int = cur_idx / w
		for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = cx + dir.x
			var ny: int = cy + dir.y
			if nx < 3 or nx >= w - 3 or ny < 3 or ny >= h - 2:
				continue
			var step_cost: int = 1 if ProcGenCore.get_cell(solid, w, h, nx, ny, 1) == 0 else 25
			var n_idx: int = ny * w + nx
			var new_cost: int = best_cost + step_cost
			if new_cost < costs[n_idx]:
				costs[n_idx] = new_cost
				parent[n_idx] = cur_idx
				if not open_list.has(n_idx):
					open_list.append(n_idx)

	var path: Array[Vector2i] = []
	var trace: int = e_idx
	if parent[trace] == -1:
		return path
	while trace != s_idx and trace >= 0:
		var tx: int = trace % w
		var ty: int = trace / w
		path.append(Vector2i(tx, ty))
		trace = parent[trace]
	path.append(s)
	path.reverse()

	for c: Vector2i in path:
		_carve_brush_3x3(solid, protected_air, w, h, c)
	return path


static func _add_zigzag_platforms_for_path(
	solid: PackedByteArray,
	water_mask: PackedByteArray,
	platforms: Array[Dictionary],
	one_way_occ: PackedByteArray,
	w: int,
	h: int,
	path: Array,
	entry_zones: Dictionary
) -> void:
	if path.is_empty():
		return
	var min_y: int = h - 1
	var max_y: int = 0
	for p_var: Variant in path:
		var c: Vector2i = p_var
		min_y = mini(min_y, c.y)
		max_y = maxi(max_y, c.y)
	if max_y - min_y < 3:
		return

	# Walk along path and place alternating 2-tile one-way platforms every 2 vertical tiles
	var last_plat_y: int = 9999
	var toggle: int = 0
	for p_var: Variant in path:
		var c: Vector2i = p_var
		if absi(c.y - last_plat_y) >= 2:
			var px: int = clampi(c.x + (-1 if toggle % 2 == 0 else 1), 2, w - 4)
			var py: int = clampi(c.y, 3, h - 3)
			if _can_place_cave_platform(solid, water_mask, one_way_occ, w, h, px, py, 2, entry_zones):
				platforms.append({"start": Vector2i(px, py), "width": 2})
				ProcGenCore.set_cell(one_way_occ, w, h, px, py, 1)
				ProcGenCore.set_cell(one_way_occ, w, h, px + 1, py, 1)
				last_plat_y = py
				toggle += 1


static func _place_return_ladder_near(
	solid: PackedByteArray,
	water_mask: PackedByteArray,
	platforms: Array[Dictionary],
	one_way_occ: PackedByteArray,
	w: int,
	h: int,
	low_cell: Vector2i,
	high_cell: Vector2i,
	entry_zones: Dictionary,
	attempt: int,
	rng: RandomNumberGenerator
) -> void:
	var x_base: int = clampi((low_cell.x + high_cell.x) / 2 + rng.randi_range(-2, 2), 3, w - 5)
	var y_top: int = mini(low_cell.y, high_cell.y)
	var y_bot: int = maxi(low_cell.y, high_cell.y)
	var toggle: int = attempt
	var py: int = y_bot - 2
	while py >= maxi(3, y_top):
		var px: int = clampi(x_base + (-1 if toggle % 2 == 0 else 1), 2, w - 4)
		if _can_place_cave_platform(solid, water_mask, one_way_occ, w, h, px, py, 2, entry_zones):
			platforms.append({"start": Vector2i(px, py), "width": 2})
			ProcGenCore.set_cell(one_way_occ, w, h, px, py, 1)
			ProcGenCore.set_cell(one_way_occ, w, h, px + 1, py, 1)
		toggle += 1
		py -= 2


static func _can_place_cave_platform(
	solid: PackedByteArray,
	water_mask: PackedByteArray,
	one_way_occ: PackedByteArray,
	w: int,
	h: int,
	px: int,
	py: int,
	pw: int,
	entry_zones: Dictionary
) -> bool:
	if py < 3 or py >= h - 2 or px < 2 or px + pw > w - 2:
		return false
	for dx: int in range(pw):
		var cx: int = px + dx
		if ProcGenCore.get_cell(solid, w, h, cx, py, 1) == 1:
			return false
		if ProcGenCore.get_cell(solid, w, h, cx, py - 1, 1) == 1:
			return false
		if ProcGenCore.get_cell(solid, w, h, cx, py - 2, 1) == 1:
			return false
		if ProcGenCore.get_cell(water_mask, w, h, cx, py, 0) == 1:
			return false
		if ProcGenCore.get_cell(one_way_occ, w, h, cx, py, 0) != 0:
			return false
		# Also avoid sealing an adjacent 2-tile vertical drop by checking row above/below overlap
		if ProcGenCore.get_cell(one_way_occ, w, h, cx, py - 1, 0) == 1 or ProcGenCore.get_cell(one_way_occ, w, h, cx, py + 1, 0) == 1:
			return false
		if ProcGenCore._is_near_entry_zones(Vector2i(cx, py), entry_zones, 0):
			return false
	return true


static func _add_safe_cave_water_pools(
	solid: PackedByteArray,
	water_mask: PackedByteArray,
	platforms: Array[Dictionary],
	one_way_occ: PackedByteArray,
	w: int,
	h: int,
	entry_zones: Dictionary,
	rng: RandomNumberGenerator,
	max_pools: int = 2
) -> void:
	# Find floor spans where solid has >= 3 rows below surface so carving 1..2 rows leaves >= 2 solid rows
	var candidates: Array[Vector2i] = []
	var x: int = 5
	while x < w - 8:
		var floor_y: int = -1
		for y: int in range(4, h - 2):
			if (
				ProcGenCore.get_cell(solid, w, h, x, y, 0) == 1
				and ProcGenCore.get_cell(solid, w, h, x, y - 1, 1) == 0
				and ProcGenCore.get_cell(solid, w, h, x, y - 2, 1) == 0
			):
				floor_y = y
				break
		if floor_y >= 4 and h - floor_y >= 3:
			var span_w: int = 0
			while x + span_w < w - 5 and span_w < 6:
				var cx: int = x + span_w
				if (
					ProcGenCore.get_cell(solid, w, h, cx, floor_y, 0) == 1
					and ProcGenCore.get_cell(solid, w, h, cx, floor_y - 1, 1) == 0
					and ProcGenCore.get_cell(solid, w, h, cx, floor_y - 2, 1) == 0
					and ProcGenCore.get_cell(solid, w, h, cx, floor_y + 1, 0) == 1
					and ProcGenCore.get_cell(solid, w, h, cx, floor_y + 2, 0) == 1
					and not ProcGenCore._is_near_entry_zones(Vector2i(cx, floor_y), entry_zones, 2)
				):
					span_w += 1
				else:
					break
			if span_w >= 3:
				# Verify >=2-tile solid banks on left and right so 2x2 sanitize never erodes the lip
				if (
					ProcGenCore.get_cell(solid, w, h, x - 1, floor_y, 0) == 1
					and ProcGenCore.get_cell(solid, w, h, x - 2, floor_y, 0) == 1
					and ProcGenCore.get_cell(solid, w, h, x + span_w, floor_y, 0) == 1
					and ProcGenCore.get_cell(solid, w, h, x + span_w + 1, floor_y, 0) == 1
				):
					candidates.append(Vector2i(x, floor_y))
					x += span_w + 5
					continue
		x += 1

	var placed_pools: int = 0
	for cand: Vector2i in candidates:
		if placed_pools >= max_pools:
			break
		var px0: int = cand.x
		var py0: int = cand.y
		var pool_w: int = 4
		while pool_w > 2:
			var ok_span: bool = true
			for dx: int in range(pool_w):
				if (
					px0 + dx >= w - 4
					or ProcGenCore.get_cell(solid, w, h, px0 + dx, py0, 0) != 1
					or ProcGenCore.get_cell(solid, w, h, px0 + dx, py0 + 1, 0) != 1
					or ProcGenCore.get_cell(solid, w, h, px0 + dx, py0 + 2, 0) != 1
				):
					ok_span = false
					break
			if ok_span and ProcGenCore.get_cell(solid, w, h, px0 + pool_w, py0, 0) == 1:
				break
			pool_w -= 1
		if pool_w < 3:
			continue

		var solid_backup: PackedByteArray = solid.duplicate()
		var water_backup: PackedByteArray = water_mask.duplicate()
		var plat_backup: Array[Dictionary] = platforms.duplicate(true)
		var ow_backup: PackedByteArray = one_way_occ.duplicate()

		for dx: int in range(pool_w):
			var cx: int = px0 + dx
			var extra_deep: bool = (
				pool_w >= 4
				and dx >= 1
				and dx <= pool_w - 2
				and h - py0 >= 4
				and ProcGenCore.get_cell(solid, w, h, cx, py0 + 3, 0) == 1
				and rng.randf() < 0.65
			)
			ProcGenCore.set_cell(solid, w, h, cx, py0, 0)
			ProcGenCore.set_cell(water_mask, w, h, cx, py0, 1)
			if extra_deep:
				ProcGenCore.set_cell(solid, w, h, cx, py0 + 1, 0)
				ProcGenCore.set_cell(water_mask, w, h, cx, py0 + 1, 1)

		ProcGenCore.sanitize_solid_2x2(solid, w, h)
		# Fill any post-sanitize eroded lip cells so water always spans wall-to-wall
		for wy: int in range(py0, py0 + 2):
			var min_wx: int = px0
			while min_wx > 2 and ProcGenCore.get_cell(solid, w, h, min_wx - 1, wy, 1) == 0:
				if ProcGenCore.get_cell(water_mask, w, h, min_wx, wy, 0) == 0:
					break
				min_wx -= 1
				ProcGenCore.set_cell(water_mask, w, h, min_wx, wy, 1)
			var max_wx: int = px0 + pool_w - 1
			while max_wx < w - 3 and ProcGenCore.get_cell(solid, w, h, max_wx + 1, wy, 1) == 0:
				if ProcGenCore.get_cell(water_mask, w, h, max_wx, wy, 0) == 0:
					break
				max_wx += 1
				ProcGenCore.set_cell(water_mask, w, h, max_wx, wy, 1)

		if pool_w > 3 and _can_place_cave_platform(solid, water_mask, one_way_occ, w, h, px0 + 1, py0 - 2, 2, entry_zones):
			platforms.append({"start": Vector2i(px0 + 1, py0 - 2), "width": 2})
			ProcGenCore.set_cell(one_way_occ, w, h, px0 + 1, py0 - 2, 1)
			ProcGenCore.set_cell(one_way_occ, w, h, px0 + 2, py0 - 2, 1)

		var ow_grid: PackedByteArray = ProcGenCore.build_one_way_grid(w, h, platforms)
		var check: Dictionary = ProcGenCore.validate_reachability(solid, ow_grid, water_mask, w, h, entry_zones)
		if bool(check["all_openings_connected"]) and bool(check["bidirectional"]) and bool(check["water_basins_safe"]) and bool(check["autotile_2x2_valid"]):
			placed_pools += 1
		else:
			solid.resize(solid_backup.size())
			for bi: int in range(solid_backup.size()):
				solid[bi] = solid_backup[bi]
			water_mask.resize(water_backup.size())
			for bi: int in range(water_backup.size()):
				water_mask[bi] = water_backup[bi]
			platforms.clear()
			platforms.append_array(plat_backup)
			one_way_occ.resize(ow_backup.size())
			for bi: int in range(ow_backup.size()):
				one_way_occ[bi] = ow_backup[bi]


static func _generate_cave_decoratives(
	solid: PackedByteArray,
	water_mask: PackedByteArray,
	w: int,
	h: int,
	entry_zones: Dictionary,
	rng: RandomNumberGenerator
) -> Array[Dictionary]:
	var decos: Array[Dictionary] = []
	for x: int in range(4, w - 4, 3):
		for y: int in range(3, h - 3):
			if (
				ProcGenCore.get_cell(solid, w, h, x, y, 1) == 0
				and ProcGenCore.get_cell(solid, w, h, x, y + 1, 0) == 1
				and ProcGenCore.get_cell(water_mask, w, h, x, y, 0) == 0
				and not ProcGenCore._is_near_entry_zones(Vector2i(x, y), entry_zones, 1)
				and rng.randf() < 0.22
			):
				decos.append({"cell": Vector2i(x, y), "deco_row": rng.randi_range(0, 2)})
				break
	return decos
