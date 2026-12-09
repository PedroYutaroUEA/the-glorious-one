class_name RuinsGenerator
extends RefCounted


static func generate(seed: int, options: Dictionary = {}) -> ProcGenCore.ProcGenResult:
	var w: int = maxi(int(options.get("width_tiles", 54)), ProcGenCore.SCREEN_TILES_W)
	var h: int = maxi(int(options.get("height_tiles", 30)), ProcGenCore.SCREEN_TILES_H)
	var wall_t: int = maxi(int(options.get("wall_thickness_tiles", 2)), ProcGenCore.MIN_SOLID_THICKNESS)
	var loop_chance: float = clampf(float(options.get("loop_chance", 0.18)), 0.0, 0.5)
	var enable_water: bool = bool(options.get("enable_water", false))
	var max_water_basins: int = maxi(int(options.get("max_water_basins", 4)), 1)
	var max_mobs: int = maxi(int(options.get("max_mobs", 6)), 1)
	var fg_override: int = int(options.get("fg_profile_override", -1))

	var is_shaft_layout: bool = (w == ProcGenCore.SCREEN_TILES_W and h > ProcGenCore.SCREEN_TILES_H)
	var default_openings: Dictionary = {
		&"top": w / 2,
		&"bottom": w / 2,
	} if is_shaft_layout else {
		&"left": -1,
		&"right": -1,
	}
	var openings: Dictionary = options.get("openings", default_openings)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed

	var col_spans: Array[Vector2i] = _partition_axis(w, wall_t, wall_t, 6)
	var row_spans: Array[Vector2i] = _partition_axis(h, wall_t, wall_t, 5)
	var cols: int = col_spans.size()
	var rows: int = row_spans.size()

	# 1. Generate spanning-tree maze via iterative DFS + controlled loops (preserving dead-ends)
	var edges: Dictionary = _generate_maze_edges(cols, rows, loop_chance, rng)

	# 2. Carve macro-rooms and passages into solid grid
	var solid: PackedByteArray = ProcGenCore.make_grid(w, h, 1)
	var platforms: Array[Dictionary] = []
	var one_way_occ: PackedByteArray = ProcGenCore.make_grid(w, h, 0)

	for ry: int in range(rows):
		for cx: int in range(cols):
			var xs: Vector2i = col_spans[cx]
			var ys: Vector2i = row_spans[ry]
			ProcGenCore.fill_rect(solid, w, h, Rect2i(xs.x, ys.x, xs.y - xs.x + 1, ys.y - ys.x + 1), 0)

	# Carve horizontal doors & vertical shafts with zigzag one-way platforms
	for edge_key_var: Variant in edges.keys():
		var parts: PackedStringArray = String(edge_key_var).split(">")
		if parts.size() != 2:
			continue
		var a: Vector2i = _parse_cell_key(parts[0])
		var b: Vector2i = _parse_cell_key(parts[1])
		if a.y == b.y and b.x == a.x + 1:
			_carve_horizontal_door(solid, w, h, col_spans[a.x], col_spans[b.x], row_spans[a.y])
		elif a.x == b.x and b.y == a.y + 1:
			_carve_vertical_shaft(solid, platforms, one_way_occ, w, h, col_spans[a.x], row_spans[a.y], row_spans[b.y])

	# 3. Carve outer transition openings & compute entry zones
	var entry_zones: Dictionary = _carve_outer_openings(
		solid,
		platforms,
		one_way_occ,
		w,
		h,
		col_spans,
		row_spans,
		openings,
		rng
	)

	var water_mask: PackedByteArray = ProcGenCore.make_grid(w, h, 0)

	# 4. Find guaranteed, bidirectionally reachable Quantum Key cell (prefer off-route dead-ends)
	var one_way_grid: PackedByteArray = ProcGenCore.build_one_way_grid(w, h, platforms)
	var anchor_list: Array[Vector2i] = _sorted_anchors(entry_zones)
	var primary_anchor: Vector2i = anchor_list[0] if not anchor_list.is_empty() else Vector2i(3, row_spans[0].y)

	var key_cell: Vector2i = _pick_quantum_key_cell(
		solid,
		one_way_grid,
		water_mask,
		w,
		h,
		col_spans,
		row_spans,
		edges,
		entry_zones,
		primary_anchor
	)

	# 5. Optional flat drainage reservoirs (with >= 2 solid rows beneath and dry catwalk)
	if enable_water:
		_add_flat_drainage_basins(
			solid,
			water_mask,
			platforms,
			one_way_occ,
			w,
			h,
			col_spans,
			row_spans,
			entry_zones,
			key_cell,
			rng,
			max_water_basins
		)
		one_way_grid = ProcGenCore.build_one_way_grid(w, h, platforms)

	# 6. Verify 2x2 solidity and full bidirectional reachability including Quantum Key
	ProcGenCore.sanitize_solid_2x2(solid, w, h)
	var extra_targets: Array[Vector2i] = []
	if key_cell.x >= 0:
		extra_targets.append(key_cell)
	var reach: Dictionary = ProcGenCore.validate_reachability(
		solid,
		one_way_grid,
		water_mask,
		w,
		h,
		entry_zones,
		extra_targets
	)
	var qk_reachable: bool = bool(reach.get("extras_reachable", false)) and key_cell.x >= 0
	reach["quantum_key_reachable"] = qk_reachable

	# 7. Decorative bunker tiles (3, 0..2) in BackgroundLayer
	var decoratives: Array[Dictionary] = _generate_bunker_decoratives(solid, water_mask, w, h, col_spans, row_spans, entry_zones, rng)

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
		3
	)
	reach.erase("primary_dist")

	var fg_cfg: Dictionary = ProcGenCore.resolve_fg_profile(Vector2i(w, h), true, fg_override)

	var result: ProcGenCore.ProcGenResult = ProcGenCore.ProcGenResult.new()
	result.seed = seed
	result.generator_id = &"ruins"
	result.grid_size = Vector2i(w, h)
	result.room_size_px = Vector2(float(w * ProcGenCore.TILE_SIZE), float(h * ProcGenCore.TILE_SIZE))
	result.sector = GameState.SectorId.HIDDEN_TERMINAL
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
	result.quantum_key_spawn = ProcGenCore.cell_to_collectible_px(key_cell) if key_cell.x >= 0 else Vector2.INF
	result.reachability_report = reach
	return result


static func apply_to_room(room: BaseRoom, result: ProcGenCore.ProcGenResult, tileset: TileSet = null) -> void:
	ProcGenCore.apply_to_room(room, result, tileset)


static func generate_into_room(room: BaseRoom, seed: int, options: Dictionary = {}) -> ProcGenCore.ProcGenResult:
	var res: ProcGenCore.ProcGenResult = generate(seed, options)
	apply_to_room(room, res)
	return res


static func _partition_axis(total: int, border: int, wall_t: int, target_size: int) -> Array[Vector2i]:
	var inner: int = total - 2 * border
	var count: int = maxi(1, roundi(float(inner + wall_t) / float(target_size + wall_t)))
	while count > 1:
		var min_cell: int = (inner - (count - 1) * wall_t) / count
		if min_cell >= 4:
			break
		count -= 1

	var avail_cells: int = inner - (count - 1) * wall_t
	var base_size: int = avail_cells / count
	var remainder: int = avail_cells % count

	var spans: Array[Vector2i] = []
	var cursor: int = border
	for i: int in range(count):
		var sz: int = base_size + (1 if i < remainder else 0)
		spans.append(Vector2i(cursor, cursor + sz - 1))
		cursor += sz + wall_t
	return spans


static func _cell_key(c: Vector2i) -> String:
	return "%d,%d" % [c.x, c.y]


static func _parse_cell_key(s: String) -> Vector2i:
	var parts: PackedStringArray = s.split(",")
	return Vector2i(int(parts[0]), int(parts[1]))


static func _edge_key(a: Vector2i, b: Vector2i) -> String:
	if a.y < b.y or (a.y == b.y and a.x < b.x):
		return "%d,%d>%d,%d" % [a.x, a.y, b.x, b.y]
	return "%d,%d>%d,%d" % [b.x, b.y, a.x, a.y]


static func _generate_maze_edges(
	cols: int,
	rows: int,
	loop_chance: float,
	rng: RandomNumberGenerator
) -> Dictionary:
	var edges: Dictionary = {}
	var visited: Dictionary = {}
	var start: Vector2i = Vector2i(rng.randi_range(0, cols - 1), rng.randi_range(0, rows - 1))
	visited[start] = true
	var stack: Array[Vector2i] = [start]

	while not stack.is_empty():
		var cur: Vector2i = stack[stack.size() - 1]
		var neighbors: Array[Vector2i] = []
		for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nxt: Vector2i = cur + dir
			if nxt.x >= 0 and nxt.x < cols and nxt.y >= 0 and nxt.y < rows and not visited.has(nxt):
				neighbors.append(nxt)
		if neighbors.is_empty():
			stack.pop_back()
		else:
			var chosen: Vector2i = neighbors[rng.randi_range(0, neighbors.size() - 1)]
			edges[_edge_key(cur, chosen)] = true
			visited[chosen] = true
			stack.append(chosen)

	# Add limited loops without eliminating all dead-ends
	var all_possible: Array[Array] = []
	for y: int in range(rows):
		for x: int in range(cols):
			var c: Vector2i = Vector2i(x, y)
			if x + 1 < cols:
				var ek_r: String = _edge_key(c, Vector2i(x + 1, y))
				if not edges.has(ek_r):
					all_possible.append([c, Vector2i(x + 1, y), ek_r])
			if y + 1 < rows:
				var ek_d: String = _edge_key(c, Vector2i(x, y + 1))
				if not edges.has(ek_d):
					all_possible.append([c, Vector2i(x, y + 1), ek_d])

	# Deterministic Fisher-Yates shuffle
	for i: int in range(all_possible.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: Array = all_possible[i]
		all_possible[i] = all_possible[j]
		all_possible[j] = tmp

	var max_loops: int = int(floorf(float(all_possible.size()) * loop_chance))
	var added_loops: int = 0
	for cand: Array in all_possible:
		if added_loops >= max_loops:
			break
		var a: Vector2i = cand[0]
		var b: Vector2i = cand[1]
		var ek: String = cand[2]
		# Keep dead-ends intact when possible
		if _cell_degree(a, edges, cols, rows) <= 1 or _cell_degree(b, edges, cols, rows) <= 1:
			continue
		edges[ek] = true
		added_loops += 1

	return edges


static func _cell_degree(c: Vector2i, edges: Dictionary, cols: int, rows: int) -> int:
	var deg: int = 0
	for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var n: Vector2i = c + dir
		if n.x >= 0 and n.x < cols and n.y >= 0 and n.y < rows:
			if edges.has(_edge_key(c, n)):
				deg += 1
	return deg


static func _carve_horizontal_door(
	solid: PackedByteArray,
	w: int,
	h: int,
	left_col: Vector2i,
	right_col: Vector2i,
	row_span: Vector2i
) -> void:
	var wx0: int = left_col.y + 1
	var wx1: int = right_col.x - 1
	var door_h: int = mini(ProcGenCore.OPENING_HEIGHT_TILES, row_span.y - row_span.x + 1)
	var dy0: int = row_span.y - door_h + 1
	ProcGenCore.fill_rect(solid, w, h, Rect2i(wx0, dy0, wx1 - wx0 + 1, door_h), 0)


static func _carve_vertical_shaft(
	solid: PackedByteArray,
	platforms: Array[Dictionary],
	one_way_occ: PackedByteArray,
	w: int,
	h: int,
	col_span: Vector2i,
	top_row: Vector2i,
	bot_row: Vector2i
) -> void:
	var cw: int = col_span.y - col_span.x + 1
	var shaft_w: int = mini(ProcGenCore.SHAFT_OPENING_WIDTH_TILES, cw)
	var sx0: int = col_span.x + (cw - shaft_w) / 2
	if col_span.x <= 2 and cw >= shaft_w + 2:
		sx0 = col_span.x + 2
	elif col_span.y >= w - 3 and cw >= shaft_w + 2:
		sx0 = col_span.y - shaft_w - 1
	var wy0: int = top_row.y + 1
	var wy1: int = bot_row.x - 1
	ProcGenCore.fill_rect(solid, w, h, Rect2i(sx0, wy0, shaft_w, wy1 - wy0 + 1), 0)

	# Place alternating 2-tile one-way steps leaving >= 2 tiles open laterally for drop-down
	var py: int = bot_row.y - 1
	var toggle: int = 0
	while py >= top_row.y + 2:
		var px: int = sx0 if (toggle % 2 == 0) else (sx0 + shaft_w - 2)
		platforms.append({"start": Vector2i(px, py), "width": 2})
		ProcGenCore.set_cell(one_way_occ, w, h, px, py, 1)
		ProcGenCore.set_cell(one_way_occ, w, h, px + 1, py, 1)
		toggle += 1
		py -= 2


static func _carve_outer_openings(
	solid: PackedByteArray,
	platforms: Array[Dictionary],
	one_way_occ: PackedByteArray,
	w: int,
	h: int,
	col_spans: Array[Vector2i],
	row_spans: Array[Vector2i],
	openings: Dictionary,
	rng: RandomNumberGenerator
) -> Dictionary:
	var entry_zones: Dictionary = {}
	var rows: int = row_spans.size()
	var cols: int = col_spans.size()

	if openings.has(&"left"):
		var raw_ly: int = int(openings[&"left"])
		var r_idx: int = rng.randi_range(0, rows - 1) if raw_ly < 0 else _closest_span_index(row_spans, raw_ly)
		var rs: Vector2i = row_spans[r_idx]
		var door_h: int = mini(ProcGenCore.OPENING_HEIGHT_TILES, rs.y - rs.x + 1)
		var dy0: int = rs.y - door_h + 1
		var c0: Vector2i = col_spans[0]
		ProcGenCore.fill_rect(solid, w, h, Rect2i(0, dy0, c0.x, door_h), 0)
		entry_zones[&"left"] = {
			"rect": Rect2i(0, dy0, ProcGenCore.TRANSITION_SAFE_DEPTH, door_h),
			"anchor_cell": Vector2i(c0.x, rs.y),
			"macro_cell": Vector2i(0, r_idx),
		}

	if openings.has(&"right"):
		var raw_ry: int = int(openings[&"right"])
		var r_idx: int = rng.randi_range(0, rows - 1) if raw_ry < 0 else _closest_span_index(row_spans, raw_ry)
		var rs: Vector2i = row_spans[r_idx]
		var door_h: int = mini(ProcGenCore.OPENING_HEIGHT_TILES, rs.y - rs.x + 1)
		var dy0: int = rs.y - door_h + 1
		var c_last: Vector2i = col_spans[cols - 1]
		ProcGenCore.fill_rect(solid, w, h, Rect2i(c_last.y + 1, dy0, w - (c_last.y + 1), door_h), 0)
		entry_zones[&"right"] = {
			"rect": Rect2i(w - ProcGenCore.TRANSITION_SAFE_DEPTH, dy0, ProcGenCore.TRANSITION_SAFE_DEPTH, door_h),
			"anchor_cell": Vector2i(c_last.y, rs.y),
			"macro_cell": Vector2i(cols - 1, r_idx),
		}

	if openings.has(&"top"):
		var raw_tx: int = int(openings[&"top"])
		var c_idx: int = rng.randi_range(0, cols - 1) if raw_tx < 0 else _closest_span_index(col_spans, raw_tx)
		var cs: Vector2i = col_spans[c_idx]
		var cw: int = cs.y - cs.x + 1
		var shaft_w: int = mini(ProcGenCore.SHAFT_OPENING_WIDTH_TILES, cw)
		var sx0: int = cs.x + (cw - shaft_w) / 2
		var r0: Vector2i = row_spans[0]
		ProcGenCore.fill_rect(solid, w, h, Rect2i(sx0, 0, shaft_w, r0.x), 0)
		# Add zigzag steps from top row floor up to top opening
		var py: int = r0.y - 1
		var toggle: int = 0
		while py >= 3:
			var px: int = sx0 if (toggle % 2 == 0) else (sx0 + shaft_w - 2)
			platforms.append({"start": Vector2i(px, py), "width": 2})
			ProcGenCore.set_cell(one_way_occ, w, h, px, py, 1)
			ProcGenCore.set_cell(one_way_occ, w, h, px + 1, py, 1)
			toggle += 1
			py -= 2
		var anchor_x: int = sx0
		var anchor_y: int = r0.y if r0.y <= 3 else (py + 1 if py + 1 >= 2 else 3)
		if platforms.size() > 0:
			var top_plat: Dictionary = platforms[platforms.size() - 1]
			var tp_start: Vector2i = top_plat["start"]
			if tp_start.y <= 4 and tp_start.y >= 2:
				anchor_y = tp_start.y - 1
				anchor_x = tp_start.x
		entry_zones[&"top"] = {
			"rect": Rect2i(sx0, 0, shaft_w, ProcGenCore.TRANSITION_SAFE_DEPTH),
			"anchor_cell": Vector2i(anchor_x, anchor_y),
			"macro_cell": Vector2i(c_idx, 0),
		}

	if openings.has(&"bottom"):
		var raw_bx: int = int(openings[&"bottom"])
		var c_idx: int = rng.randi_range(0, cols - 1) if raw_bx < 0 else _closest_span_index(col_spans, raw_bx)
		var cs: Vector2i = col_spans[c_idx]
		var cw: int = cs.y - cs.x + 1
		var shaft_w: int = mini(ProcGenCore.SHAFT_OPENING_WIDTH_TILES, cw)
		var sx0: int = cs.x + (cw - shaft_w) / 2
		var r_last: Vector2i = row_spans[rows - 1]
		ProcGenCore.fill_rect(solid, w, h, Rect2i(sx0, r_last.y + 1, shaft_w, h - (r_last.y + 1)), 0)
		platforms.append({"start": Vector2i(sx0, h - 2), "width": 2})
		ProcGenCore.set_cell(one_way_occ, w, h, sx0, h - 2, 1)
		ProcGenCore.set_cell(one_way_occ, w, h, sx0 + 1, h - 2, 1)
		entry_zones[&"bottom"] = {
			"rect": Rect2i(sx0, h - ProcGenCore.TRANSITION_SAFE_DEPTH, shaft_w, ProcGenCore.TRANSITION_SAFE_DEPTH),
			"anchor_cell": Vector2i(sx0, h - 3),
			"macro_cell": Vector2i(c_idx, rows - 1),
		}

	return entry_zones


static func _closest_span_index(spans: Array[Vector2i], target_coord: int) -> int:
	var best_idx: int = 0
	var best_dist: int = 999999
	for i: int in range(spans.size()):
		var mid: int = (spans[i].x + spans[i].y) / 2
		var d: int = absi(mid - target_coord)
		if d < best_dist:
			best_dist = d
			best_idx = i
	return best_idx


static func _sorted_anchors(entry_zones: Dictionary) -> Array[Vector2i]:
	var keys: Array = entry_zones.keys()
	keys.sort()
	var anchors: Array[Vector2i] = []
	for k_var: Variant in keys:
		anchors.append(entry_zones[k_var]["anchor_cell"])
	return anchors


static func _find_macro_main_route(
	cols: int,
	rows: int,
	edges: Dictionary,
	entry_zones: Dictionary
) -> Dictionary:
	var route_set: Dictionary = {}
	var macro_cells: Array[Vector2i] = []
	var keys: Array = entry_zones.keys()
	keys.sort()
	for k_var: Variant in keys:
		var mc: Vector2i = entry_zones[k_var].get("macro_cell", Vector2i(-1, -1))
		if mc.x >= 0:
			macro_cells.append(mc)
	if macro_cells.size() < 2:
		if macro_cells.size() == 1:
			route_set[macro_cells[0]] = true
		return route_set

	var start: Vector2i = macro_cells[0]
	for idx: int in range(1, macro_cells.size()):
		var goal: Vector2i = macro_cells[idx]
		var queue: Array[Vector2i] = [start]
		var head: int = 0
		var parent: Dictionary = {start: start}
		while head < queue.size():
			var cur: Vector2i = queue[head]
			head += 1
			if cur == goal:
				break
			for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nxt: Vector2i = cur + dir
				if nxt.x >= 0 and nxt.x < cols and nxt.y >= 0 and nxt.y < rows:
					if edges.has(_edge_key(cur, nxt)) and not parent.has(nxt):
						parent[nxt] = cur
						queue.append(nxt)
		if parent.has(goal):
			var trace: Vector2i = goal
			while trace != start:
				route_set[trace] = true
				trace = parent[trace]
			route_set[start] = true

	return route_set


static func _cell_to_macro(cell: Vector2i, col_spans: Array[Vector2i], row_spans: Array[Vector2i]) -> Vector2i:
	var mc_x: int = -1
	var mc_y: int = -1
	for i: int in range(col_spans.size()):
		if cell.x >= col_spans[i].x and cell.x <= col_spans[i].y:
			mc_x = i
			break
	for j: int in range(row_spans.size()):
		if cell.y >= row_spans[j].x and cell.y <= row_spans[j].y:
			mc_y = j
			break
	return Vector2i(mc_x, mc_y)


static func _pick_quantum_key_cell(
	solid: PackedByteArray,
	one_way_grid: PackedByteArray,
	water_mask: PackedByteArray,
	w: int,
	h: int,
	col_spans: Array[Vector2i],
	row_spans: Array[Vector2i],
	edges: Dictionary,
	entry_zones: Dictionary,
	primary_anchor: Vector2i
) -> Vector2i:
	var bfs_fwd: Dictionary = ProcGenCore.compute_platformer_bfs(solid, one_way_grid, water_mask, w, h, primary_anchor)
	var dist_fwd: Dictionary = bfs_fwd["dist"]
	if dist_fwd.is_empty():
		return Vector2i(-1, -1)

	var main_route: Dictionary = _find_macro_main_route(col_spans.size(), row_spans.size(), edges, entry_zones)

	var candidates: Array[Vector2i] = []
	for k_var: Variant in dist_fwd.keys():
		var c: Vector2i = k_var
		if ProcGenCore._is_near_entry_zones(c, entry_zones, 1):
			continue
		if ProcGenCore.get_cell(solid, w, h, c.x, c.y + 1, 0) != 1:
			continue
		candidates.append(c)

	candidates.sort_custom(ProcGenCore.ProcGenResult._cmp_vec2i)

	var best_cell: Vector2i = Vector2i(-1, -1)
	var best_score: int = -999999

	# Evaluate candidates in descending priority order (verify bidirectional return to primary_anchor)
	var scored: Array[Dictionary] = []
	for c: Vector2i in candidates:
		var mc: Vector2i = _cell_to_macro(c, col_spans, row_spans)
		var score: int = int(dist_fwd[c]) * 10
		if mc.x >= 0 and mc.y >= 0:
			var deg: int = _cell_degree(mc, edges, col_spans.size(), row_spans.size())
			var on_route: bool = main_route.has(mc)
			if not on_route:
				score += 3000
			if deg <= 1 and not on_route:
				score += 10000
			var mid_x: int = (col_spans[mc.x].x + col_spans[mc.x].y) / 2
			if absi(c.x - mid_x) <= 1:
				score += 20
		scored.append({"cell": c, "score": score})

	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa: int = int(a["score"])
		var sb: int = int(b["score"])
		if sa != sb:
			return sa > sb
		return ProcGenCore.ProcGenResult._cmp_vec2i(a["cell"], b["cell"])
	)

	for item: Dictionary in scored:
		var cand: Vector2i = item["cell"]
		var bfs_back: Dictionary = ProcGenCore.compute_platformer_bfs(solid, one_way_grid, water_mask, w, h, cand)
		if bfs_back["dist"].has(primary_anchor):
			best_cell = cand
			best_score = int(item["score"])
			break

	if best_cell.x < 0 and not scored.is_empty():
		best_cell = scored[0]["cell"]
	var _unused: int = best_score
	return best_cell


static func _add_flat_drainage_basins(
	solid: PackedByteArray,
	water_mask: PackedByteArray,
	platforms: Array[Dictionary],
	one_way_occ: PackedByteArray,
	w: int,
	h: int,
	col_spans: Array[Vector2i],
	row_spans: Array[Vector2i],
	entry_zones: Dictionary,
	key_cell: Vector2i,
	rng: RandomNumberGenerator,
	max_basins: int = 4
) -> void:
	# Place 1..2 shallow level-floor containment basins on bottom-row cells (or wide cells)
	# by raising 2-tile-wide curbs on left/right so the submerged floor remains completely flat
	# and has >= 2 solid rows beneath.
	var candidates: Array[Vector2i] = []
	for ry: int in range(row_spans.size()):
		for cx: int in range(col_spans.size()):
			var xs: Vector2i = col_spans[cx]
			var ys: Vector2i = row_spans[ry]
			if xs.y - xs.x + 1 < 6 or ys.y - ys.x + 1 < 5:
				continue
			# Require >= 2 solid rows beneath ys.y + 1
			if ys.y + 2 >= h:
				continue
			# Do not place in cells containing entry zones or Quantum Key
			var skip: bool = false
			for ez_var: Variant in entry_zones.values():
				var mc: Vector2i = ez_var.get("macro_cell", Vector2i(-1, -1))
				if mc == Vector2i(cx, ry):
					skip = true
					break
			if not skip and key_cell.x >= 0 and _cell_to_macro(key_cell, col_spans, row_spans) == Vector2i(cx, ry):
				skip = true
			if not skip:
				candidates.append(Vector2i(cx, ry))

	var placed: int = 0
	for mc: Vector2i in candidates:
		if placed >= max_basins:
			break
		var xs: Vector2i = col_spans[mc.x]
		var ys: Vector2i = row_spans[mc.y]
		# Check floor is solid under entire cell (no vertical shaft carved through floor)
		var floor_intact: bool = true
		for x: int in range(xs.x, xs.y + 1):
			if (
				ProcGenCore.get_cell(solid, w, h, x, ys.y + 1, 0) != 1
				or ProcGenCore.get_cell(solid, w, h, x, ys.y + 2, 0) != 1
				or ProcGenCore.get_cell(solid, w, h, x, ys.y, 1) != 0
				or ProcGenCore.get_cell(solid, w, h, x, ys.y - 1, 1) != 0
				or ProcGenCore.get_cell(solid, w, h, x, ys.y - 2, 1) != 0
			):
				floor_intact = false
				break
		if not floor_intact:
			continue

		var solid_backup: PackedByteArray = solid.duplicate()
		var water_backup: PackedByteArray = water_mask.duplicate()
		var plat_backup: Array[Dictionary] = platforms.duplicate(true)
		var ow_backup: PackedByteArray = one_way_occ.duplicate()

		# Build 2-tile-wide curbs at xs.x..xs.x+1 and xs.y-1..xs.y at row ys.y; water fills middle flatly at ys.y
		var curb_l: int = xs.x
		var curb_r: int = xs.y - 1
		var wx0: int = curb_l + 2
		var wx1: int = curb_r - 1
		if wx1 - wx0 + 1 < 2:
			continue

		ProcGenCore.set_cell(solid, w, h, curb_l, ys.y, 1)
		ProcGenCore.set_cell(solid, w, h, curb_l + 1, ys.y, 1)
		ProcGenCore.set_cell(solid, w, h, curb_r, ys.y, 1)
		ProcGenCore.set_cell(solid, w, h, curb_r + 1, ys.y, 1)
		for wx: int in range(wx0, wx1 + 1):
			ProcGenCore.set_cell(water_mask, w, h, wx, ys.y, 1)

		if wx1 - wx0 + 1 >= 5:
			var pw: int = 2
			var px: int = wx0 + ((wx1 - wx0 + 1 - pw) / 2)
			var py: int = ys.y - 2
			platforms.append({"start": Vector2i(px, py), "width": pw})
			for dx: int in range(pw):
				ProcGenCore.set_cell(one_way_occ, w, h, px + dx, py, 1)

		var ow_grid: PackedByteArray = ProcGenCore.build_one_way_grid(w, h, platforms)
		var extra: Array[Vector2i] = []
		if key_cell.x >= 0:
			extra.append(key_cell)
		var check: Dictionary = ProcGenCore.validate_reachability(solid, ow_grid, water_mask, w, h, entry_zones, extra)
		if (
			bool(check["all_openings_connected"])
			and bool(check["bidirectional"])
			and bool(check["extras_reachable"])
			and bool(check["water_basins_safe"])
			and bool(check["autotile_2x2_valid"])
		):
			placed += 1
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


static func _generate_bunker_decoratives(
	solid: PackedByteArray,
	water_mask: PackedByteArray,
	w: int,
	h: int,
	col_spans: Array[Vector2i],
	row_spans: Array[Vector2i],
	entry_zones: Dictionary,
	rng: RandomNumberGenerator
) -> Array[Dictionary]:
	var decos: Array[Dictionary] = []
	for ry: int in range(row_spans.size()):
		for cx: int in range(col_spans.size()):
			if rng.randf() > 0.55:
				continue
			var xs: Vector2i = col_spans[cx]
			var ys: Vector2i = row_spans[ry]
			var dx: int = (xs.x + xs.y) / 2
			var dy: int = ys.y
			if (
				ProcGenCore.get_cell(solid, w, h, dx, dy, 1) == 0
				and ProcGenCore.get_cell(solid, w, h, dx, dy + 1, 0) == 1
				and ProcGenCore.get_cell(water_mask, w, h, dx, dy, 0) == 0
				and not ProcGenCore._is_near_entry_zones(Vector2i(dx, dy), entry_zones, 1)
			):
				decos.append({"cell": Vector2i(dx, dy), "deco_row": rng.randi_range(0, 2)})
	return decos
