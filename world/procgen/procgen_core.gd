class_name ProcGenCore
extends RefCounted

const TILE_SIZE: int = 16
const SCREEN_TILES_W: int = 27
const SCREEN_TILES_H: int = 15

const PLAYER_CLEARANCE_TILES_H: int = 2
const MAX_STEP_UP_TILES: int = 2
const MAX_JUMP_HEIGHT_TILES: int = 3
const MAX_GAP_FLAT_TILES: int = 3
const MAX_GAP_UP_1_TILES: int = 3
const MAX_GAP_UP_2_TILES: int = 2
const MAX_GAP_UP_3_TILES: int = 1

const MIN_SOLID_THICKNESS: int = 2
const MIN_WATER_FLOOR_ROWS: int = 2
const TRANSITION_SAFE_DEPTH: int = 4
const OPENING_HEIGHT_TILES: int = 4
const SHAFT_OPENING_WIDTH_TILES: int = 4

const TS_SECTOR_1: TileSet = preload("res://world/tileset_sector1.tres")
const TS_SECTOR_2: TileSet = preload("res://world/tileset_sector2.tres")
const TS_SECTOR_3: TileSet = preload("res://world/tileset_sector3.tres")
const TS_WATER: TileSet = preload("res://world/water_tileset.tres")


class ProcGenResult extends RefCounted:
	var seed: int = 0
	var generator_id: StringName = &""
	var grid_size: Vector2i = Vector2i.ZERO
	var room_size_px: Vector2 = Vector2.ZERO
	var sector: GameState.SectorId = GameState.SectorId.CAPSULE
	var is_sheltered: bool = true
	var has_foreground: bool = false
	var fg_profile: BaseRoom.FGProfile = BaseRoom.FGProfile.NONE
	var solid_cells: Array[Vector2i] = []
	var one_way_platforms: Array[Dictionary] = []
	var water_cells: Array[Vector2i] = []
	var decorative_cells: Array[Dictionary] = []
	var entry_zones: Dictionary = {}
	var player_spawn: Vector2 = Vector2.ZERO
	var mob_spawns: Array[Vector2] = []
	var interactable_spawns: Array[Vector2] = []
	var quantum_key_spawn: Vector2 = Vector2.INF
	var reachability_report: Dictionary = {}

	func compute_signature() -> String:
		var lines: PackedStringArray = PackedStringArray()
		lines.append("gen=%s;seed=%d;size=%d,%d;sec=%d;sh=%d;fg=%d:%d" % [
			String(generator_id),
			seed,
			grid_size.x,
			grid_size.y,
			int(sector),
			1 if is_sheltered else 0,
			1 if has_foreground else 0,
			int(fg_profile),
		])

		var sorted_solids: Array[Vector2i] = solid_cells.duplicate()
		sorted_solids.sort_custom(_cmp_vec2i)
		var solid_strs: PackedStringArray = PackedStringArray()
		for c: Vector2i in sorted_solids:
			solid_strs.append("%d,%d" % [c.x, c.y])
		lines.append("S:" + "|".join(solid_strs))

		var sorted_plats: Array[Dictionary] = one_way_platforms.duplicate(true)
		sorted_plats.sort_custom(_cmp_plat)
		var plat_strs: PackedStringArray = PackedStringArray()
		for p: Dictionary in sorted_plats:
			var s: Vector2i = p.get("start", Vector2i.ZERO)
			var w: int = int(p.get("width", 0))
			plat_strs.append("%d,%d:%d" % [s.x, s.y, w])
		lines.append("P:" + "|".join(plat_strs))

		var sorted_water: Array[Vector2i] = water_cells.duplicate()
		sorted_water.sort_custom(_cmp_vec2i)
		var water_strs: PackedStringArray = PackedStringArray()
		for c: Vector2i in sorted_water:
			water_strs.append("%d,%d" % [c.x, c.y])
		lines.append("W:" + "|".join(water_strs))

		var sorted_decos: Array[Dictionary] = decorative_cells.duplicate(true)
		sorted_decos.sort_custom(_cmp_deco)
		var deco_strs: PackedStringArray = PackedStringArray()
		for d: Dictionary in sorted_decos:
			var c: Vector2i = d.get("cell", Vector2i.ZERO)
			var r: int = int(d.get("deco_row", 0))
			deco_strs.append("%d,%d:%d" % [c.x, c.y, r])
		lines.append("D:" + "|".join(deco_strs))

		lines.append("PS:%d,%d" % [int(roundf(player_spawn.x)), int(roundf(player_spawn.y))])
		if quantum_key_spawn.is_finite():
			lines.append("QK:%d,%d" % [int(roundf(quantum_key_spawn.x)), int(roundf(quantum_key_spawn.y))])
		else:
			lines.append("QK:INF")

		var mob_strs: PackedStringArray = PackedStringArray()
		for m: Vector2 in mob_spawns:
			mob_strs.append("%d,%d" % [int(roundf(m.x)), int(roundf(m.y))])
		lines.append("M:" + "|".join(mob_strs))

		var inter_strs: PackedStringArray = PackedStringArray()
		for i_pos: Vector2 in interactable_spawns:
			inter_strs.append("%d,%d" % [int(roundf(i_pos.x)), int(roundf(i_pos.y))])
		lines.append("I:" + "|".join(inter_strs))

		var ez_keys: Array = entry_zones.keys()
		ez_keys.sort()
		var ez_strs: PackedStringArray = PackedStringArray()
		for k_var: Variant in ez_keys:
			var ez: Dictionary = entry_zones[k_var]
			var rect: Rect2i = ez.get("rect", Rect2i())
			var anch: Vector2i = ez.get("anchor_cell", Vector2i.ZERO)
			ez_strs.append("%s=%d,%d,%d,%d@%d,%d" % [
				String(k_var),
				rect.position.x,
				rect.position.y,
				rect.size.x,
				rect.size.y,
				anch.x,
				anch.y,
			])
		lines.append("EZ:" + "|".join(ez_strs))
		return "\n".join(lines)

	static func _cmp_vec2i(a: Vector2i, b: Vector2i) -> bool:
		if a.y != b.y:
			return a.y < b.y
		return a.x < b.x

	static func _cmp_plat(a: Dictionary, b: Dictionary) -> bool:
		var sa: Vector2i = a.get("start", Vector2i.ZERO)
		var sb: Vector2i = b.get("start", Vector2i.ZERO)
		if sa.y != sb.y:
			return sa.y < sb.y
		if sa.x != sb.x:
			return sa.x < sb.x
		return int(a.get("width", 0)) < int(b.get("width", 0))

	static func _cmp_deco(a: Dictionary, b: Dictionary) -> bool:
		var ca: Vector2i = a.get("cell", Vector2i.ZERO)
		var cb: Vector2i = b.get("cell", Vector2i.ZERO)
		if ca.y != cb.y:
			return ca.y < cb.y
		if ca.x != cb.x:
			return ca.x < cb.x
		return int(a.get("deco_row", 0)) < int(b.get("deco_row", 0))


static func make_grid(w: int, h: int, fill_value: int = 0) -> PackedByteArray:
	var grid: PackedByteArray = PackedByteArray()
	grid.resize(maxi(w * h, 0))
	if fill_value != 0 and grid.size() > 0:
		grid.fill(fill_value)
	return grid


static func get_cell(grid: PackedByteArray, w: int, h: int, x: int, y: int, oob_value: int = 0) -> int:
	if x < 0 or x >= w or y < 0 or y >= h:
		return oob_value
	return int(grid[y * w + x])


static func set_cell(grid: PackedByteArray, w: int, h: int, x: int, y: int, val: int) -> void:
	if x < 0 or x >= w or y < 0 or y >= h:
		return
	grid[y * w + x] = val


static func fill_rect(grid: PackedByteArray, w: int, h: int, rect: Rect2i, val: int) -> void:
	var x0: int = maxi(0, rect.position.x)
	var y0: int = maxi(0, rect.position.y)
	var x1: int = mini(w, rect.position.x + rect.size.x)
	var y1: int = mini(h, rect.position.y + rect.size.y)
	for y: int in range(y0, y1):
		for x: int in range(x0, x1):
			grid[y * w + x] = val


static func grid_to_cells(grid: PackedByteArray, w: int, h: int, match_value: int = 1) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for y: int in range(h):
		for x: int in range(w):
			if int(grid[y * w + x]) == match_value:
				cells.append(Vector2i(x, y))
	return cells


static func build_one_way_grid(w: int, h: int, platforms: Array[Dictionary]) -> PackedByteArray:
	var grid: PackedByteArray = make_grid(w, h, 0)
	for plat: Dictionary in platforms:
		var start: Vector2i = plat.get("start", Vector2i.ZERO)
		var pw: int = int(plat.get("width", 0))
		for dx: int in range(pw):
			set_cell(grid, w, h, start.x + dx, start.y, 1)
	return grid


static func build_water_grid(w: int, h: int, water_cells: Array[Vector2i]) -> PackedByteArray:
	var grid: PackedByteArray = make_grid(w, h, 0)
	for c: Vector2i in water_cells:
		set_cell(grid, w, h, c.x, c.y, 1)
	return grid


static func cell_to_feet_px(cell: Vector2i) -> Vector2:
	return Vector2(float(cell.x * TILE_SIZE) + float(TILE_SIZE) * 0.5, float((cell.y + 1) * TILE_SIZE))


static func cell_to_collectible_px(cell: Vector2i) -> Vector2:
	return cell_to_feet_px(cell) + Vector2(0.0, -12.0)


static func has_2x2_solid_block(grid: PackedByteArray, w: int, h: int, x: int, y: int) -> bool:
	if get_cell(grid, w, h, x, y, 0) != 1:
		return false
	for ox: int in [-1, 0]:
		for oy: int in [-1, 0]:
			var bx: int = x + ox
			var by: int = y + oy
			if (
				get_cell(grid, w, h, bx, by, 0) == 1
				and get_cell(grid, w, h, bx + 1, by, 0) == 1
				and get_cell(grid, w, h, bx, by + 1, 0) == 1
				and get_cell(grid, w, h, bx + 1, by + 1, 0) == 1
			):
				return true
	return false


static func is_valid_2x2_solid_grid(grid: PackedByteArray, w: int, h: int) -> bool:
	for y: int in range(h):
		for x: int in range(w):
			if int(grid[y * w + x]) == 1 and not has_2x2_solid_block(grid, w, h, x, y):
				return false
	return true


static func sanitize_solid_2x2(
	grid: PackedByteArray,
	w: int,
	h: int,
	protected_air: PackedByteArray = PackedByteArray(),
	protected_solid: PackedByteArray = PackedByteArray()
) -> void:
	var has_prot: bool = (protected_air.size() == w * h)
	var has_prot_solid: bool = (protected_solid.size() == w * h)
	var max_iters: int = w * h
	for _iter: int in range(max_iters):
		var changed: bool = false
		var to_remove: Array[Vector2i] = []
		for y: int in range(h):
			for x: int in range(w):
				if int(grid[y * w + x]) != 1:
					continue
				if not has_2x2_solid_block(grid, w, h, x, y):
					if y == h - 1 and _try_thicken_cell_2x2(grid, w, h, x, y, protected_air, has_prot):
						changed = true
						continue
					to_remove.append(Vector2i(x, y))
		for c: Vector2i in to_remove:
			set_cell(grid, w, h, c.x, c.y, 0)
			changed = true

		# Resolve diagonal-pinch inner corners (e.g. 001 / 011 / 111) rejected by 3x3 autotile
		var pinch_fixed: bool = _fix_diagonal_pinch_corners(grid, w, h, protected_air, has_prot, protected_solid, has_prot_solid)
		if pinch_fixed:
			changed = true

		if not changed:
			break


static func _fix_diagonal_pinch_corners(
	grid: PackedByteArray,
	w: int,
	h: int,
	protected_air: PackedByteArray,
	has_prot: bool,
	protected_solid: PackedByteArray,
	has_prot_solid: bool
) -> bool:
	var any_fixed: bool = false
	for y: int in range(1, h - 1):
		for x: int in range(1, w - 1):
			if get_cell(grid, w, h, x, y, 0) != 1:
				continue
			var n: int = get_cell(grid, w, h, x, y - 1, 0)
			var s: int = get_cell(grid, w, h, x, y + 1, 0)
			var w_cell: int = get_cell(grid, w, h, x - 1, y, 0)
			var e: int = get_cell(grid, w, h, x + 1, y, 0)
			var nw: int = get_cell(grid, w, h, x - 1, y - 1, 0)
			var ne: int = get_cell(grid, w, h, x + 1, y - 1, 0)
			var sw: int = get_cell(grid, w, h, x - 1, y + 1, 0)
			var se: int = get_cell(grid, w, h, x + 1, y + 1, 0)

			var fill_cand_a: Vector2i = Vector2i(-1, -1)
			var fill_cand_b: Vector2i = Vector2i(-1, -1)
			var is_pinch: bool = false

			if n == 0 and w_cell == 0 and e == 1 and s == 1 and se == 1 and ne == 1 and sw == 1:
				is_pinch = true
				fill_cand_a = Vector2i(x, y - 1)
				fill_cand_b = Vector2i(x - 1, y)
			elif n == 0 and e == 0 and w_cell == 1 and s == 1 and sw == 1 and nw == 1 and se == 1:
				is_pinch = true
				fill_cand_a = Vector2i(x, y - 1)
				fill_cand_b = Vector2i(x + 1, y)
			elif s == 0 and w_cell == 0 and e == 1 and n == 1 and ne == 1 and nw == 1 and se == 1:
				is_pinch = true
				fill_cand_a = Vector2i(x, y + 1)
				fill_cand_b = Vector2i(x - 1, y)
			elif s == 0 and e == 0 and w_cell == 1 and n == 1 and nw == 1 and ne == 1 and sw == 1:
				is_pinch = true
				fill_cand_a = Vector2i(x, y + 1)
				fill_cand_b = Vector2i(x + 1, y)

			if is_pinch:
				var filled: bool = false
				for fc: Vector2i in [fill_cand_a, fill_cand_b]:
					if fc.x >= 0 and (not has_prot or int(protected_air[fc.y * w + fc.x]) == 0):
						set_cell(grid, w, h, fc.x, fc.y, 1)
						filled = true
						break
				if not filled:
					if has_prot_solid and int(protected_solid[y * w + x]) == 1:
						continue
					set_cell(grid, w, h, x, y, 0)
				any_fixed = true
	return any_fixed


static func _try_thicken_cell_2x2(
	grid: PackedByteArray,
	w: int,
	h: int,
	x: int,
	y: int,
	protected_air: PackedByteArray,
	has_prot: bool
) -> bool:
	for ox: int in [-1, 0]:
		for oy: int in [-1, 0]:
			var bx: int = x + ox
			var by: int = y + oy
			if bx < 0 or by < 0 or bx + 1 >= w or by + 1 >= h:
				continue
			var can_fill: bool = true
			for dy: int in range(2):
				for dx: int in range(2):
					var cx: int = bx + dx
					var cy: int = by + dy
					if has_prot and int(protected_air[cy * w + cx]) == 1:
						can_fill = false
						break
				if not can_fill:
					break
			if can_fill:
				for dy: int in range(2):
					for dx: int in range(2):
						set_cell(grid, w, h, bx + dx, by + dy, 1)
				return true
	return false


static func resolve_fg_profile(
	grid_size: Vector2i,
	allow_foreground: bool,
	override_profile: int = -1
) -> Dictionary:
	if not allow_foreground:
		return {"has_foreground": false, "fg_profile": BaseRoom.FGProfile.NONE}

	var is_box_size: bool = (grid_size.x == SCREEN_TILES_W and grid_size.y == SCREEN_TILES_H)
	var is_horiz_corridor: bool = (grid_size.x > SCREEN_TILES_W and grid_size.y == SCREEN_TILES_H)
	var is_vert_shaft: bool = (grid_size.x == SCREEN_TILES_W and grid_size.y > SCREEN_TILES_H)

	if override_profile >= 0:
		match override_profile:
			BaseRoom.FGProfile.NONE:
				return {"has_foreground": false, "fg_profile": BaseRoom.FGProfile.NONE}
			BaseRoom.FGProfile.FG_BOX:
				if is_box_size:
					return {"has_foreground": true, "fg_profile": BaseRoom.FGProfile.FG_BOX}
			BaseRoom.FGProfile.FG_HORIZONTAL_CORRIDOR:
				if is_horiz_corridor or is_box_size:
					return {"has_foreground": true, "fg_profile": BaseRoom.FGProfile.FG_HORIZONTAL_CORRIDOR}
			BaseRoom.FGProfile.FG_VERTICAL_SHAFT:
				if is_vert_shaft or is_box_size:
					return {"has_foreground": true, "fg_profile": BaseRoom.FGProfile.FG_VERTICAL_SHAFT}

	if is_box_size:
		return {"has_foreground": true, "fg_profile": BaseRoom.FGProfile.FG_BOX}
	if is_horiz_corridor:
		return {"has_foreground": true, "fg_profile": BaseRoom.FGProfile.FG_HORIZONTAL_CORRIDOR}
	if is_vert_shaft:
		return {"has_foreground": true, "fg_profile": BaseRoom.FGProfile.FG_VERTICAL_SHAFT}

	# Multi-screen 2D rooms (>27x15) use FG NONE so SectorParallax never clips or locks camera.
	return {"has_foreground": false, "fg_profile": BaseRoom.FGProfile.NONE}


static func is_standable_dry_cell(
	solid: PackedByteArray,
	one_way: PackedByteArray,
	water: PackedByteArray,
	w: int,
	h: int,
	x: int,
	y: int
) -> bool:
	if x < 0 or x >= w or y < 1 or y >= h - 1:
		return false
	if get_cell(solid, w, h, x, y, 1) != 0:
		return false
	if get_cell(solid, w, h, x, y - 1, 1) != 0:
		return false
	if get_cell(water, w, h, x, y, 0) != 0:
		return false
	# Also ensure feet cell isn't partially inside a one-way platform itself unless standing on the one below.
	var below_solid: bool = (get_cell(solid, w, h, x, y + 1, 0) == 1)
	var below_one_way: bool = (get_cell(one_way, w, h, x, y + 1, 0) == 1)
	return below_solid or below_one_way


static func _has_headroom(solid: PackedByteArray, w: int, h: int, x: int, y: int) -> bool:
	return (
		x >= 0 and x < w and y >= 1 and y < h
		and get_cell(solid, w, h, x, y, 1) == 0
		and get_cell(solid, w, h, x, y - 1, 1) == 0
	)


static func _is_jump_arc_clear(
	solid: PackedByteArray,
	w: int,
	h: int,
	fx: int,
	fy: int,
	tx: int,
	ty: int
) -> bool:
	var top_y: int = mini(fy, ty)
	var dir_x: int = 0
	if tx > fx:
		dir_x = 1
	elif tx < fx:
		dir_x = -1

	# Path 1: Rise at fx up to top_y, then move horizontally to tx, then drop to ty if needed.
	var ok_rise_first: bool = true
	for y: int in range(top_y, fy + 1):
		if not _has_headroom(solid, w, h, fx, y):
			ok_rise_first = false
			break
	if ok_rise_first and dir_x != 0:
		var x_cur: int = fx
		while x_cur != tx:
			x_cur += dir_x
			if not _has_headroom(solid, w, h, x_cur, top_y):
				ok_rise_first = false
				break
	if ok_rise_first and ty > top_y:
		for y: int in range(top_y, ty + 1):
			if not _has_headroom(solid, w, h, tx, y):
				ok_rise_first = false
				break
	if ok_rise_first:
		return true

	# Path 2 (only if moving horizontally first at fy is safe, e.g. stepping up late):
	if dir_x != 0:
		var ok_horiz_first: bool = true
		var x_cur2: int = fx
		while x_cur2 != tx:
			x_cur2 += dir_x
			if not _has_headroom(solid, w, h, x_cur2, fy):
				ok_horiz_first = false
				break
		if ok_horiz_first:
			var min_y2: int = mini(fy, ty)
			var max_y2: int = maxi(fy, ty)
			for y: int in range(min_y2, max_y2 + 1):
				if not _has_headroom(solid, w, h, tx, y):
					ok_horiz_first = false
					break
		if ok_horiz_first:
			return true

	return false


static func get_platformer_neighbors(
	solid: PackedByteArray,
	one_way: PackedByteArray,
	water: PackedByteArray,
	w: int,
	h: int,
	cell: Vector2i
) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var seen: Dictionary = {}
	var fx: int = cell.x
	var fy: int = cell.y

	# 1. Walk left/right on same height
	for dir_x: int in [-1, 1]:
		var nx: int = fx + dir_x
		if is_standable_dry_cell(solid, one_way, water, w, h, nx, fy):
			var v: Vector2i = Vector2i(nx, fy)
			seen[v] = true
			out.append(v)

	# 2. Vertical jump straight up onto a one-way platform (dy in 1..3)
	for dy_up: int in range(1, MAX_JUMP_HEIGHT_TILES + 1):
		var ty: int = fy - dy_up
		if not _has_headroom(solid, w, h, fx, ty):
			break
		if is_standable_dry_cell(solid, one_way, water, w, h, fx, ty):
			var v_up: Vector2i = Vector2i(fx, ty)
			if not seen.has(v_up):
				seen[v_up] = true
				out.append(v_up)

	# 3. Horizontal/upward jumps across gaps (conservative no-sprint envelope)
	for dy_up: int in range(0, MAX_JUMP_HEIGHT_TILES + 1):
		var ty: int = fy - dy_up
		if ty < 1:
			continue
		var max_dx: int = 4
		if dy_up == 2:
			max_dx = 3
		elif dy_up >= 3:
			max_dx = 2
		for dx: int in range(-max_dx, max_dx + 1):
			if dx == 0:
				continue
			var tx: int = fx + dx
			if tx < 0 or tx >= w:
				continue
			if not is_standable_dry_cell(solid, one_way, water, w, h, tx, ty):
				continue
			if _is_jump_arc_clear(solid, w, h, fx, fy, tx, ty):
				var v_jump: Vector2i = Vector2i(tx, ty)
				if not seen.has(v_jump):
					seen[v_jump] = true
					out.append(v_jump)

	# 4. Controlled drops off ledges (Player has NO drop-through on one-way platforms!)
	for step_dx: int in [-2, -1, 1, 2]:
		var tx: int = fx + step_dx
		if tx < 0 or tx >= w:
			continue
		if not _is_jump_arc_clear(solid, w, h, fx, fy, tx, fy):
			continue
		# Cannot drop through a solid or one-way floor at (tx, fy + 1)
		var fall_y: int = fy
		while fall_y < h - 1:
			if get_cell(solid, w, h, tx, fall_y + 1, 1) == 1 or get_cell(one_way, w, h, tx, fall_y + 1, 0) == 1:
				if is_standable_dry_cell(solid, one_way, water, w, h, tx, fall_y):
					var v_drop: Vector2i = Vector2i(tx, fall_y)
					if not seen.has(v_drop):
						seen[v_drop] = true
						out.append(v_drop)
				break
			fall_y += 1
			if not _has_headroom(solid, w, h, tx, fall_y):
				break

	return out


static func compute_platformer_bfs(
	solid: PackedByteArray,
	one_way: PackedByteArray,
	water: PackedByteArray,
	w: int,
	h: int,
	start_cell: Vector2i
) -> Dictionary:
	var dist: Dictionary = {}
	var parent: Dictionary = {}
	if not is_standable_dry_cell(solid, one_way, water, w, h, start_cell.x, start_cell.y):
		return {"dist": dist, "parent": parent}

	var queue: Array[Vector2i] = [start_cell]
	var head: int = 0
	dist[start_cell] = 0
	parent[start_cell] = start_cell

	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		var cur_d: int = int(dist[cur])
		var neighbors: Array[Vector2i] = get_platformer_neighbors(solid, one_way, water, w, h, cur)
		for nxt: Vector2i in neighbors:
			if not dist.has(nxt):
				dist[nxt] = cur_d + 1
				parent[nxt] = cur
				queue.append(nxt)

	return {"dist": dist, "parent": parent}


static func validate_water_basins(
	solid: PackedByteArray,
	one_way: PackedByteArray,
	water: PackedByteArray,
	w: int,
	h: int,
	entry_zones: Dictionary,
	reachable_dist: Dictionary
) -> Dictionary:
	var floor_ok: bool = true
	var zone_clear: bool = true
	var escape_ok: bool = true
	var contained_ok: bool = true
	var water_count: int = 0

	for y: int in range(h):
		for x: int in range(w):
			if get_cell(water, w, h, x, y, 0) != 1:
				continue
			water_count += 1
			if get_cell(solid, w, h, x, y, 1) == 1:
				floor_ok = false
			# Every water cell must be horizontally bounded by water or solid terrain (no open-air water wall)
			var left_has_support: bool = (get_cell(water, w, h, x - 1, y, 0) == 1 or get_cell(solid, w, h, x - 1, y, 0) == 1)
			var right_has_support: bool = (get_cell(water, w, h, x + 1, y, 0) == 1 or get_cell(solid, w, h, x + 1, y, 0) == 1)
			if not left_has_support or not right_has_support:
				contained_ok = false
			# Verify >= 2 solid rows beneath bottom of water column
			if get_cell(water, w, h, x, y + 1, 0) == 0:
				var solid_below: int = 0
				for sy: int in range(y + 1, h):
					if get_cell(solid, w, h, x, sy, 0) == 1:
						solid_below += 1
					else:
						break
				if solid_below < MIN_WATER_FLOOR_ROWS:
					floor_ok = false

				# Check escape from water column (swim/jump <= 2 tiles up onto reachable dry cell)
				var top_water_y: int = y
				while top_water_y > 0 and get_cell(water, w, h, x, top_water_y - 1, 0) == 1:
					top_water_y -= 1
				var col_escaped: bool = false
				for dx: int in range(-6, 7):
					var ex: int = x + dx
					if ex < 0 or ex >= w:
						continue
					for ey: int in range(maxi(1, top_water_y - 2), mini(h - 1, y + 1)):
						var cand: Vector2i = Vector2i(ex, ey)
						if reachable_dist.has(cand):
							col_escaped = true
							break
					if col_escaped:
						break
				if not col_escaped and not reachable_dist.is_empty():
					escape_ok = false

			# Check no water inside entry zones
			for ez_var: Variant in entry_zones.values():
				var ez: Dictionary = ez_var
				var rect: Rect2i = ez.get("rect", Rect2i())
				if rect.has_point(Vector2i(x, y)):
					zone_clear = false

	return {
		"water_count": water_count,
		"floor_ok": floor_ok,
		"zone_clear": zone_clear,
		"escape_ok": escape_ok,
		"contained_ok": contained_ok,
		"water_basins_safe": floor_ok and zone_clear and escape_ok and contained_ok,
	}


static func validate_reachability(
	solid: PackedByteArray,
	one_way: PackedByteArray,
	water: PackedByteArray,
	w: int,
	h: int,
	entry_zones: Dictionary,
	extra_targets: Array[Vector2i] = []
) -> Dictionary:
	var anchors: Array[Vector2i] = []
	var ez_keys: Array = entry_zones.keys()
	ez_keys.sort()
	for k_var: Variant in ez_keys:
		var ez: Dictionary = entry_zones[k_var]
		anchors.append(ez.get("anchor_cell", Vector2i(-1, -1)))

	if anchors.is_empty():
		return {
			"all_openings_connected": false,
			"bidirectional": false,
			"water_basins_safe": false,
			"autotile_2x2_valid": is_valid_2x2_solid_grid(solid, w, h),
			"reachable_count": 0,
			"primary_dist": {},
		}

	var primary: Vector2i = anchors[0]
	var bfs_primary: Dictionary = compute_platformer_bfs(solid, one_way, water, w, h, primary)
	var primary_dist: Dictionary = bfs_primary["dist"]

	var all_connected: bool = not primary_dist.is_empty()
	var bidirectional: bool = all_connected

	for idx: int in range(1, anchors.size()):
		var target: Vector2i = anchors[idx]
		if not primary_dist.has(target):
			all_connected = false
			bidirectional = false
		else:
			var bfs_back: Dictionary = compute_platformer_bfs(solid, one_way, water, w, h, target)
			var back_dist: Dictionary = bfs_back["dist"]
			if not back_dist.has(primary):
				bidirectional = false

	var extras_ok: bool = true
	for ex_cell: Vector2i in extra_targets:
		if not primary_dist.has(ex_cell):
			extras_ok = false
		else:
			var bfs_ex: Dictionary = compute_platformer_bfs(solid, one_way, water, w, h, ex_cell)
			if not bfs_ex["dist"].has(primary):
				extras_ok = false

	var water_check: Dictionary = validate_water_basins(solid, one_way, water, w, h, entry_zones, primary_dist)
	var autotile_ok: bool = is_valid_2x2_solid_grid(solid, w, h)
	var openings_clear_ok: bool = true
	for ez_var: Variant in entry_zones.values():
		var ez: Dictionary = ez_var
		var rect: Rect2i = ez.get("rect", Rect2i())
		for ry: int in range(rect.position.y, rect.position.y + rect.size.y):
			for rx: int in range(rect.position.x, rect.position.x + rect.size.x):
				if get_cell(solid, w, h, rx, ry, 1) != 0 or get_cell(water, w, h, rx, ry, 0) != 0:
					openings_clear_ok = false
					break
			if not openings_clear_ok:
				break
		if not openings_clear_ok:
			break

	return {
		"all_openings_connected": all_connected,
		"bidirectional": bidirectional,
		"extras_reachable": extras_ok,
		"openings_clear_ok": openings_clear_ok,
		"water_basins_safe": bool(water_check["water_basins_safe"]),
		"water_floor_ok": bool(water_check["floor_ok"]),
		"water_zone_clear": bool(water_check["zone_clear"]),
		"water_escape_ok": bool(water_check["escape_ok"]),
		"water_contained_ok": bool(water_check["contained_ok"]),
		"autotile_2x2_valid": autotile_ok,
		"reachable_count": primary_dist.size(),
		"primary_dist": primary_dist,
	}


static func get_default_tileset_for_sector(sector: GameState.SectorId) -> TileSet:
	match sector:
		GameState.SectorId.SURFACE:
			return TS_SECTOR_2
		GameState.SectorId.HIDDEN_TERMINAL:
			return TS_SECTOR_3
		_:
			return TS_SECTOR_1


static func apply_to_room(
	room: BaseRoom,
	result: ProcGenResult,
	tileset: TileSet = null
) -> void:
	if room == null or result == null:
		return

	var chosen_ts: TileSet = tileset if tileset != null else get_default_tileset_for_sector(result.sector)
	room.background_layer.clear()
	room.terrain_layer.clear()
	room.hazard_layer.clear()

	room.set_terrain_tileset(chosen_ts)
	room.hazard_layer.tile_set = TS_WATER

	room.room_size = result.room_size_px
	room.sector = result.sector
	room.is_sheltered = result.is_sheltered
	room.use_procedural_gen = true
	room.has_foreground = result.has_foreground
	room.fg_profile = result.fg_profile

	if not result.solid_cells.is_empty():
		room.paint_terrain_cells(result.solid_cells)

	for plat: Dictionary in result.one_way_platforms:
		var start_cell: Vector2i = plat.get("start", Vector2i.ZERO)
		var width_tiles: int = int(plat.get("width", 0))
		room.paint_one_way_platform(start_cell, width_tiles)

	var water_set: Dictionary = {}
	for wc: Vector2i in result.water_cells:
		water_set[wc] = true
	for wc: Vector2i in result.water_cells:
		var has_water_above: bool = water_set.has(wc + Vector2i(0, -1))
		var atlas_coords: Vector2i = Vector2i(0, 1) if has_water_above else Vector2i(0, 0)
		room.hazard_layer.set_cell(wc, 0, atlas_coords)

	for deco: Dictionary in result.decorative_cells:
		var d_cell: Vector2i = deco.get("cell", Vector2i.ZERO)
		var d_row: int = int(deco.get("deco_row", 0))
		room.paint_decorative_tile(d_cell, d_row)

	room.sync_transition_bounds()
	var default_spawn: Marker2D = room.spawn_points_container.get_node_or_null(^"default") as Marker2D
	if default_spawn != null:
		default_spawn.position = result.player_spawn


static func _is_near_entry_zones(cell: Vector2i, entry_zones: Dictionary, pad: int = 1) -> bool:
	for ez_var: Variant in entry_zones.values():
		var ez: Dictionary = ez_var
		var rect: Rect2i = ez.get("rect", Rect2i())
		var expanded: Rect2i = Rect2i(
			rect.position - Vector2i(pad, pad),
			rect.size + Vector2i(pad * 2, pad * 2)
		)
		if expanded.has_point(cell):
			return true
	return false


static func extract_safe_anchors(
	solid: PackedByteArray,
	one_way: PackedByteArray,
	water: PackedByteArray,
	w: int,
	h: int,
	entry_zones: Dictionary,
	reachable_dist: Dictionary,
	rng: RandomNumberGenerator,
	max_mobs: int = 5,
	max_interactables: int = 3
) -> Dictionary:
	var candidates: Array[Vector2i] = []
	for cell_var: Variant in reachable_dist.keys():
		var c: Vector2i = cell_var
		if _is_near_entry_zones(c, entry_zones, 1):
			continue
		if not is_standable_dry_cell(solid, one_way, water, w, h, c.x, c.y):
			continue
		candidates.append(c)

	candidates.sort_custom(ProcGenResult._cmp_vec2i)

	var player_spawn_cell: Vector2i = Vector2i(-1, -1)
	if entry_zones.has(&"left"):
		player_spawn_cell = entry_zones[&"left"].get("anchor_cell", Vector2i(-1, -1))
	elif not entry_zones.is_empty():
		var first_key: Variant = entry_zones.keys()[0]
		player_spawn_cell = entry_zones[first_key].get("anchor_cell", Vector2i(-1, -1))
	elif not candidates.is_empty():
		player_spawn_cell = candidates[0]

	var mob_spawns: Array[Vector2] = []
	var interactable_spawns: Array[Vector2] = []
	var used_cells: Array[Vector2i] = [player_spawn_cell]

	# Pick well-spaced dry solid floor cells for interactables first
	var solid_candidates: Array[Vector2i] = []
	for c: Vector2i in candidates:
		if get_cell(solid, w, h, c.x, c.y + 1, 0) == 1 and c.distance_to(player_spawn_cell) >= 5.0:
			solid_candidates.append(c)

	if not solid_candidates.is_empty() and max_interactables > 0:
		var step: int = maxi(1, solid_candidates.size() / max_interactables)
		var idx: int = rng.randi_range(0, mini(step - 1, solid_candidates.size() - 1))
		while idx < solid_candidates.size() and interactable_spawns.size() < max_interactables:
			var picked: Vector2i = solid_candidates[idx]
			if _far_enough_from_list(picked, used_cells, 4.0):
				interactable_spawns.append(cell_to_feet_px(picked))
				used_cells.append(picked)
			idx += step

	# Pick mob spawns across reachable candidates
	if not candidates.is_empty() and max_mobs > 0:
		var m_step: int = maxi(1, candidates.size() / (max_mobs + 1))
		var m_idx: int = rng.randi_range(0, mini(m_step - 1, candidates.size() - 1))
		while m_idx < candidates.size() and mob_spawns.size() < max_mobs:
			var m_cell: Vector2i = candidates[m_idx]
			if _far_enough_from_list(m_cell, used_cells, 4.0):
				mob_spawns.append(cell_to_feet_px(m_cell))
				used_cells.append(m_cell)
			m_idx += m_step

	return {
		"player_spawn": cell_to_feet_px(player_spawn_cell) if player_spawn_cell.x >= 0 else Vector2(96.0, 208.0),
		"mob_spawns": mob_spawns,
		"interactable_spawns": interactable_spawns,
	}


static func _far_enough_from_list(cell: Vector2i, list: Array[Vector2i], min_dist: float) -> bool:
	for other: Vector2i in list:
		if cell.distance_to(other) < min_dist:
			return false
	return true
