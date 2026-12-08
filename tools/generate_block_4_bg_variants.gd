extends SceneTree

# Block 4 Refinement — Authorial 8-bit BG/MG Variants Generator (Godot Headless)
# Produces 432x240 lossless PNGs strictly within each sector's official palette:
#   - Vertically & horizontally seamless interior/tall sprites (eliminates vertical horizon seams):
#       sector1_tall_bg.png, sector1_tall_mg.png
#       sector2_interior_bg.png, sector2_interior_mg.png
#   - Distinct horizontal room variants (reduces visual repetition across adjacent rooms):
#       sector1_bg_v2.png, sector1_mg_v2.png
#       sector2_bg_v2.png, sector2_mg_v2.png
#       sector2_bg_v3.png, sector2_mg_v3.png
#       sector3_bg_v2.png, sector3_mg_v2.png

const BG_DIR: String = "res://assets/backgrounds"
const W: int = 432
const H: int = 240
const CLEAR: Color = Color(0.0, 0.0, 0.0, 0.0)

# Sector 1 Underground palette (#141A21 base)
const S1_DEEP: Color = Color("#0F141A")
const S1_BG: Color = Color("#141A21")
const S1_MID: Color = Color("#1C2530")
const S1_LIGHT: Color = Color("#273443")
const S1_RIM: Color = Color("#3A4D61")
const S1_SIL: Color = Color("#0A0E13")

# Sector 2 Surface / Ruins palette (#6A777A overcast + olive-slate ruins)
const S2_SKY_TOP: Color = Color("#637074")
const S2_SKY_MID: Color = Color("#717F82")
const S2_SKY_LOW: Color = Color("#828F90")
const S2_DIST: Color = Color("#4E5B5E")
const S2_MID: Color = Color("#394346")
const S2_DARK: Color = Color("#242B2D")
const S2_SIL: Color = Color("#14191B")
const S2_INT_DEEP: Color = Color("#192022")
const S2_INT_BG: Color = Color("#232C2F")
const S2_INT_MID: Color = Color("#313D40")
const S2_INT_LIGHT: Color = Color("#425053")
const S2_INT_RIM: Color = Color("#576669")

# Sector 3 Bunker palette (#161B1F / #232B31 / #4A565E / #E5A93C)
const S3_DEEP: Color = Color("#11161A")
const S3_BG: Color = Color("#161B1F")
const S3_MID: Color = Color("#232B31")
const S3_LIGHT: Color = Color("#344049")
const S3_RIM: Color = Color("#4A565E")
const S3_AMBER: Color = Color("#E5A93C")
const S3_AMBER_DIM: Color = Color("#7A5922")


func _init() -> void:
	var abs_dir: String = ProjectSettings.globalize_path(BG_DIR)
	DirAccess.make_dir_recursive_absolute(abs_dir)

	var outputs: Dictionary = {
		"sector1_tall_bg.png": _build_s1_tall_bg(),
		"sector1_tall_mg.png": _build_s1_tall_mg(),
		"sector1_bg_v2.png": _build_s1_bg_v2(),
		"sector1_mg_v2.png": _build_s1_mg_v2(),
		"sector2_interior_bg.png": _build_s2_interior_bg(),
		"sector2_interior_mg.png": _build_s2_interior_mg(),
		"sector2_bg_v2.png": _build_s2_bg_v2(),
		"sector2_mg_v2.png": _build_s2_mg_v2(),
		"sector2_bg_v3.png": _build_s2_bg_v3(),
		"sector2_mg_v3.png": _build_s2_mg_v3(),
		"sector3_bg_v2.png": _build_s3_bg_v2(),
		"sector3_mg_v2.png": _build_s3_mg_v2(),
	}

	for fname: String in outputs.keys():
		var img: Image = outputs[fname] as Image
		var full_path: String = "%s/%s" % [abs_dir, fname]
		var err: Error = img.save_png(full_path)
		if err != OK:
			push_error("Failed to save %s: %d" % [fname, err])
			quit(1)
			return

	print("Generated %d Block 4 BG/MG variants cleanly." % outputs.size())
	quit(0)


func _canvas(fill_col: Color) -> Image:
	var img: Image = Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(fill_col)
	return img


func _px(img: Image, x: int, y: int, col: Color, wrap_x: bool = true, wrap_y: bool = false) -> void:
	var rx: int = posmod(x, W) if wrap_x else x
	var ry: int = posmod(y, H) if wrap_y else y
	if rx < 0 or rx >= W or ry < 0 or ry >= H:
		return
	img.set_pixel(rx, ry, col)


func _rect(img: Image, x0: int, y0: int, rw: int, rh: int, col: Color, wrap_x: bool = true, wrap_y: bool = false) -> void:
	for y: int in range(y0, y0 + rh):
		for x: int in range(x0, x0 + rw):
			_px(img, x, y, col, wrap_x, wrap_y)


# ==============================================================================
# SECTOR 1 — TALL SHAFT (SEAMLESS IN X & Y) + HORIZONTAL VARIANT 2
# ==============================================================================

func _build_s1_tall_bg() -> Image:
	var img: Image = _canvas(S1_BG)
	# Subtle vertical rock/concrete ribs & horizontal joint lines (periodic in both X and Y)
	for y: int in range(H):
		var ty: float = TAU * float(y) / float(H)
		for x: int in range(W):
			var tx: float = TAU * float(x) / float(W)
			var wave: float = sin(tx * 4.0 + sin(ty * 2.0) * 0.5) + cos(ty * 3.0) * 0.4
			if wave > 0.65:
				_px(img, x, y, S1_MID, true, true)
			elif wave < -0.75:
				_px(img, x, y, S1_DEEP, true, true)

	# Periodic concrete shaft bulkheads every 108px horizontally & 80px vertically
	for x_col: int in [16, 124, 232, 340]:
		_rect(img, x_col, 0, 18, H, S1_DEEP, true, true)
		_rect(img, x_col + 2, 0, 14, H, S1_MID, true, true)
		_rect(img, x_col + 15, 0, 1, H, S1_LIGHT, true, true)
		for y_bolt: int in range(12, H, 24):
			_rect(img, x_col + 5, y_bolt, 6, 3, S1_LIGHT, true, true)

	for y_beam: int in [0, 80, 160]:
		_rect(img, 0, y_beam, W, 10, S1_DEEP, true, true)
		_rect(img, 0, y_beam + 2, W, 6, S1_MID, true, true)
		_rect(img, 0, y_beam + 2, W, 1, S1_LIGHT, true, true)

	# Recessed square vent grates
	for x_vent: int in [64, 172, 280, 388]:
		for y_vent: int in [32, 112, 192]:
			_rect(img, x_vent, y_vent, 28, 22, S1_DEEP, true, true)
			for slat: int in range(3, 20, 4):
				_rect(img, x_vent + 3, y_vent + slat, 22, 2, S1_MID, true, true)

	return img


func _build_s1_tall_mg() -> Image:
	var img: Image = _canvas(CLEAR)
	# Vertical utility pipe bundles & cross-braces (periodic in X and Y, airy center)
	for x_pipe: int in [36, 180, 324]:
		_rect(img, x_pipe, 0, 8, H, S1_SIL, true, true)
		_rect(img, x_pipe + 2, 0, 4, H, S1_MID, true, true)
		_rect(img, x_pipe + 5, 0, 1, H, S1_RIM, true, true)
		_rect(img, x_pipe + 11, 0, 5, H, S1_SIL, true, true)
		_rect(img, x_pipe + 12, 0, 2, H, S1_LIGHT, true, true)
		for y_collar: int in [20, 100, 180]:
			_rect(img, x_pipe - 2, y_collar, 20, 6, S1_SIL, true, true)
			_rect(img, x_pipe - 1, y_collar + 1, 18, 2, S1_LIGHT, true, true)

	# Periodic diagonal truss struts every 120px vertically
	for y_base: int in [48, 168]:
		_rect(img, 0, y_base, W, 5, S1_SIL, true, true)
		_rect(img, 0, y_base + 1, W, 1, S1_LIGHT, true, true)
		for x_strut: int in range(0, W, 72):
			for step: int in range(18):
				_px(img, x_strut + step, y_base + 5 + step, S1_SIL, true, true)
				_px(img, x_strut + step + 1, y_base + 5 + step, S1_MID, true, true)
				_px(img, x_strut + 36 - step, y_base + 5 + step, S1_SIL, true, true)
	return img


func _build_s1_bg_v2() -> Image:
	var img: Image = _canvas(S1_BG)
	# Underground vaulted cave gallery with distant concrete arches
	for x: int in range(W):
		var tx: float = TAU * float(x) / float(W)
		var ceil_y: int = int(round(34.0 + 10.0 * sin(tx * 3.0) + 5.0 * cos(tx * 7.0)))
		var floor_y: int = int(round(202.0 + 8.0 * cos(tx * 2.0 + 1.1)))
		for y: int in range(0, ceil_y):
			_px(img, x, y, S1_DEEP)
		for y: int in range(floor_y, H):
			_px(img, x, y, S1_DEEP)

	# Distant vaulted ribs (4 arches across 432px)
	for arch_idx: int in range(4):
		var ax: int = arch_idx * 108
		_rect(img, ax, 24, 16, 192, S1_MID)
		_rect(img, ax + 14, 24, 2, 192, S1_LIGHT)
		_rect(img, ax + 24, 72, 60, 48, S1_DEEP)
		for bar_x: int in range(ax + 32, ax + 82, 10):
			_rect(img, bar_x, 72, 2, 48, S1_MID)
		# Horizontal conduit bank
		_rect(img, ax, 146, 108, 6, S1_LIGHT)
		_rect(img, ax, 152, 108, 4, S1_DEEP)
	return img


func _build_s1_mg_v2() -> Image:
	var img: Image = _canvas(CLEAR)
	# Silhouette underground catwalk & vertical cable columns
	_rect(img, 0, 178, W, 8, S1_SIL)
	_rect(img, 0, 178, W, 2, S1_LIGHT)
	for x_post: int in range(20, W, 54):
		_rect(img, x_post, 164, 3, 16, S1_SIL)
		_rect(img, x_post, 186, 6, 54, S1_SIL)
		_rect(img, x_post + 4, 186, 1, 54, S1_MID)
	_rect(img, 0, 164, W, 2, S1_MID)

	# Overhead hanging conduit loops
	for x: int in range(W):
		var t: float = TAU * float(x) / float(W)
		var cy: int = int(round(36.0 + 16.0 * absf(sin(t * 2.0))))
		_px(img, x, cy, S1_SIL)
		_px(img, x, cy + 1, S1_MID)
	for x_col: int in [108, 324]:
		_rect(img, x_col, 0, 14, H, S1_SIL)
		_rect(img, x_col + 11, 0, 2, H, S1_MID)
	return img


# ==============================================================================
# SECTOR 2 — RUINS INTERIOR (SEAMLESS IN X & Y, ZERO SKY SEAM) + SURFACE V2 & V3
# ==============================================================================

func _build_s2_interior_bg() -> Image:
	var img: Image = _canvas(S2_INT_BG)
	# Subterranean ruined masonry / cavernous concrete chamber (periodic in X and Y)
	for y: int in range(H):
		for x: int in range(W):
			var brick_row: int = (y / 20)
			var brick_off: int = (brick_row % 2) * 24
			if y % 20 == 0 or (x + brick_off) % 48 == 0:
				_px(img, x, y, S2_INT_DEEP, true, true)
			elif ((x / 12 + y / 10) % 7 == 0) and ((x + y) % 3 == 0):
				_px(img, x, y, S2_INT_MID, true, true)

	# Massive recessed structural columns (periodic in X and Y)
	for x_col: int in [24, 168, 312]:
		_rect(img, x_col, 0, 26, H, S2_INT_DEEP, true, true)
		_rect(img, x_col + 3, 0, 20, H, S2_INT_MID, true, true)
		_rect(img, x_col + 21, 0, 2, H, S2_INT_LIGHT, true, true)
		# Fractured horizontal bands
		for y_band: int in [0, 120]:
			_rect(img, x_col - 4, y_band, 34, 14, S2_INT_DEEP, true, true)
			_rect(img, x_col - 2, y_band + 2, 30, 8, S2_INT_LIGHT, true, true)

	# Arched background openings (dim interior depth, never bright sky!)
	for x_arch: int in [72, 216, 360]:
		for y_arch: int in [24, 144]:
			_rect(img, x_arch, y_arch + 12, 72, 76, S2_INT_DEEP, true, true)
			for dy: int in range(12):
				var inset: int = 12 - dy
				_rect(img, x_arch + inset, y_arch + dy, 72 - inset * 2, 1, S2_INT_DEEP, true, true)
			# Subtle distant rubble rib inside alcove
			_rect(img, x_arch + 14, y_arch + 28, 8, 60, S2_INT_BG, true, true)
			_rect(img, x_arch + 48, y_arch + 36, 10, 52, S2_INT_BG, true, true)

	return img


func _build_s2_interior_mg() -> Image:
	var img: Image = _canvas(CLEAR)
	# Midground broken ruined pillars, steel trusses & hanging rebar (periodic in X and Y)
	for x_pil: int in [12, 228]:
		_rect(img, x_pil, 0, 16, H, S2_SIL, true, true)
		_rect(img, x_pil + 13, 0, 2, H, S2_INT_MID, true, true)
		# Cracked concrete notches along pillar
		for y_notch: int in [34, 154]:
			_rect(img, x_pil + 12, y_notch, 6, 16, S2_INT_BG, true, true)

	# Horizontal shattered concrete girders every 120px vertically (with gaps so it's airy)
	for y_girder: int in [56, 176]:
		_rect(img, 0, y_girder, 140, 8, S2_SIL, true, true)
		_rect(img, 0, y_girder, 140, 2, S2_INT_MID, true, true)
		_rect(img, 200, y_girder, 180, 8, S2_SIL, true, true)
		_rect(img, 200, y_girder, 180, 2, S2_INT_MID, true, true)
		# Exposed rebar rods sticking out of girder breaks
		for r_off: int in [2, 5]:
			_rect(img, 140, y_girder + r_off, 18, 1, S2_INT_LIGHT, true, true)
			_rect(img, 184, y_girder + r_off, 16, 1, S2_INT_LIGHT, true, true)
			_rect(img, 380, y_girder + r_off, 14, 1, S2_INT_LIGHT, true, true)

	# Vertical hanging cables (periodic in Y)
	for x_cab: int in [96, 288, 396]:
		for y: int in range(H):
			var sway: int = int(round(3.0 * sin(TAU * float(y) / float(H) + float(x_cab) * 0.05)))
			_px(img, x_cab + sway, y, S2_SIL, true, true)

	return img


func _build_s2_bg_v2() -> Image:
	var img: Image = _canvas(S2_SKY_MID)
	# Overcast sky gradient (matches sector2_bg.png tone)
	for y: int in range(H):
		var col: Color = S2_SKY_TOP if y < 60 else (S2_SKY_MID if y < 126 else S2_SKY_LOW)
		_rect(img, 0, y, W, 1, col)

	# Distant ruined domes & collapsed bridge silhouettes
	var towers: Array[Array] = [
		[18, 108, 44, 132],
		[84, 90, 32, 150],
		[144, 122, 58, 118],
		[228, 76, 38, 164],
		[296, 112, 48, 128],
		[366, 98, 46, 142],
	]
	for t: Array in towers:
		var tx: int = int(t[0])
		var ty: int = int(t[1])
		var tw: int = int(t[2])
		var th: int = int(t[3])
		_rect(img, tx, ty, tw, th, S2_DIST)
		# Jagged broken roofline
		for dx: int in range(0, tw, 6):
			var dip: int = (dx * 5 + tx) % 11
			_rect(img, tx + dx, ty, 5, dip, S2_SKY_MID)
		# Tiny blown-out window slots
		for wy: int in range(ty + 18, H - 40, 12):
			for wx: int in range(tx + 6, tx + tw - 8, 9):
				_rect(img, wx, wy, 4, 5, S2_SKY_LOW)

	# Distant collapsed suspension bridge deck across y=162..170
	_rect(img, 0, 162, W, 6, S2_DIST)
	for px: int in [56, 196, 336]:
		_rect(img, px, 110, 8, 130, S2_DIST)
		for s: int in range(44):
			_px(img, px + 8 + s, 118 + s, S2_DIST)
			_px(img, px - s, 118 + s, S2_DIST)

	# Low horizon fog band
	_rect(img, 0, 196, W, 44, S2_MID)
	return img


func _build_s2_mg_v2() -> Image:
	var img: Image = _canvas(CLEAR)
	# Midground ruined overpass piers & tilted industrial crane
	_rect(img, 0, 178, W, 62, S2_SIL)
	for x: int in range(W):
		var ridge: int = int(round(176.0 + 7.0 * sin(TAU * float(x) / float(W) * 3.0)))
		_rect(img, x, ridge, 1, H - ridge, S2_DARK)
		_rect(img, x, ridge + 6, 1, H - (ridge + 6), S2_SIL)

	# Tilted ruin apartment block left-center
	_rect(img, 42, 82, 66, 120, S2_DARK)
	_rect(img, 48, 88, 54, 114, S2_SIL)
	for wy: int in range(96, 170, 14):
		for wx: int in range(54, 96, 12):
			_rect(img, wx, wy, 6, 7, S2_MID)

	# Broken crane lattice tower on right
	_rect(img, 290, 52, 16, 144, S2_SIL)
	for y_brace: int in range(56, 180, 14):
		_rect(img, 292, y_brace, 12, 2, S2_DARK)
	# Angled crane boom
	for step: int in range(92):
		var bx: int = 232 + step
		var by: int = 72 - (step / 4)
		_rect(img, bx, by, 2, 6, S2_SIL)
		if step % 8 == 0:
			_rect(img, bx, by + 1, 2, 4, S2_MID)
	return img


func _build_s2_bg_v3() -> Image:
	var img: Image = _canvas(S2_SKY_MID)
	for y: int in range(H):
		var col: Color = S2_SKY_TOP if y < 68 else (S2_SKY_MID if y < 134 else S2_SKY_LOW)
		_rect(img, 0, y, W, 1, col)

	# Distant industrial silos & radio antenna array
	for sx: int in [32, 76, 120, 260, 304]:
		var sh: int = 92 + ((sx * 13) % 36)
		_rect(img, sx, H - sh, 32, sh, S2_DIST)
		_rect(img, sx + 4, H - sh - 6, 24, 6, S2_DIST)
		_rect(img, sx + 2, H - sh, 3, sh, S2_MID)

	# Tall distant radio spires
	for rx: int in [192, 376]:
		_rect(img, rx, 34, 4, 206, S2_DIST)
		_rect(img, rx - 10, 56, 24, 2, S2_DIST)
		_rect(img, rx - 16, 86, 36, 2, S2_DIST)
		_rect(img, rx - 22, 122, 48, 2, S2_DIST)

	_rect(img, 0, 198, W, 42, S2_MID)
	return img


func _build_s2_mg_v3() -> Image:
	var img: Image = _canvas(CLEAR)
	# Ruined highway viaduct arches across midground
	_rect(img, 0, 184, W, 56, S2_SIL)
	_rect(img, 0, 128, 176, 12, S2_DARK)
	_rect(img, 0, 134, 176, 6, S2_SIL)
	_rect(img, 224, 128, 208, 12, S2_DARK)
	_rect(img, 224, 134, 208, 6, S2_SIL)
	for pier_x: int in [28, 132, 248, 364]:
		_rect(img, pier_x, 136, 18, 64, S2_SIL)
		_rect(img, pier_x + 15, 136, 2, 64, S2_MID)

	# Rebar jutting from broken highway gap (x=176..224)
	for ry: int in [131, 135, 138]:
		_rect(img, 176, ry, 14, 1, S2_MID)
		_rect(img, 210, ry, 14, 1, S2_MID)

	# Ruined billboard frame at left
	_rect(img, 62, 68, 4, 62, S2_SIL)
	_rect(img, 114, 68, 4, 62, S2_SIL)
	_rect(img, 54, 68, 72, 34, S2_DARK)
	_rect(img, 58, 72, 64, 26, S2_SIL)
	return img


# ==============================================================================
# SECTOR 3 — BUNKER SERVER/REACTOR VARIANT 2 (SEAMLESS IN X)
# ==============================================================================

func _build_s3_bg_v2() -> Image:
	var img: Image = _canvas(S3_BG)
	# Armored bulkhead wall panels with amber telemetry conduits
	for x_panel: int in range(0, W, 72):
		_rect(img, x_panel, 0, 70, H, S3_MID)
		_rect(img, x_panel + 70, 0, 2, H, S3_DEEP)
		_rect(img, x_panel + 2, 28, 66, 184, S3_BG)
		# Server rack louver bays
		for bay_y: int in [44, 96, 148]:
			_rect(img, x_panel + 10, bay_y, 50, 38, S3_DEEP)
			for slit: int in range(4, 34, 6):
				_rect(img, x_panel + 14, bay_y + slit, 42, 2, S3_MID)
			# Subtle amber status LEDs
			_rect(img, x_panel + 52, bay_y + 4, 4, 2, S3_AMBER)
			_rect(img, x_panel + 46, bay_y + 4, 4, 2, S3_AMBER_DIM)

	# Top & bottom hazard stripe rails
	_rect(img, 0, 18, W, 6, S3_LIGHT)
	_rect(img, 0, 216, W, 6, S3_LIGHT)
	for hx: int in range(0, W, 24):
		_rect(img, hx, 217, 10, 4, S3_AMBER_DIM)
	return img


func _build_s3_mg_v2() -> Image:
	var img: Image = _canvas(CLEAR)
	# Midground bunker glass-framed support columns & overhead cable trays
	_rect(img, 0, 22, W, 8, S3_DEEP)
	_rect(img, 0, 28, W, 2, S3_RIM)
	for x_col: int in [48, 192, 336]:
		_rect(img, x_col, 0, 18, H, S3_DEEP)
		_rect(img, x_col + 2, 0, 14, H, S3_MID)
		_rect(img, x_col + 14, 0, 2, H, S3_RIM)
		_rect(img, x_col + 5, 106, 8, 28, S3_LIGHT)
		_rect(img, x_col + 6, 110, 6, 3, S3_AMBER)
	return img
