class_name SurfaceGenerator
extends RefCounted


static func generate(seed: int, options: Dictionary = {}) -> ProcGenCore.ProcGenResult:
	var w: int = maxi(int(options.get("width_tiles", 81)), ProcGenCore.SCREEN_TILES_W)
	var h: int = maxi(int(options.get("height_tiles", ProcGenCore.SCREEN_TILES_H)), ProcGenCore.SCREEN_TILES_H)
	var default_ground: int = clampi(h - 3, 6, h - 2)
	var openings: Dictionary = options.get("openings", {
		&"left": default_ground,
		&"right": default_ground,
	})
	var noise_freq: float = float(options.get("noise_frequency", 0.055))
	var min_ground_y: int = clampi(int(options.get("min_ground_y", 7)), 4, h - 4)
	var max_ground_y: int = clampi(int(options.get("max_ground_y", h - 3)), min_ground_y + 1, h - 2)
	var min_basins: int = maxi(int(options.get("min_water_basins", 1)), 1)
	var max_basins: int = maxi(int(options.get("max_water_basins", 3)), min_basins)
	var max_mobs: int = maxi(int(options.get("max_mobs", 5)), 1)
	var enable_platforms: bool = bool(options.get("enable_platforms", true))

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed

	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = seed
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 3
	noise.fractal_lacunarity = 2.0
	noise.fractal_gain = 0.5
	noise.frequency = noise_freq

	# 1. Sample 1D FastNoiseLite height profile (y of topmost solid tile)
	var profile: PackedInt32Array = PackedInt32Array()
	profile.resize(w)
	var span: float = float(max_ground_y - min_ground_y)
	for x: int in range(w):
		var raw: float = noise.get_noise_1d(float(x) + float(posmod(seed, 997)) * 0.13)
		var norm: float = clampf((raw + 0.7) / 1.4, 0.0, 1.0)
		profile[x] = clampi(min_ground_y + int(roundf(norm * span)), min_ground_y, max_ground_y)

	# 2. Configure entry zones and flatten edge landing pads
	var entry_zones: Dictionary = {}
	var pad_depth: int = ProcGenCore.TRANSITION_SAFE_DEPTH + 1
	if openings.has(&"left"):
		var raw_ly: int = int(openings[&"left"])
		var ly: int = default_ground if raw_ly < 0 else clampi(raw_ly, min_ground_y, h - 2)
		for x: int in range(0, mini(pad_depth + 1, w)):
			profile[x] = ly
		entry_zones[&"left"] = {
			"rect": Rect2i(0, maxi(0, ly - ProcGenCore.OPENING_HEIGHT_TILES), ProcGenCore.TRANSITION_SAFE_DEPTH, ProcGenCore.OPENING_HEIGHT_TILES),
			"anchor_cell": Vector2i(mini(3, w - 1), ly - 1),
		}

	if openings.has(&"right"):
		var raw_ry: int = int(openings[&"right"])
		var ry: int = default_ground if raw_ry < 0 else clampi(raw_ry, min_ground_y, h - 2)
		for x: int in range(maxi(0, w - pad_depth - 1), w):
			profile[x] = ry
		entry_zones[&"right"] = {
			"rect": Rect2i(maxi(0, w - ProcGenCore.TRANSITION_SAFE_DEPTH), maxi(0, ry - ProcGenCore.OPENING_HEIGHT_TILES), ProcGenCore.TRANSITION_SAFE_DEPTH, ProcGenCore.OPENING_HEIGHT_TILES),
			"anchor_cell": Vector2i(maxi(0, w - 4), ry - 1),
		}

	# 3. Smooth steps (<= 1 tile per column) and remove 1-tile spikes for 2x2 autotile
	_smooth_profile(profile, w, min_ground_y, h - 2, pad_depth)

	# 4. Carve / detect 1..max_basins depressions with irregular submerged floor (>= 2 solid rows beneath)
	var water_mask: PackedByteArray = ProcGenCore.make_grid(w, h, 0)
	var basin_spans: Array[Vector2i] = _carve_water_basins(profile, water_mask, w, h, pad_depth, min_basins, max_basins, rng)

	# Re-smooth dry terrain around basins so bank adjustments never leave unclimbable cliffs
	_smooth_dry_around_basins(profile, water_mask, w, min_ground_y, h - 2, pad_depth)

	# Re-remove any 1-tile solid spikes on dry columns while preserving basin interiors
	_remove_single_column_spikes(profile, w, water_mask)

	# 5. Rasterize terrain grid and portal side walls
	var solid: PackedByteArray = ProcGenCore.make_grid(w, h, 0)
	for x: int in range(w):
		for y: int in range(profile[x], h):
			ProcGenCore.set_cell(solid, w, h, x, y, 1)

	if entry_zones.has(&"left"):
		var l_rect: Rect2i = entry_zones[&"left"]["rect"]
		if l_rect.position.y >= 2:
			ProcGenCore.fill_rect(solid, w, h, Rect2i(0, 0, 2, l_rect.position.y), 1)
	else:
		ProcGenCore.fill_rect(solid, w, h, Rect2i(0, 0, 2, h), 1)
	if entry_zones.has(&"right"):
		var r_rect: Rect2i = entry_zones[&"right"]["rect"]
		if r_rect.position.y >= 2:
			ProcGenCore.fill_rect(solid, w, h, Rect2i(w - 2, 0, 2, r_rect.position.y), 1)
	else:
		ProcGenCore.fill_rect(solid, w, h, Rect2i(w - 2, 0, 2, h), 1)

	# Build protected air mask for entry zones + water cells, and protect terrain columns directly
	var protected_air: PackedByteArray = ProcGenCore.make_grid(w, h, 0)
	var protected_solid: PackedByteArray = ProcGenCore.make_grid(w, h, 0)
	for ez_var: Variant in entry_zones.values():
		var ez: Dictionary = ez_var
		ProcGenCore.fill_rect(protected_air, w, h, ez["rect"], 1)
	for y: int in range(h):
		for x: int in range(w):
			if ProcGenCore.get_cell(water_mask, w, h, x, y, 0) == 1:
				ProcGenCore.set_cell(protected_air, w, h, x, y, 1)
			if ProcGenCore.get_cell(solid, w, h, x, y, 0) == 1:
				ProcGenCore.set_cell(protected_solid, w, h, x, y, 1)

	ProcGenCore.sanitize_solid_2x2(solid, w, h, protected_air, protected_solid)

	# 6. Place one-way platforms (dry crossings over wide basins + ruins elevation platforms)
	var platforms: Array[Dictionary] = []
	if enable_platforms:
		platforms = _generate_platforms(profile, solid, water_mask, w, h, pad_depth, basin_spans, rng)

	var one_way_grid: PackedByteArray = ProcGenCore.build_one_way_grid(w, h, platforms)
	var water_cells: Array[Vector2i] = ProcGenCore.grid_to_cells(water_mask, w, h, 1)

	# 7. Decorative tiles in BackgroundLayer (3, 0..2) on dry solid surface
	var decoratives: Array[Dictionary] = _generate_decoratives(profile, solid, water_mask, w, h, pad_depth, rng)

	# 8. Validate reachability & extract safe entity anchors
	var reach: Dictionary = ProcGenCore.validate_reachability(solid, one_way_grid, water_mask, w, h, entry_zones)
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
	reach["water_basin_count"] = basin_spans.size()

	var result: ProcGenCore.ProcGenResult = ProcGenCore.ProcGenResult.new()
	result.seed = seed
	result.generator_id = &"surface"
	result.grid_size = Vector2i(w, h)
	result.room_size_px = Vector2(float(w * ProcGenCore.TILE_SIZE), float(h * ProcGenCore.TILE_SIZE))
	result.sector = GameState.SectorId.SURFACE
	result.is_sheltered = false
	result.has_foreground = false
	result.fg_profile = BaseRoom.FGProfile.NONE
	result.solid_cells = ProcGenCore.grid_to_cells(solid, w, h, 1)
	result.one_way_platforms = platforms
	result.water_cells = water_cells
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


static func _smooth_profile(
	profile: PackedInt32Array,
	w: int,
	min_y: int,
	max_y: int,
	pad_depth: int
) -> void:
	var left_fixed: int = mini(pad_depth, w - 1)
	var right_fixed: int = maxi(0, w - pad_depth - 1)
	for _pass: int in range(4):
		for x: int in range(left_fixed + 1, right_fixed):
			var prev_y: int = profile[x - 1]
			if profile[x] > prev_y + 1:
				profile[x] = prev_y + 1
			elif profile[x] < prev_y - 1:
				profile[x] = prev_y - 1
		for x: int in range(right_fixed - 1, left_fixed, -1):
			var next_y: int = profile[x + 1]
			if profile[x] > next_y + 1:
				profile[x] = next_y + 1
			elif profile[x] < next_y - 1:
				profile[x] = next_y - 1
		for x: int in range(left_fixed + 1, right_fixed):
			profile[x] = clampi(profile[x], min_y, max_y)
	_remove_single_column_spikes(profile, w)


static func _remove_single_column_spikes(
	profile: PackedInt32Array,
	w: int,
	water_mask: PackedByteArray = PackedByteArray()
) -> void:
	var has_water: bool = (water_mask.size() >= w)
	var h: int = (water_mask.size() / w) if has_water else 0
	for _pass: int in range(3):
		var changed: bool = false
		for x: int in range(1, w - 1):
			if has_water:
				var near_water: bool = false
				for nx: int in range(x - 1, x + 2):
					for y: int in range(h):
						if ProcGenCore.get_cell(water_mask, w, h, nx, y, 0) == 1:
							near_water = true
							break
					if near_water:
						break
				if near_water:
					continue
			if profile[x] < profile[x - 1] and profile[x] < profile[x + 1]:
				profile[x] = mini(profile[x - 1], profile[x + 1])
				changed = true
		if not changed:
			break


static func _smooth_dry_around_basins(
	profile: PackedInt32Array,
	water_mask: PackedByteArray,
	w: int,
	min_y: int,
	max_y: int,
	pad_depth: int
) -> void:
	var h: int = water_mask.size() / w
	var is_basin_col: PackedByteArray = PackedByteArray()
	is_basin_col.resize(w)
	for x: int in range(w):
		var has_w: bool = false
		for y: int in range(h):
			if ProcGenCore.get_cell(water_mask, w, h, x, y, 0) == 1:
				has_w = true
				break
		is_basin_col[x] = 1 if has_w else 0

	var left_fixed: int = mini(pad_depth, w - 1)
	var right_fixed: int = maxi(0, w - pad_depth - 1)
	for _pass: int in range(6):
		for x: int in range(left_fixed + 1, right_fixed):
			if is_basin_col[x] == 1:
				continue
			# Keep 2-tile-wide basin banks locked to water surface level for 2x2 autotile solidity
			var near_basin: bool = false
			for dx: int in [-2, -1, 1, 2]:
				if x + dx >= 0 and x + dx < w and is_basin_col[x + dx] == 1:
					near_basin = true
					break
			if near_basin:
				continue
			var prev_y: int = profile[x - 1]
			if profile[x] > prev_y + 1:
				profile[x] = prev_y + 1
			elif profile[x] < prev_y - 1:
				profile[x] = prev_y - 1
		for x: int in range(right_fixed - 1, left_fixed, -1):
			if is_basin_col[x] == 1:
				continue
			var near_basin_r: bool = false
			for dx: int in [-2, -1, 1, 2]:
				if x + dx >= 0 and x + dx < w and is_basin_col[x + dx] == 1:
					near_basin_r = true
					break
			if near_basin_r:
				continue
			var next_y: int = profile[x + 1]
			if profile[x] > next_y + 1:
				profile[x] = next_y + 1
			elif profile[x] < next_y - 1:
				profile[x] = next_y - 1
		for x: int in range(left_fixed + 1, right_fixed):
			if is_basin_col[x] == 0:
				profile[x] = clampi(profile[x], min_y, max_y)


static func _carve_water_basins(
	profile: PackedInt32Array,
	water_mask: PackedByteArray,
	w: int,
	h: int,
	pad_depth: int,
	min_basins: int,
	max_basins: int,
	rng: RandomNumberGenerator
) -> Array[Vector2i]:
	var spans: Array[Vector2i] = []
	var safe_start: int = pad_depth + 3
	var safe_end: int = w - pad_depth - 4
	if safe_end - safe_start < 6:
		return spans

	var max_submerged_y: int = h - 2 # Leaves y = h-2 and y = h-1 (2 solid rows minimum)
	var water_surface_cap: int = h - 3

	# Look for natural valley candidates first
	var candidate_centers: Array[int] = []
	for x: int in range(safe_start + 3, safe_end - 3):
		if profile[x] >= profile[x - 2] and profile[x] >= profile[x + 2]:
			if candidate_centers.is_empty() or x - candidate_centers[candidate_centers.size() - 1] >= 14:
				candidate_centers.append(x)

	var target_count: int = rng.randi_range(min_basins, max_basins)
	var selected_centers: Array[int] = []
	for c: int in candidate_centers:
		if selected_centers.size() >= target_count:
			break
		selected_centers.append(c)

	# Guarantee at least min_basins deterministic depressions
	if selected_centers.size() < min_basins:
		var slot_span: int = (safe_end - safe_start) / maxi(min_basins, 1)
		for i: int in range(min_basins):
			if selected_centers.size() >= target_count:
				break
			var cx: int = clampi(
				safe_start + i * slot_span + rng.randi_range(maxi(4, slot_span / 4), maxi(5, (slot_span * 3) / 4)),
				safe_start + 3,
				safe_end - 3
			)
			var too_close: bool = false
			for existing: int in selected_centers:
				if absi(existing - cx) < 12:
					too_close = true
					break
			if not too_close:
				selected_centers.append(cx)

	selected_centers.sort()

	for cx: int in selected_centers:
		var half_w: int = rng.randi_range(2, 4)
		var bx0: int = maxi(safe_start, cx - half_w)
		var bx1: int = mini(safe_end, cx + half_w)
		if not spans.is_empty():
			var prev_span: Vector2i = spans[spans.size() - 1]
			if bx0 <= prev_span.y + 3:
				bx0 = prev_span.y + 4
		if bx1 - bx0 + 1 < 4:
			continue

		# Bank height must allow at least 1 tile of water above max_submerged_y
		var left_bank_y: int = clampi(profile[bx0 - 1], 7, water_surface_cap)
		var right_bank_y: int = clampi(profile[bx1 + 1], 7, water_surface_cap)
		var bank_y: int = maxi(left_bank_y, right_bank_y)
		# Ensure 2-tile-wide solid banks on both sides so 2x2 autotile never erodes the lip
		profile[bx0 - 1] = bank_y
		if bx0 - 2 >= safe_start - 2:
			profile[bx0 - 2] = bank_y
		profile[bx1 + 1] = bank_y
		if bx1 + 2 <= safe_end + 2:
			profile[bx1 + 2] = bank_y

		var basin_w: int = bx1 - bx0 + 1
		var sub_depths: PackedInt32Array = PackedInt32Array()
		sub_depths.resize(basin_w)
		for i: int in range(basin_w):
			var dist_edge: int = mini(i, basin_w - 1 - i)
			var d: int = 1
			if basin_w >= 6 and dist_edge >= 1:
				d = 2 if (dist_edge >= 2 or rng.randf() < 0.6) else 1
			sub_depths[i] = d
		# Remove any 1-column underwater hump (2, 1, 2 -> 2, 2, 2) so 2x2 autotile never erodes
		for i: int in range(1, basin_w - 1):
			if sub_depths[i] < sub_depths[i - 1] and sub_depths[i] < sub_depths[i + 1]:
				sub_depths[i] = mini(sub_depths[i - 1], sub_depths[i + 1])

		for i: int in range(basin_w):
			var bx: int = bx0 + i
			var floor_y: int = mini(bank_y + sub_depths[i], max_submerged_y)
			if floor_y <= bank_y:
				floor_y = bank_y + 1
			profile[bx] = floor_y
			for wy: int in range(bank_y, floor_y):
				ProcGenCore.set_cell(water_mask, w, h, bx, wy, 1)

		spans.append(Vector2i(bx0, bx1))

	return spans


static func _generate_platforms(
	profile: PackedInt32Array,
	solid: PackedByteArray,
	water_mask: PackedByteArray,
	w: int,
	h: int,
	pad_depth: int,
	basin_spans: Array[Vector2i],
	rng: RandomNumberGenerator
) -> Array[Dictionary]:
	var platforms: Array[Dictionary] = []
	var one_way_occ: PackedByteArray = ProcGenCore.make_grid(w, h, 0)

	# 1. Dry crossings over basins wider than 3 tiles (guarantee every horizontal gap <= 2 empty tiles)
	for span: Vector2i in basin_spans:
		var bx0: int = span.x
		var bx1: int = span.y
		var bw: int = bx1 - bx0 + 1
		if bw <= 3:
			continue
		var bank_y: int = mini(profile[bx0 - 1], profile[bx1 + 1])
		var plat_y: int = maxi(2, bank_y - 2)
		if bw == 4:
			_try_append_platform(platforms, solid, water_mask, one_way_occ, w, h, bx0 + 1, plat_y, 2)
		elif bw == 5:
			_try_append_platform(platforms, solid, water_mask, one_way_occ, w, h, bx0 + 1, plat_y, 3)
		else:
			var cur_x: int = bx0 + 1
			while cur_x <= bx1 - 1:
				var rem: int = bx1 - cur_x
				if rem <= 3:
					var final_w: int = clampi(rem, 2, 3)
					var final_x: int = mini(cur_x, bx1 - final_w + 1)
					_try_append_platform(platforms, solid, water_mask, one_way_occ, w, h, final_x, plat_y, final_w)
					break
				_try_append_platform(platforms, solid, water_mask, one_way_occ, w, h, cur_x, plat_y, 2)
				cur_x += 4

	# 2. Extra ruined rebar platforms above dry terrain for verticality
	var extra_budget: int = rng.randi_range(2, 4)
	var x_cursor: int = pad_depth + 4
	while extra_budget > 0 and x_cursor < w - pad_depth - 8:
		var pw: int = rng.randi_range(3, 5)
		var local_ground: int = profile[x_cursor]
		for dx: int in range(pw):
			local_ground = mini(local_ground, profile[x_cursor + dx])
		var plat_y: int = local_ground - rng.randi_range(2, 3)
		if plat_y >= 3 and _can_place_platform(solid, water_mask, one_way_occ, w, h, x_cursor, plat_y, pw):
			var over_water: bool = false
			for dx: int in range(pw):
				if ProcGenCore.get_cell(water_mask, w, h, x_cursor + dx, local_ground, 0) == 1:
					over_water = true
					break
			if not over_water:
				platforms.append({"start": Vector2i(x_cursor, plat_y), "width": pw})
				for dx: int in range(pw):
					ProcGenCore.set_cell(one_way_occ, w, h, x_cursor + dx, plat_y, 1)
				extra_budget -= 1
		x_cursor += rng.randi_range(10, 16)

	return platforms


static func _try_append_platform(
	platforms: Array[Dictionary],
	solid: PackedByteArray,
	water_mask: PackedByteArray,
	one_way_occ: PackedByteArray,
	w: int,
	h: int,
	px: int,
	py: int,
	pw: int
) -> void:
	if pw >= 2 and _can_place_platform(solid, water_mask, one_way_occ, w, h, px, py, pw):
		platforms.append({"start": Vector2i(px, py), "width": pw})
		for dx: int in range(pw):
			ProcGenCore.set_cell(one_way_occ, w, h, px + dx, py, 1)


static func _can_place_platform(
	solid: PackedByteArray,
	water_mask: PackedByteArray,
	one_way_occ: PackedByteArray,
	w: int,
	h: int,
	px: int,
	py: int,
	pw: int
) -> bool:
	if py < 2 or py >= h - 2:
		return false
	for dx: int in range(-1, pw + 1):
		var cx: int = px + dx
		if cx < 1 or cx >= w - 1:
			return false
		if dx >= 0 and dx < pw:
			if ProcGenCore.get_cell(solid, w, h, cx, py, 1) == 1:
				return false
			if ProcGenCore.get_cell(solid, w, h, cx, py - 1, 1) == 1:
				return false
			if ProcGenCore.get_cell(solid, w, h, cx, py - 2, 1) == 1:
				return false
			if ProcGenCore.get_cell(water_mask, w, h, cx, py, 0) == 1:
				return false
			if ProcGenCore.get_cell(one_way_occ, w, h, cx, py, 0) == 1:
				return false
	return true


static func _generate_decoratives(
	profile: PackedInt32Array,
	solid: PackedByteArray,
	water_mask: PackedByteArray,
	w: int,
	h: int,
	pad_depth: int,
	rng: RandomNumberGenerator
) -> Array[Dictionary]:
	var decos: Array[Dictionary] = []
	var x: int = pad_depth + 2
	while x < w - pad_depth - 2:
		if rng.randf() < 0.25:
			var gy: int = profile[x] - 1
			if (
				gy >= 2
				and ProcGenCore.get_cell(solid, w, h, x, gy, 1) == 0
				and ProcGenCore.get_cell(solid, w, h, x, gy + 1, 0) == 1
				and ProcGenCore.get_cell(water_mask, w, h, x, gy, 0) == 0
			):
				decos.append({
					"cell": Vector2i(x, gy),
					"deco_row": rng.randi_range(0, 2),
				})
				x += 3
				continue
		x += 1
	return decos
