extends SceneTree

# Block 2.4 — Habitantes de Alpha-5 (Mobs) Modular Pixel-Art Generator (Godot Headless)
#
# Generates:
# - 10 Small Mob sheets (16x16 per cell, 64x48 = 4 cols x 3 rows: idle, flee, hide):
#     res://assets/sprites/mobs/mob_small_head_01..05.png
#     res://assets/sprites/mobs/mob_small_body_01..05.png
# - 10 Medium Mob sheets (32x32 per cell, 128x128 = 4 cols x 4 rows: idle, retreat, attack_melee, attack_ranged):
#     res://assets/sprites/mobs/mob_medium_head_01..05.png
#     res://assets/sprites/mobs/mob_medium_body_01..05.png
# - 1 Gradient Ramp LUT (5x20 RGBA8):
#     res://assets/sprites/mobs/mob_gradient_ramps.png
#     Rows 0..9:  10 pastel/vibrant gradient ramps for Small Mobs
#     Rows 10..19: Same 10 gradient ramps, darker / less pastel for Medium Mobs

const OUT_DIR: String = "res://assets/sprites/mobs"
const PREVIEW_PATH: String = "C:/Users/pedro/.gemini/antigravity/brain/ceea4ecd-c4e0-40d8-b606-9ccc237f1ea3/scratch/mob_preview_sheet.png"

# Luminance palette constants (grayscale encoded for shader ramp remapping)
const COL_TRANSPARENT: Color = Color(0.0, 0.0, 0.0, 0.0)
const COL_PUPIL: Color = Color8(8, 8, 8, 255)         # Near-black pupils / deep mouth
const COL_OUTLINE: Color = Color8(28, 28, 28, 255)    # Ramp stop 0: dark outline
const COL_SHADOW: Color = Color8(78, 78, 78, 255)     # Ramp stop 1: shadow / AI noise crevices
const COL_MID: Color = Color8(136, 136, 136, 255)     # Ramp stop 2: primary fur/feathers
const COL_LIGHT: Color = Color8(196, 196, 196, 255)   # Ramp stop 3: belly / crest / ornament
const COL_ACCENT: Color = Color8(238, 238, 238, 255)  # Ramp stop 4: shocking accent / spikes
const COL_WHITE: Color = Color8(255, 255, 255, 255)   # Crisp white shock-eye sclera / fang glint

# 10 predefined Small Mob gradient ramps (pastel/vibrant, 5 stops: outline, shadow, mid, light, accent)
const SMALL_RAMPS: Array = [
	# 0: Mint Acid / Toxic Lime
	["#1A3B28", "#4AA868", "#8CE6A2", "#CFFAC0", "#F0FF9E"],
	# 1: Coral Peach / Apricot
	["#4A1F24", "#C95E55", "#FF9382", "#FFC9A6", "#FFF0C2"],
	# 2: Bubblegum Magenta / Rebel Pink
	["#421636", "#BF4B94", "#FF7ECA", "#FFBCE6", "#FFF0FA"],
	# 3: Sky Cyan / Electric Aqua
	["#133447", "#3898BD", "#70E0FF", "#B8F5FF", "#E8FFFF"],
	# 4: Lavender Lilac / Periwinkle
	["#2A1C4A", "#7A5CC4", "#B694FF", "#DFC9FF", "#F5EDFF"],
	# 5: Lemon Canary / Sunny Pastel
	["#473412", "#C99B32", "#FFE066", "#FFF2A6", "#FFFCE0"],
	# 6: Flamingo Sunset (Magenta -> Peach)
	["#45182E", "#C44D7C", "#FF85A6", "#FFC08A", "#FFEAA8"],
	# 7: Aurora Reef (Seafoam -> Lavender)
	["#16383B", "#3BA89A", "#78E8C8", "#B3D4FF", "#E3C2FF"],
	# 8: Cherry Berry / Strawberry
	["#471525", "#C44564", "#FF7393", "#FFB3C6", "#FFE3EB"],
	# 9: Pistachio Cream / Soft Jade
	["#1D3B26", "#5DA862", "#9EEB94", "#C9FAD6", "#E3FFF7"],
]

# Same 10 hue families for Medium Mobs — darker, deeper, less pastel!
const MEDIUM_RAMPS: Array = [
	# 0: Deep Viridian / Acid Moss
	["#0D1F15", "#1E5233", "#368C4E", "#6BB34A", "#A8D63C"],
	# 1: Burnt Crimson / Terracotta Rust
	["#260E10", "#6E2320", "#B54132", "#D97538", "#EBA946"],
	# 2: Deep Plum / Electric Fuchsia
	["#240A1D", "#66174B", "#AD2678", "#D6499A", "#EB80BE"],
	# 3: Abyssal Ocean / Deep Cyan
	["#091B26", "#144963", "#1F7C9E", "#38ACC7", "#6ED4E3"],
	# 4: Void Indigo / Royal Violet
	["#160E29", "#3B206E", "#6338AD", "#8A5CD4", "#B08AE8"],
	# 5: Dark Ochre / Burnished Amber
	["#261A08", "#6B470D", "#AD7517", "#D49D28", "#EBC44D"],
	# 6: Wine -> Burnt Orange Sunset
	["#260B18", "#6B1B3B", "#AD2F58", "#CF6425", "#E89B3C"],
	# 7: Deep Petrol -> Royal Purple Aurora
	["#0B2124", "#175752", "#268777", "#535CB5", "#8B54C9"],
	# 8: Dark Garnet / Blood Rose
	["#260912", "#691529", "#A82442", "#CF4664", "#E67A92"],
	# 9: Forest Moss / Slate Jade
	["#0E2114", "#26572B", "#428744", "#459C79", "#6EC4A8"],
]


class PixelCanvas:
	var w: int
	var h: int
	var img: Image

	func _init(width: int, height: int) -> void:
		w = width
		h = height
		img = Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
		img.fill(COL_TRANSPARENT)

	func pset(x: int, y: int, col: Color) -> void:
		if x >= 0 and x < w and y >= 0 and y < h:
			img.set_pixel(x, y, col)

	func pget(x: int, y: int) -> Color:
		if x >= 0 and x < w and y >= 0 and y < h:
			return img.get_pixel(x, y)
		return COL_TRANSPARENT

	func prect(x0: int, y0: int, x1: int, y1: int, col: Color) -> void:
		var min_x: int = mini(x0, x1)
		var max_x: int = maxi(x0, x1)
		var min_y: int = mini(y0, y1)
		var max_y: int = maxi(y0, y1)
		for y: int in range(min_y, max_y + 1):
			for x: int in range(min_x, max_x + 1):
				pset(x, y, col)

	func pellipse(cx: float, cy: float, rx: float, ry: float, col: Color) -> void:
		if rx <= 0.0 or ry <= 0.0:
			return
		var y_start: int = int(floor(cy - ry - 1.0))
		var y_end: int = int(ceil(cy + ry + 1.0))
		var x_start: int = int(floor(cx - rx - 1.0))
		var x_end: int = int(ceil(cx + rx + 1.0))
		for y: int in range(y_start, y_end + 1):
			for x: int in range(x_start, x_end + 1):
				var dx: float = (float(x) - cx) / rx
				var dy: float = (float(y) - cy) / ry
				if dx * dx + dy * dy <= 1.0:
					pset(x, y, col)

	func pline(x0: int, y0: int, x1: int, y1: int, col: Color) -> void:
		var dx: int = absi(x1 - x0)
		var dy: int = -absi(y1 - y0)
		var sx: int = 1 if x0 < x1 else -1
		var sy: int = 1 if y0 < y1 else -1
		var err: int = dx + dy
		var x: int = x0
		var y: int = y0
		while true:
			pset(x, y, col)
			if x == x1 and y == y1:
				break
			var e2: int = 2 * err
			if e2 >= dy:
				err += dy
				x += sx
			if e2 <= dx:
				err += dx
				y += sy

	func add_outline(outline_col: Color = COL_OUTLINE) -> void:
		var coords: Array[Vector2i] = []
		for y: int in range(h):
			for x: int in range(w):
				if pget(x, y).a > 0.01:
					continue
				if (
					pget(x - 1, y).a > 0.01
					or pget(x + 1, y).a > 0.01
					or pget(x, y - 1).a > 0.01
					or pget(x, y + 1).a > 0.01
				):
					coords.append(Vector2i(x, y))
		for pt: Vector2i in coords:
			pset(pt.x, pt.y, outline_col)

	func stamp_noise_slop(
		seed_val: int,
		x0: int,
		y0: int,
		x1: int,
		y1: int,
		density: float = 0.30,
		cols: Array[Color] = [COL_SHADOW, COL_LIGHT, COL_ACCENT]
	) -> void:
		var threshold: int = int(density * 100.0)
		for y: int in range(maxi(0, y0), mini(h - 1, y1) + 1):
			for x: int in range(maxi(0, x0), mini(w - 1, x1) + 1):
				var cur: Color = pget(x, y)
				if cur.a < 0.5:
					continue
				var lum: int = int(round(cur.r * 255.0))
				if lum != 78 and lum != 136 and lum != 196:
					continue
				var hval: int = ((x * 73856093) ^ (y * 19349663) ^ (seed_val * 83492791)) & 0xFFFF
				if (hval % 100) < threshold:
					pset(x, y, cols[(hval >> 5) % cols.size()])


func _init() -> void:
	call_deferred(&"_run")


func _run() -> void:
	var abs_out: String = ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(abs_out)

	_build_ramp_lut()

	var small_anims: Array[String] = ["idle", "flee", "hide"]
	var medium_anims: Array[String] = ["idle", "retreat", "attack_melee", "attack_ranged"]

	for v: int in range(1, 6):
		_save_sheet(16, small_anims, true, true, v, "%s/mob_small_head_0%d.png" % [OUT_DIR, v])
		_save_sheet(16, small_anims, true, false, v, "%s/mob_small_body_0%d.png" % [OUT_DIR, v])
		_save_sheet(32, medium_anims, false, true, v, "%s/mob_medium_head_0%d.png" % [OUT_DIR, v])
		_save_sheet(32, medium_anims, false, false, v, "%s/mob_medium_body_0%d.png" % [OUT_DIR, v])

	_build_visual_preview_sheet()
	print("ALL_BLOCK2_4_SPRITES_GENERATED")
	quit(0)


func _build_ramp_lut() -> void:
	var lut: Image = Image.create_empty(5, 20, false, Image.FORMAT_RGBA8)
	for r: int in range(10):
		var small_stops: Array = SMALL_RAMPS[r]
		var med_stops: Array = MEDIUM_RAMPS[r]
		for c_idx: int in range(5):
			lut.set_pixel(c_idx, r, Color(String(small_stops[c_idx])))
			lut.set_pixel(c_idx, 10 + r, Color(String(med_stops[c_idx])))
	var abs_lut: String = ProjectSettings.globalize_path("%s/mob_gradient_ramps.png" % OUT_DIR)
	var err: Error = lut.save_png(abs_lut)
	assert(err == OK, "Failed saving mob_gradient_ramps.png")
	print("Generated mob_gradient_ramps.png (5x20)")


func _save_sheet(
	cell_size: int,
	anims: Array[String],
	is_small: bool,
	is_head: bool,
	variant: int,
	res_path: String
) -> void:
	var cols: int = 4
	var rows: int = anims.size()
	var sheet: Image = Image.create_empty(cols * cell_size, rows * cell_size, false, Image.FORMAT_RGBA8)
	sheet.fill(COL_TRANSPARENT)

	for r: int in range(rows):
		var anim_name: String = anims[r]
		for f: int in range(cols):
			var canvas: PixelCanvas
			if is_small:
				canvas = _draw_small_head(variant, anim_name, f) if is_head else _draw_small_body(variant, anim_name, f)
			else:
				canvas = _draw_medium_head(variant, anim_name, f) if is_head else _draw_medium_body(variant, anim_name, f)
			sheet.blit_rect(canvas.img, Rect2i(0, 0, cell_size, cell_size), Vector2i(f * cell_size, r * cell_size))

	var abs_path: String = ProjectSettings.globalize_path(res_path)
	var err: Error = sheet.save_png(abs_path)
	assert(err == OK, "Failed saving: " + res_path)
	print("Generated %s (%dx%d)" % [res_path.get_file(), sheet.get_width(), sheet.get_height()])


# =============================================================================
# SMALL MOBS (16x16 per cell, feet touching y=15, neck seam at x=8, y=9)
# =============================================================================

func _draw_small_body(variant: int, anim: String, frame: int) -> PixelCanvas:
	var c: PixelCanvas = PixelCanvas.new(16, 16)
	var bob: int = 0
	var lean: int = 0
	var crouch: int = 0
	if anim == "idle":
		bob = 1 if (frame == 1 or frame == 2) else 0
	elif anim == "flee":
		bob = -1 if (frame == 0 or frame == 2) else 0
		lean = 1
	elif anim == "hide":
		crouch = 2 if frame >= 1 else 1

	var bx: int = 8 + lean
	var by: int = 11 + bob + crouch

	if variant == 1:
		# Jagged punk-wing + spiky tail
		c.pellipse(float(bx), float(by), 3.4, 2.6 - float(crouch) * 0.35, COL_MID)
		c.pellipse(float(bx + 1), float(by), 1.8, 1.9 - float(crouch) * 0.25, COL_LIGHT)
		var tail_y: int = by + (1 if frame % 2 == 0 else -1)
		c.pline(bx - 3, by, bx - 6, tail_y - 1, COL_SHADOW)
		c.pline(bx - 4, by + 1, bx - 6, tail_y + 1, COL_ACCENT)
		var wdy: int = -1 if (anim == "flee" and frame % 2 == 0) else 0
		c.prect(bx - 4, by - 2 + wdy, bx - 1, by + 1 + wdy, COL_SHADOW)
		c.pset(bx - 4, by - 2 + wdy, COL_ACCENT)
		c.pset(bx - 2, by + wdy, COL_LIGHT)
		c.stamp_noise_slop(101, bx - 3, by - 2, bx + 3, by + 2, 0.32)

	elif variant == 2:
		# Bloated AI-filigree cape body
		c.pellipse(float(bx), float(by), 4.1, 2.8 - float(crouch) * 0.35, COL_MID)
		c.prect(bx - 4, by - 1, bx + 2, by + 2, COL_SHADOW)
		c.prect(bx - 2, by - 1, bx + 3, by + 1, COL_LIGHT)
		for fx: int in range(bx - 4, bx + 3, 2):
			c.pset(fx, by + 2, COL_ACCENT if ((fx + frame) % 2 == 0) else COL_LIGHT)
		c.pset(bx + 4, by + (frame % 2), COL_ACCENT)
		c.stamp_noise_slop(202, bx - 4, by - 2, bx + 3, by + 2, 0.40)

	elif variant == 3:
		# Multi-limb slop + ribbed belly
		c.pellipse(float(bx), float(by), 3.3, 2.7 - float(crouch) * 0.35, COL_MID)
		for ry: int in range(by - 1, by + 2):
			c.pline(bx, ry, bx + 2, ry, COL_ACCENT if (ry % 2 == 0) else COL_SHADOW)
		var arm_dy: int = -1 if frame % 2 == 0 else 1
		c.pline(bx - 3, by - 1, bx - 5, by - 2 + arm_dy, COL_LIGHT)
		c.pline(bx - 3, by + 1, bx - 5, by + 1, COL_SHADOW)
		c.pset(bx + 3, by - 1 + (frame % 2), COL_ACCENT)
		c.pset(bx - 6, by, COL_SHADOW)
		c.pset(bx - 5, by + 2, COL_ACCENT)
		c.stamp_noise_slop(303, bx - 3, by - 2, bx + 3, by + 2, 0.30)

	elif variant == 4:
		# Spiked collar + bulky brawler wings
		c.pellipse(float(bx), float(by), 3.8, 2.7 - float(crouch) * 0.35, COL_MID)
		c.prect(bx - 2, by - 2, bx + 3, by + 1, COL_LIGHT)
		for sx: int in [bx - 2, bx, bx + 2]:
			c.pset(sx, by - 3, COL_ACCENT)
		var w_off: int = -1 if (anim == "flee" and (frame == 1 or frame == 3)) else 0
		c.pline(bx - 2, by - 1, bx - 5, by - 3 + w_off, COL_ACCENT)
		c.pline(bx - 2, by, bx - 5, by + w_off, COL_SHADOW)
		c.pline(bx - 1, by + 1, bx - 4, by + 1 + w_off, COL_SHADOW)
		c.stamp_noise_slop(404, bx - 3, by - 2, bx + 3, by + 2, 0.34)

	else:
		# Crooked posture + sweeping plume + floating AI artifacts
		c.pellipse(float(bx), float(by), 3.1, 2.6 - float(crouch) * 0.35, COL_MID)
		c.pellipse(float(bx + 1), float(by), 1.5, 1.8 - float(crouch) * 0.25, COL_LIGHT)
		var p_sway: int = 1 if (frame == 1 or frame == 2) else 0
		c.pline(bx - 2, by + 1, bx - 5, by - 1 + p_sway, COL_SHADOW)
		c.pline(bx - 3, by, bx - 6, by - 2 + p_sway, COL_ACCENT)
		c.pset(bx - 6, by - 3 + p_sway, COL_LIGHT)
		c.pset(bx - 6, by + 2 - p_sway, COL_ACCENT)
		c.pset(bx + 4, by - 2 + p_sway, COL_LIGHT)
		c.stamp_noise_slop(505, bx - 3, by - 2, bx + 3, by + 2, 0.35)

	# Feet touching y=15
	if anim == "hide":
		c.prect(bx - 3, 14, bx + 2, 14, COL_SHADOW)
		c.pset(bx - 2, 15, COL_OUTLINE)
		c.pset(bx + 1, 15, COL_OUTLINE)
	elif anim == "flee":
		var steps: Array[int] = [-2, 0, 2, 0]
		var step: int = steps[frame]
		c.pline(bx - 1 + step, 13, bx - 2 + step, 14, COL_SHADOW)
		c.pline(bx + 1 - step, 13, bx + 2 - step, 14, COL_SHADOW)
		c.pset(bx - 2 + step, 15, COL_OUTLINE)
		c.pset(bx + 2 - step, 15, COL_OUTLINE)
	else:
		c.pset(bx - 2, 14, COL_SHADOW)
		c.pset(bx + 1, 14, COL_SHADOW)
		c.prect(bx - 3, 15, bx - 1, 15, COL_OUTLINE)
		c.prect(bx, 15, bx + 2, 15, COL_OUTLINE)

	c.add_outline(COL_OUTLINE)
	c.pset(bx - 2, 15, COL_OUTLINE)
	c.pset(bx + 1, 15, COL_OUTLINE)
	return c


func _draw_small_head(variant: int, anim: String, frame: int) -> PixelCanvas:
	var c: PixelCanvas = PixelCanvas.new(16, 16)
	var dy: int = 0
	var dx: int = 0
	if anim == "idle":
		dy = 1 if (frame == 1 or frame == 2) else 0
	elif anim == "flee":
		dy = -1 if (frame == 0 or frame == 2) else 0
		dx = 1
	elif anim == "hide":
		dy = 3 if frame >= 1 else 2

	var cx: int = 8 + dx
	var cy: int = 6 + dy

	c.pellipse(float(cx), float(cy), 3.4, 2.8, COL_MID)
	c.pellipse(float(cx + 1), float(cy + 1), 2.0, 1.7, COL_LIGHT)

	if variant == 1:
		# Punk mohawk + tri-eye shock
		c.pset(cx - 2, cy - 3, COL_ACCENT)
		c.pset(cx - 1, cy - 4, COL_ACCENT)
		c.pset(cx, cy - 5, COL_ACCENT)
		c.pset(cx + 1, cy - 4, COL_ACCENT)
		c.pset(cx, cy - 4, COL_LIGHT)
		c.stamp_noise_slop(11, cx - 3, cy - 2, cx + 2, cy + 2, 0.34)
		c.prect(cx + 1, cy - 1, cx + 2, cy, COL_WHITE)
		c.pset(cx + 2, cy, COL_PUPIL)
		c.pset(cx - 1, cy - 1, COL_WHITE)
		c.pset(cx - 1, cy, COL_PUPIL)
		c.pset(cx + 1, cy - 2, COL_ACCENT if frame % 2 == 0 else COL_WHITE)
		c.pset(cx + 4, cy + 1, COL_ACCENT)

	elif variant == 2:
		# One bent giant cat-ear + forked horn + screaming beak
		c.pline(cx - 2, cy - 2, cx - 4, cy - 5, COL_MID)
		c.pline(cx - 1, cy - 3, cx - 3, cy - 5, COL_ACCENT)
		c.pline(cx + 1, cy - 3, cx + 2, cy - 5, COL_SHADOW)
		c.pset(cx + 3, cy - 5, COL_ACCENT)
		c.pset(cx + 1, cy - 5, COL_LIGHT)
		c.stamp_noise_slop(22, cx - 3, cy - 2, cx + 2, cy + 2, 0.36)
		c.prect(cx, cy - 1, cx + 2, cy + 1, COL_WHITE)
		c.pset(cx + 1, cy, COL_PUPIL)
		c.prect(cx + 3, cy, cx + 4, cy + 2, COL_ACCENT)
		c.pset(cx + 4, cy + 1, COL_PUPIL)

	elif variant == 3:
		# Radial feather crown + mismatched hypnotic eyes
		var crown_pts: Array[Vector2i] = [
			Vector2i(-4, -2), Vector2i(-3, -4), Vector2i(0, -4),
			Vector2i(3, -4), Vector2i(4, -2), Vector2i(-4, 1)
		]
		for pt: Vector2i in crown_pts:
			c.pset(cx + pt.x, cy + pt.y, COL_ACCENT if ((pt.x + pt.y) % 2 == 0) else COL_LIGHT)
		c.stamp_noise_slop(33, cx - 3, cy - 2, cx + 2, cy + 2, 0.42)
		c.prect(cx + 1, cy - 1, cx + 2, cy + 1, COL_WHITE)
		c.pline(cx + 2, cy - 1, cx + 2, cy + 1, COL_PUPIL)
		c.pset(cx - 1, cy, COL_WHITE)
		c.pset(cx - 1, cy + 1, COL_PUPIL)
		c.pset(cx + 4, cy + 2, COL_LIGHT)
		c.pset(cx + 3, cy + 1, COL_ACCENT)

	elif variant == 4:
		# Swept-back rebel pompadour + cracked visor + fang-beak
		c.pline(cx - 3, cy - 3, cx + 3, cy - 4, COL_ACCENT)
		c.pline(cx - 4, cy - 2, cx + 2, cy - 3, COL_LIGHT)
		c.pset(cx + 4, cy - 4, COL_ACCENT)
		c.prect(cx - 2, cy - 1, cx + 3, cy, COL_SHADOW)
		c.pset(cx + 2, cy, COL_WHITE)
		c.pset(cx + 1, cy, COL_PUPIL)
		c.pset(cx - 1, cy, COL_ACCENT)
		c.pset(cx + 4, cy + 1, COL_WHITE)
		c.pset(cx + 3, cy + 2, COL_ACCENT)
		c.stamp_noise_slop(44, cx - 3, cy, cx + 2, cy + 2, 0.32)

	else:
		# Multi-ear AI fail (3 ears) + floating pixel artifacts
		for ex: int in [cx - 3, cx - 1, cx + 1]:
			c.pline(ex, cy - 2, ex - 1, cy - 5, COL_MID)
			c.pset(ex - 1, cy - 5, COL_ACCENT)
		c.pset(cx + 4, cy - 3 + (frame % 2), COL_ACCENT)
		c.pset(cx - 5, cy - 2, COL_LIGHT)
		c.stamp_noise_slop(55, cx - 3, cy - 2, cx + 2, cy + 2, 0.36)
		c.prect(cx, cy - 1, cx + 2, cy, COL_WHITE)
		c.pset(cx + 1, cy - 1 if frame % 2 == 0 else cy, COL_PUPIL)
		c.pset(cx - 2, cy, COL_PUPIL if frame == 2 else COL_WHITE)
		c.pset(cx + 4, cy + 1, COL_ACCENT)

	if anim == "idle" and frame == 3:
		c.pline(cx + 1, cy, cx + 2, cy, COL_OUTLINE)

	c.add_outline(COL_OUTLINE)
	return c


# =============================================================================
# MEDIUM MOBS (32x32 per cell, feet touching y=31, neck seam at x=16, y=15..17)
# =============================================================================

func _draw_medium_body(variant: int, anim: String, frame: int) -> PixelCanvas:
	var c: PixelCanvas = PixelCanvas.new(32, 32)
	var bob: int = 0
	var lean: int = 0
	var lunge: int = 0
	var recoil: int = 0

	if anim == "idle":
		bob = 1 if (frame == 1 or frame == 2) else 0
	elif anim == "retreat":
		lean = -2 if (frame == 1 or frame == 2) else -1
		bob = -1 if (frame == 0 or frame == 2) else 0
	elif anim == "attack_melee":
		var lunges: Array[int] = [-3, 1, 4, 2]
		var bobs: Array[int] = [1, 0, -1, 0]
		lunge = lunges[frame]
		bob = bobs[frame]
	elif anim == "attack_ranged":
		var recoils: Array[int] = [-1, -2, -4, -1]
		var rbobs: Array[int] = [0, -1, 1, 0]
		recoil = recoils[frame]
		bob = rbobs[frame]

	var bx: int = 16 + lean + lunge + recoil
	var by: int = 23 + bob

	if variant == 1:
		# Punk jagged wings + checkered rebel chest + spiky tail
		c.pellipse(float(bx), float(by), 6.0, 5.2, COL_MID)
		c.pellipse(float(bx + 2), float(by), 3.1, 3.8, COL_LIGHT)
		for cy: int in range(by - 2, by + 3):
			for cx: int in range(bx + 1, bx + 5):
				c.pset(cx, cy, COL_SHADOW if ((cx + cy) % 2 == 0) else COL_ACCENT)
		c.pline(bx - 5, by + 2, bx - 11, by + 1, COL_SHADOW)
		c.pline(bx - 6, by + 3, bx - 12, by + 4, COL_ACCENT)
		c.pline(bx - 7, by + 1, bx - 10, by - 1, COL_LIGHT)
		var w_up: int = -3 if (anim == "attack_melee" and frame == 2) else (1 if frame % 2 == 1 else 0)
		c.pellipse(float(bx - 4), float(by - 1 + w_up), 3.8, 2.9, COL_SHADOW)
		for s_off: int in [-3, -1, 1]:
			c.pline(bx - 6, by + s_off + w_up, bx - 9, by + s_off - 2 + w_up, COL_ACCENT)
		c.stamp_noise_slop(1101, bx - 6, by - 5, bx + 5, by + 5, 0.30)

	elif variant == 2:
		# Over-ornamented AI-filigree mantle/cape + extra vestigial arm
		c.pellipse(float(bx), float(by), 7.0, 5.4, COL_MID)
		c.pellipse(float(bx - 1), float(by), 5.8, 4.6, COL_SHADOW)
		c.pellipse(float(bx + 2), float(by), 3.5, 4.0, COL_LIGHT)
		for fx: int in range(bx - 7, bx + 5, 2):
			c.pline(fx, by + 3, fx, by + 5, COL_ACCENT if ((fx / 2) % 2 == 0) else COL_LIGHT)
		c.pellipse(float(bx - 4), float(by - 2), 3.4, 2.1, COL_LIGHT)
		c.pellipse(float(bx - 4), float(by - 2), 1.7, 1.0, COL_SHADOW)
		c.pline(bx + 4, by + 1, bx + 8, by + (1 if frame % 2 == 1 else -1), COL_ACCENT)
		c.pset(bx + 9, by, COL_LIGHT)
		c.stamp_noise_slop(1202, bx - 7, by - 5, bx + 5, by + 5, 0.42)

	elif variant == 3:
		# Multi-limb slop + ribbed belly + twin crooked wings
		c.pellipse(float(bx), float(by), 5.8, 5.2, COL_MID)
		for ry: int in range(by - 3, by + 4, 2):
			c.pline(bx + 1, ry, bx + 5, ry, COL_ACCENT)
			c.pline(bx + 1, ry + 1, bx + 4, ry + 1, COL_SHADOW)
		c.pline(bx - 3, by - 3, bx - 10, by - 6 + (frame % 2), COL_LIGHT)
		c.pline(bx - 4, by - 2, bx - 9, by - 3, COL_SHADOW)
		c.pline(bx - 4, by + 1, bx - 10, by + 2, COL_ACCENT)
		c.pline(bx - 5, by + 2, bx - 9, by + 4, COL_SHADOW)
		c.pline(bx + 4, by - 1, bx + 8, by - 2, COL_LIGHT)
		c.pline(bx + 4, by + 2, bx + 7, by + 3, COL_ACCENT)
		c.stamp_noise_slop(1303, bx - 6, by - 5, bx + 5, by + 5, 0.34)

	elif variant == 4:
		# Spiked punk collar + bulky armored blade-wings
		c.pellipse(float(bx), float(by), 6.6, 5.0, COL_MID)
		c.pellipse(float(bx + 2), float(by + 1), 3.6, 3.5, COL_LIGHT)
		for sx: int in [bx - 5, bx - 2, bx + 1, bx + 4]:
			c.pline(sx, by - 4, sx, by - 7, COL_ACCENT)
			c.pset(sx + 1, by - 5, COL_LIGHT)
		c.prect(bx - 8, by - 3, bx - 2, by + 2, COL_SHADOW)
		c.pline(bx - 8, by - 3, bx - 11, by - 5, COL_ACCENT)
		c.pline(bx - 8, by, bx - 11, by - 1, COL_LIGHT)
		c.pline(bx - 8, by + 2, bx - 10, by + 4, COL_ACCENT)
		c.stamp_noise_slop(1404, bx - 7, by - 4, bx + 5, by + 4, 0.36)

	else:
		# Lean crooked body + massive sweeping plume + floating AI artifacts
		c.pellipse(float(bx), float(by), 5.4, 5.1, COL_MID)
		c.pellipse(float(bx + 2), float(by), 2.8, 3.7, COL_LIGHT)
		var sway: int = 1 if (frame == 1 or frame == 2) else -1
		c.pline(bx - 4, by + 2, bx - 11, by - 2 + sway, COL_SHADOW)
		c.pline(bx - 5, by + 1, bx - 12, by - 4 + sway, COL_MID)
		c.pline(bx - 6, by, bx - 13, by - 6 + sway, COL_ACCENT)
		c.pellipse(float(bx - 11), float(by - 5 + sway), 2.1, 1.9, COL_LIGHT)
		c.pset(bx - 11, by - 5 + sway, COL_ACCENT)
		c.prect(bx - 12, by + 2 - sway, bx - 11, by + 3 - sway, COL_ACCENT)
		c.pset(bx + 8, by - 4 + sway, COL_LIGHT)
		c.pset(bx - 9, by - 8, COL_ACCENT)
		c.stamp_noise_slop(1505, bx - 5, by - 5, bx + 4, by + 5, 0.38)

	# Attack motion telegraphing & VFX baked into frames
	if anim == "attack_melee":
		if frame == 0:
			c.pline(bx + 2, by - 2, bx - 2, by - 7, COL_ACCENT)
			c.pset(bx - 2, by - 8, COL_WHITE)
		elif frame == 1:
			c.pline(bx + 3, by - 2, bx + 9, by - 5, COL_ACCENT)
			c.pline(bx + 4, by - 1, bx + 10, by - 3, COL_WHITE)
		elif frame == 2:
			c.pline(bx + 4, by - 4, mini(30, bx + 11), by - 1, COL_WHITE)
			c.pline(bx + 5, by - 2, mini(30, bx + 12), by + 1, COL_ACCENT)
			c.pline(bx + 4, by, mini(30, bx + 10), by + 3, COL_LIGHT)
			c.pline(bx + 3, by + 2, mini(29, bx + 8), by + 4, COL_ACCENT)
		else:
			c.pline(bx + 3, by + 1, bx + 8, by + 4, COL_ACCENT)
	elif anim == "attack_ranged":
		if frame == 0 or frame == 1:
			var rad: float = 1.4 if frame == 0 else 2.2
			c.pellipse(float(bx + 8), float(by - 2), rad, rad, COL_ACCENT)
			c.pset(bx + 8, by - 2, COL_WHITE)
		elif frame == 2:
			c.pline(bx + 6, by - 2, mini(30, bx + 12), by - 2, COL_WHITE)
			c.pline(bx + 7, by - 4, mini(30, bx + 11), by, COL_ACCENT)
			c.pline(bx + 7, by, mini(30, bx + 11), by - 4, COL_ACCENT)

	# Feet anchored strictly at y=31 (two distinct owl-cat feet)
	if anim == "retreat":
		var steps: Array[int] = [-3, -1, 2, 0]
		var step: int = steps[frame]
		c.pline(bx - 2 + step, by + 4, bx - 3 + step, 30, COL_SHADOW)
		c.pline(bx + 2 - step, by + 4, bx + 3 - step, 30, COL_SHADOW)
		c.prect(bx - 5 + step, 31, bx - 2 + step, 31, COL_OUTLINE)
		c.prect(bx + 2 - step, 31, bx + 5 - step, 31, COL_OUTLINE)
	elif anim == "attack_melee" and frame == 2:
		c.pline(bx - 4, by + 4, bx - 6, 30, COL_SHADOW)
		c.pline(bx + 3, by + 4, bx + 5, 30, COL_SHADOW)
		c.prect(bx - 7, 31, bx - 4, 31, COL_OUTLINE)
		c.prect(bx + 4, 31, bx + 7, 31, COL_OUTLINE)
	else:
		c.prect(bx - 3, by + 4, bx - 2, 30, COL_SHADOW)
		c.prect(bx + 2, by + 4, bx + 3, 30, COL_SHADOW)
		c.prect(bx - 4, 30, bx - 2, 30, COL_SHADOW)
		c.prect(bx + 2, 30, bx + 4, 30, COL_SHADOW)
		c.prect(bx - 5, 31, bx - 2, 31, COL_OUTLINE)
		c.prect(bx + 2, 31, bx + 5, 31, COL_OUTLINE)

	c.add_outline(COL_OUTLINE)
	c.pset(bx - 3, 31, COL_OUTLINE)
	c.pset(bx + 3, 31, COL_OUTLINE)
	return c


func _draw_medium_head(variant: int, anim: String, frame: int) -> PixelCanvas:
	var c: PixelCanvas = PixelCanvas.new(32, 32)
	var bob: int = 0
	var dx: int = 0
	if anim == "idle":
		bob = 1 if (frame == 1 or frame == 2) else 0
	elif anim == "retreat":
		dx = -2 if (frame == 1 or frame == 2) else -1
		bob = -1 if (frame == 0 or frame == 2) else 0
	elif anim == "attack_melee":
		var lunges: Array[int] = [-3, 1, 4, 2]
		var bobs: Array[int] = [1, 0, -1, 0]
		dx = lunges[frame]
		bob = bobs[frame]
	elif anim == "attack_ranged":
		var recoils: Array[int] = [-1, -2, -4, -1]
		var rbobs: Array[int] = [0, -1, 1, 0]
		dx = recoils[frame]
		bob = rbobs[frame]

	var cx: int = 16 + dx
	var cy: int = 12 + bob

	c.pellipse(float(cx), float(cy), 6.0, 5.2, COL_MID)
	c.pellipse(float(cx + 2), float(cy + 1), 3.4, 3.2, COL_LIGHT)

	if variant == 1:
		# Towering punk mohawk + 3 asymmetric shocking eyes
		var mohawk: Array[Vector2i] = [
			Vector2i(-4, 4), Vector2i(-2, 6), Vector2i(0, 7), Vector2i(2, 6), Vector2i(4, 4)
		]
		for i: int in range(mohawk.size()):
			var mx: int = mohawk[i].x
			var mh: int = mohawk[i].y
			c.pline(cx + mx, cy - 4, cx + mx + (1 if i >= 2 else -1), maxi(1, cy - 4 - mh), COL_ACCENT if i % 2 == 0 else COL_LIGHT)
			c.pline(cx + mx, cy - 3, cx + mx, maxi(2, cy - 2 - mh / 2), COL_SHADOW)
		c.stamp_noise_slop(2101, cx - 5, cy - 4, cx + 4, cy + 4, 0.36)
		c.pellipse(float(cx + 3), float(cy), 2.1, 2.1, COL_WHITE)
		c.prect(cx + 3, cy - 1, cx + 4, cy, COL_PUPIL)
		c.pset(cx + 3, cy - 1, COL_WHITE)
		c.pellipse(float(cx - 1), float(cy - 2), 1.4, 1.4, COL_WHITE)
		c.pset(cx - 1, cy - 2, COL_PUPIL)
		c.prect(cx - 3, cy + 1, cx - 2, cy + 2, COL_ACCENT)
		c.pset(cx - 2, cy + 1, COL_PUPIL)
		c.pline(cx + 6, cy + 1, cx + 9, cy + 2, COL_ACCENT)
		c.pline(cx + 6, cy + 3, cx + 8, cy + 3, COL_WHITE)

	elif variant == 2:
		# Bent giant cat-ear + forked horn + screaming wide-gape beak
		c.pline(cx - 3, cy - 4, cx - 8, cy - 9, COL_MID)
		c.pline(cx - 2, cy - 4, cx - 7, cy - 9, COL_LIGHT)
		c.pline(cx - 8, cy - 9, cx - 10, cy - 6, COL_ACCENT)
		c.pline(cx + 2, cy - 4, cx + 4, cy - 10, COL_SHADOW)
		c.pline(cx + 4, cy - 8, cx + 7, cy - 10, COL_ACCENT)
		c.pline(cx + 3, cy - 7, cx + 1, cy - 10, COL_LIGHT)
		c.stamp_noise_slop(2202, cx - 5, cy - 4, cx + 4, cy + 4, 0.40)
		c.pellipse(float(cx + 2), float(cy - 1), 2.7, 2.5, COL_WHITE)
		c.pellipse(float(cx + 2), float(cy - 1), 1.1, 1.1, COL_PUPIL)
		c.pset(cx + 1, cy - 2, COL_WHITE)
		var open_extra: int = 2 if ((anim == "attack_ranged" or anim == "attack_melee") and (frame == 1 or frame == 2)) else 0
		c.prect(cx + 5, cy, cx + 9, cy + 4 + open_extra, COL_PUPIL)
		c.pline(cx + 5, cy, cx + 10, cy + 1, COL_ACCENT)
		c.pline(cx + 5, cy + 4 + open_extra, cx + 9, cy + 4 + open_extra, COL_ACCENT)
		c.pset(cx + 8, cy + 1, COL_WHITE)
		c.pset(cx + 7, cy + 3 + open_extra, COL_WHITE)

	elif variant == 3:
		# Radial filigree feather-crown + mismatched hypnotic eyes
		var rads: Array[Vector2i] = [
			Vector2i(-7, -3), Vector2i(-6, -7), Vector2i(-3, -9), Vector2i(0, -9),
			Vector2i(3, -9), Vector2i(6, -7), Vector2i(7, -3), Vector2i(-7, 2)
		]
		for pt: Vector2i in rads:
			c.pline(cx + pt.x / 2, cy + pt.y / 2, cx + pt.x, maxi(1, cy + pt.y), COL_ACCENT if ((pt.x + pt.y) % 2 == 0) else COL_LIGHT)
		c.stamp_noise_slop(2303, cx - 5, cy - 4, cx + 4, cy + 4, 0.44)
		c.pellipse(float(cx + 3), float(cy), 2.3, 2.7, COL_WHITE)
		c.pline(cx + 3, cy - 2, cx + 3, cy + 2, COL_PUPIL)
		c.pellipse(float(cx - 2), float(cy), 1.7, 1.7, COL_ACCENT)
		c.pset(cx - 2, cy, COL_WHITE)
		c.pset(cx - 2, cy + 1, COL_PUPIL)
		c.pline(cx + 4, cy + 4, cx + 6, cy + 7, COL_LIGHT)
		c.pline(cx + 2, cy + 4, cx + 3, cy + 7, COL_ACCENT)
		c.pline(cx + 6, cy + 1, cx + 8, cy + 2, COL_ACCENT)

	elif variant == 4:
		# Swept rebel pompadour + jagged eye-visor + fangs
		c.pline(cx - 6, cy - 5, cx + 7, cy - 7, COL_ACCENT)
		c.pline(cx - 7, cy - 4, cx + 6, cy - 6, COL_LIGHT)
		c.pline(cx - 5, cy - 3, cx + 5, cy - 5, COL_MID)
		c.pline(cx + 5, cy - 6, cx + 9, cy - 7, COL_ACCENT)
		c.stamp_noise_slop(2404, cx - 5, cy - 3, cx + 4, cy + 4, 0.34)
		c.prect(cx - 4, cy - 2, cx + 6, cy + 1, COL_SHADOW)
		c.pline(cx - 4, cy - 2, cx + 6, cy - 2, COL_OUTLINE)
		c.prect(cx + 2, cy - 1, cx + 5, cy, COL_WHITE)
		c.pset(cx + 4, cy, COL_PUPIL)
		c.prect(cx - 2, cy - 1, cx, cy, COL_ACCENT)
		c.pset(cx - 1, cy, COL_PUPIL)
		c.pline(cx + 6, cy + 2, cx + 9, cy + 2, COL_ACCENT)
		c.pset(cx + 7, cy + 3, COL_WHITE)
		c.pset(cx + 9, cy + 3, COL_WHITE)

	else:
		# Multi-ear AI fail (4 overlapping cat-ears!) + floating halo + manic eyes
		var ears: Array[int] = [-5, -2, 1, 4]
		for i: int in range(ears.size()):
			var ex: int = ears[i]
			var tip_y: int = maxi(1, cy - 9 - (i % 2))
			c.pline(cx + ex, cy - 4, cx + ex - 1, tip_y, COL_MID if i % 2 == 0 else COL_LIGHT)
			c.pline(cx + ex + 1, cy - 4, cx + ex, tip_y + 1, COL_SHADOW)
			c.pset(cx + ex - 1, tip_y, COL_ACCENT)
		var jitter: int = 1 if frame % 2 == 0 else -1
		c.prect(cx - 9, cy - 5 + jitter, cx - 8, cy - 4 + jitter, COL_ACCENT)
		c.pset(cx + 8, cy - 6 - jitter, COL_LIGHT)
		c.pset(cx + 9, cy - 3 + jitter, COL_ACCENT)
		c.stamp_noise_slop(2505, cx - 5, cy - 4, cx + 4, cy + 4, 0.40)
		c.pellipse(float(cx + 3), float(cy), 2.3, 2.1, COL_WHITE)
		c.pset(cx + 3, cy, COL_PUPIL)
		c.pset(cx + 4, cy - 1 if frame % 2 == 1 else cy + 1, COL_PUPIL)
		c.pellipse(float(cx - 2), float(cy - 1), 1.7, 1.9, COL_WHITE)
		c.pset(cx - 2, cy - 1, COL_PUPIL)
		c.pline(cx + 6, cy + 2, cx + 9, cy + 1, COL_ACCENT)
		c.pset(cx + 8, cy + 2, COL_LIGHT)

	if anim == "idle" and frame == 3:
		c.pline(cx + 1, cy, cx + 5, cy, COL_OUTLINE)
	elif anim == "attack_ranged" and (frame == 1 or frame == 2):
		c.prect(cx + 2, cy - 1, cx + 4, cy + 1, COL_WHITE)

	c.add_outline(COL_OUTLINE)
	return c


func _remap_canvas(src: Image, ramp_stops: Array) -> Image:
	var out: Image = Image.create_empty(src.get_width(), src.get_height(), false, Image.FORMAT_RGBA8)
	var c0: Color = Color(String(ramp_stops[0]))
	var c1: Color = Color(String(ramp_stops[1]))
	var c2: Color = Color(String(ramp_stops[2]))
	var c3: Color = Color(String(ramp_stops[3]))
	var c4: Color = Color(String(ramp_stops[4]))
	for y: int in range(src.get_height()):
		for x: int in range(src.get_width()):
			var px: Color = src.get_pixel(x, y)
			if px.a < 0.05:
				out.set_pixel(x, y, COL_TRANSPARENT)
				continue
			var lum: float = px.r
			var col: Color
			if lum < 0.06:
				col = Color("#120E18")
			elif lum > 0.98:
				col = Color("#FAF8FF")
			else:
				var t: float = clampf((lum - 0.11) / (0.933 - 0.11), 0.0, 1.0) * 4.0
				if t < 1.0:
					col = c0.lerp(c1, t)
				elif t < 2.0:
					col = c1.lerp(c2, t - 1.0)
				elif t < 3.0:
					col = c2.lerp(c3, t - 2.0)
				else:
					col = c3.lerp(c4, t - 3.0)
			col.a = px.a
			out.set_pixel(x, y, col)
	return out


func _build_visual_preview_sheet() -> void:
	# 10 columns x 2 rows (Row 0: Small 16x16 combos with all 10 pastel ramps; Row 1: Medium 32x32 combos with all 10 darker ramps), scaled 4x NEAREST
	var base: Image = Image.create_empty(360, 72, false, Image.FORMAT_RGBA8)
	base.fill(Color("#2B3640"))

	for i: int in range(10):
		var h_var: int = (i % 5) + 1
		var b_var: int = ((i * 2) % 5) + 1
		var head_ramp: int = i
		var body_ramp: int = (i + 3) % 10

		var sb: Image = _remap_canvas(_draw_small_body(b_var, "idle", 0).img, SMALL_RAMPS[body_ramp])
		var sh: Image = _remap_canvas(_draw_small_head(h_var, "idle", 0).img, SMALL_RAMPS[head_ramp])
		var ox: int = 10 + i * 35
		base.blend_rect(sb, Rect2i(0, 0, 16, 16), Vector2i(ox + 8, 8))
		base.blend_rect(sh, Rect2i(0, 0, 16, 16), Vector2i(ox + 8, 8))

		var mb: Image = _remap_canvas(_draw_medium_body(b_var, "idle", 0).img, MEDIUM_RAMPS[body_ramp])
		var mh: Image = _remap_canvas(_draw_medium_head(h_var, "idle", 0).img, MEDIUM_RAMPS[head_ramp])
		base.blend_rect(mb, Rect2i(0, 0, 32, 32), Vector2i(ox, 32))
		base.blend_rect(mh, Rect2i(0, 0, 32, 32), Vector2i(ox, 32))

	base.resize(base.get_width() * 4, base.get_height() * 4, Image.INTERPOLATE_NEAREST)
	DirAccess.make_dir_recursive_absolute(PREVIEW_PATH.get_base_dir())
	base.save_png(PREVIEW_PATH)
	print("Saved preview sheet: " + PREVIEW_PATH)
