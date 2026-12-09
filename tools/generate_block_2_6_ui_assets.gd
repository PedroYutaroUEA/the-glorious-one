extends SceneTree

# Block 2.6 — GUI, O Guia & Climax (Fim 3) Pixel-Art Asset Generator (Godot Headless)
# Generates 17 PNG-32 RGBA assets with strict official palettes and zero mixels.

const UI_DIR: String = "res://assets/sprites/ui"

const COL_TRANSPARENT: Color = Color(0.0, 0.0, 0.0, 0.0)

# Player HUD palette (#10161D 85%, #3D5A73, #5CF2FF -> #FF4D4D)
const COL_HUD_BG: Color = Color(0.062745, 0.086275, 0.113725, 0.85)
const COL_HUD_OUTLINE: Color = Color("#080C10")
const COL_HUD_BORDER: Color = Color("#3D5A73")
const COL_HUD_INNER: Color = Color("#1B2836")
const COL_HUD_CYAN: Color = Color("#5CF2FF")
const COL_HUD_RED: Color = Color("#FF4D4D")
const COL_HUD_WHITE: Color = Color("#E6FAFF")

# Guide Normal (#0F1A24, #4CE0F5, #E6FAFF)
const COL_NORM_BG: Color = Color(0.058824, 0.101961, 0.141176, 0.94)
const COL_NORM_BORDER: Color = Color("#4CE0F5")
const COL_NORM_INNER: Color = Color("#1B3345")
const COL_NORM_OUTLINE: Color = Color("#070E14")

# Guide Warning (#291216, #FF9933 / #FF384C, #FFE5D9)
const COL_WARN_BG: Color = Color(0.160784, 0.070588, 0.086275, 0.95)
const COL_WARN_ORANGE: Color = Color("#FF9933")
const COL_WARN_RED: Color = Color("#FF384C")
const COL_WARN_OUTLINE: Color = Color("#140709")

# Guide Glitch (#181226, #FF2A85 + #00F0FF)
const COL_GLITCH_BG: Color = Color(0.094118, 0.070588, 0.149020, 0.95)
const COL_GLITCH_MAGENTA: Color = Color("#FF2A85")
const COL_GLITCH_CYAN: Color = Color("#00F0FF")
const COL_GLITCH_OUTLINE: Color = Color("#0B0812")

# Guide Boss (#1F0B10, #FF2A4B, cracks #FFFFFF / #5CF2FF)
const COL_BOSS_BG: Color = Color(0.121569, 0.043137, 0.062745, 0.98)
const COL_BOSS_BORDER: Color = Color("#FF2A4B")
const COL_BOSS_INNER: Color = Color("#4A1220")
const COL_BOSS_OUTLINE: Color = Color("#100407")
const COL_BOSS_CRACK_W: Color = Color("#FFFFFF")
const COL_BOSS_CRACK_C: Color = Color("#5CF2FF")

# Terminal RSA CRT (#08120C, #58F287, #E6F5EC, #FFD166)
const COL_CRT_BG: Color = Color(0.031373, 0.070588, 0.047059, 0.97)
const COL_CRT_GRID: Color = Color("#122B1C")
const COL_CRT_GREEN: Color = Color("#58F287")
const COL_CRT_GREEN_DIM: Color = Color("#246B3C")
const COL_CRT_HEADER: Color = Color("#E6F5EC")
const COL_CRT_ALERT: Color = Color("#FFD166")
const COL_CRT_OUTLINE: Color = Color("#040906")

# Collectibles / Icons
const COL_KEY_DARK: Color = Color("#2D1B4E")
const COL_KEY_MAGENTA: Color = Color("#D85CFF")
const COL_KEY_CYAN: Color = Color("#5CF2FF")
const COL_KEY_WHITE: Color = Color("#F5E8FF")
const COL_DOC_OUTLINE: Color = Color("#1D262D")
const COL_DOC_DARK: Color = Color("#3D4C57")
const COL_DOC_LIGHT: Color = Color("#DCE4E8")
const COL_DOC_GREEN: Color = Color("#47D18C")
const COL_SUN_LIGHT: Color = Color("#FFF4B8")
const COL_NIGHT_BLUE: Color = Color("#5C6E9E")
const COL_RAIN_LIGHT: Color = Color("#8CE4FF")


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

	func prect(x0: int, y0: int, x1: int, y1: int, col: Color) -> void:
		var min_x: int = mini(x0, x1)
		var max_x: int = maxi(x0, x1)
		var min_y: int = mini(y0, y1)
		var max_y: int = maxi(y0, y1)
		for y: int in range(min_y, max_y + 1):
			for x: int in range(min_x, max_x + 1):
				pset(x, y, col)

	func pbox_outline(x0: int, y0: int, x1: int, y1: int, col: Color) -> void:
		for x: int in range(x0, x1 + 1):
			pset(x, y0, col)
			pset(x, y1, col)
		for y: int in range(y0, y1 + 1):
			pset(x0, y, col)
			pset(x1, y, col)

	func pline(x0: int, y0: int, x1: int, y1: int, col: Color) -> void:
		var dx: int = absi(x1 - x0)
		var sx: int = 1 if x0 < x1 else -1
		var dy: int = -absi(y1 - y0)
		var sy: int = 1 if y0 < y1 else -1
		var err: int = dx + dy
		var cx: int = x0
		var cy: int = y0
		while true:
			pset(cx, cy, col)
			if cx == x1 and cy == y1:
				break
			var e2: int = 2 * err
			if e2 >= dy:
				err += dy
				cx += sx
			if e2 <= dx:
				err += dx
				cy += sy

	func save_to(res_path: String) -> void:
		var abs_path: String = ProjectSettings.globalize_path(res_path)
		var dir_err: Error = DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
		if dir_err != OK and dir_err != ERR_ALREADY_EXISTS:
			push_error("Failed to create dir for %s: %d" % [res_path, dir_err])
		var err: Error = img.save_png(abs_path)
		if err != OK:
			push_error("Failed to save PNG %s: %d" % [res_path, err])


func _init() -> void:
	call_deferred(&"_generate_all")


func _generate_all() -> void:
	_gen_hud_panel()
	_gen_hud_slot()
	_gen_hud_battery_icon()
	_gen_hud_clock_icons()
	_gen_hud_signal_icons()
	_gen_hud_icon_quantum_key()
	_gen_hud_icon_pendrive()
	_gen_hud_dir_arrow()
	_gen_box_normal()
	_gen_box_warning()
	_gen_box_glitch()
	_gen_box_boss_stage(0, UI_DIR + "/box_boss_intact.png")
	_gen_box_boss_stage(1, UI_DIR + "/box_boss_damaged_1.png")
	_gen_box_boss_stage(2, UI_DIR + "/box_boss_damaged_2.png")
	_gen_box_boss_stage(3, UI_DIR + "/box_boss_damaged_3.png")
	_gen_crt_frame()
	_gen_gatoruja_diagram()
	print("ALL_BLOCK2_6_UI_ASSETS_GENERATED")
	quit(0)


func _draw_beveled_9slice(
	c: PixelCanvas,
	bg: Color,
	outline: Color,
	border: Color,
	inner: Color,
	corner_accent: Color
) -> void:
	# 24x24 with 8px margins (center 8..15 strictly uniform bg for clean stretching)
	c.prect(2, 2, 21, 21, bg)
	c.prect(1, 2, 1, 21, bg)
	c.prect(22, 2, 22, 21, bg)
	c.prect(2, 1, 21, 1, bg)
	c.prect(2, 22, 21, 22, bg)

	# Outer dark silhouette (chamfered 1px corners)
	c.pline(2, 0, 21, 0, outline)
	c.pline(2, 23, 21, 23, outline)
	c.pline(0, 2, 0, 21, outline)
	c.pline(23, 2, 23, 21, outline)
	c.pset(1, 1, outline)
	c.pset(22, 1, outline)
	c.pset(1, 22, outline)
	c.pset(22, 22, outline)

	# Main 1px border
	c.pline(2, 1, 21, 1, border)
	c.pline(2, 22, 21, 22, border)
	c.pline(1, 2, 1, 21, border)
	c.pline(22, 2, 22, 21, border)
	c.pset(2, 2, border)
	c.pset(21, 2, border)
	c.pset(2, 21, border)
	c.pset(21, 21, border)

	# Inner bevel (stays within 8px margins cleanly)
	c.pline(3, 2, 20, 2, inner)
	c.pline(3, 21, 20, 21, inner)
	c.pline(2, 3, 2, 20, inner)
	c.pline(21, 3, 21, 20, inner)

	# Corner tech brackets (strictly inside 0..7 and 16..23)
	c.pline(2, 1, 5, 1, corner_accent)
	c.pline(1, 2, 1, 5, corner_accent)
	c.pline(18, 1, 21, 1, corner_accent)
	c.pline(22, 2, 22, 5, corner_accent)
	c.pline(2, 22, 5, 22, corner_accent)
	c.pline(1, 18, 1, 21, corner_accent)
	c.pline(18, 22, 21, 22, corner_accent)
	c.pline(22, 18, 22, 21, corner_accent)


func _gen_hud_panel() -> void:
	var c: PixelCanvas = PixelCanvas.new(24, 24)
	_draw_beveled_9slice(c, COL_HUD_BG, COL_HUD_OUTLINE, COL_HUD_BORDER, COL_HUD_INNER, COL_HUD_CYAN)
	c.save_to(UI_DIR + "/hud_panel.png")


func _gen_hud_slot() -> void:
	var c: PixelCanvas = PixelCanvas.new(24, 24)
	_draw_beveled_9slice(c, COL_HUD_BG, COL_HUD_OUTLINE, COL_HUD_BORDER, COL_HUD_INNER, COL_HUD_BORDER)
	# Subtle corner dots inside 8px margin
	c.pset(4, 4, COL_HUD_BORDER)
	c.pset(19, 4, COL_HUD_BORDER)
	c.pset(4, 19, COL_HUD_BORDER)
	c.pset(19, 19, COL_HUD_BORDER)
	c.save_to(UI_DIR + "/hud_slot.png")


func _gen_hud_battery_icon() -> void:
	var c: PixelCanvas = PixelCanvas.new(16, 16)
	# Synthetic battery cell (no organic hearts)
	c.prect(6, 1, 9, 2, COL_HUD_BORDER)
	c.prect(7, 1, 8, 1, COL_HUD_WHITE)
	c.pbox_outline(3, 3, 12, 14, COL_HUD_OUTLINE)
	c.pbox_outline(4, 4, 11, 13, COL_HUD_BORDER)
	c.prect(5, 5, 10, 12, COL_HUD_BG)
	# 3 cyan energy bars inside
	c.prect(6, 6, 9, 7, COL_HUD_CYAN)
	c.prect(6, 9, 9, 9, COL_HUD_CYAN)
	c.prect(6, 11, 9, 11, COL_HUD_CYAN)
	c.pset(6, 6, COL_HUD_WHITE)
	c.save_to(UI_DIR + "/hud_battery_icon.png")


func _gen_hud_clock_icons() -> void:
	var c: PixelCanvas = PixelCanvas.new(48, 16)
	# Frame 0 (0..15): Sun (Day)
	c.prect(6, 6, 9, 9, COL_CRT_ALERT)
	c.prect(7, 7, 8, 8, COL_SUN_LIGHT)
	c.pline(7, 2, 8, 2, COL_CRT_ALERT)
	c.pline(7, 13, 8, 13, COL_CRT_ALERT)
	c.pline(2, 7, 2, 8, COL_CRT_ALERT)
	c.pline(13, 7, 13, 8, COL_CRT_ALERT)
	c.pset(4, 4, COL_CRT_ALERT)
	c.pset(11, 4, COL_CRT_ALERT)
	c.pset(4, 11, COL_CRT_ALERT)
	c.pset(11, 11, COL_CRT_ALERT)

	# Frame 1 (16..31): Moon + Raindrop (Night)
	c.prect(21, 3, 25, 11, COL_NIGHT_BLUE)
	c.prect(20, 5, 22, 9, COL_RAIN_LIGHT)
	c.prect(23, 5, 26, 9, COL_TRANSPARENT)
	c.pset(22, 4, COL_RAIN_LIGHT)
	c.pset(22, 10, COL_RAIN_LIGHT)
	# Raindrops
	c.pline(27, 9, 26, 11, COL_HUD_CYAN)
	c.pline(29, 11, 28, 13, COL_HUD_CYAN)

	# Frame 2 (32..47): Alpha-5 Free (Clean Horizon / Spark)
	c.pline(34, 11, 45, 11, COL_CRT_GREEN)
	c.prect(38, 6, 41, 10, COL_HUD_WHITE)
	c.prect(39, 7, 40, 9, COL_CRT_GREEN)
	c.pset(39, 3, COL_HUD_CYAN)
	c.pset(40, 3, COL_HUD_CYAN)
	c.pset(35, 7, COL_HUD_CYAN)
	c.pset(44, 7, COL_HUD_CYAN)

	c.save_to(UI_DIR + "/hud_clock_icons.png")


func _gen_hud_signal_icons() -> void:
	var c: PixelCanvas = PixelCanvas.new(64, 16)
	# Frame 0 (0..15): Strong signal (4 cyan bars)
	c.prect(2, 11, 3, 13, COL_NORM_BORDER)
	c.prect(5, 9, 6, 13, COL_NORM_BORDER)
	c.prect(8, 6, 9, 13, COL_NORM_BORDER)
	c.prect(11, 3, 12, 13, COL_HUD_WHITE)

	# Frame 1 (16..31): Interference (amber + magenta glitch bars)
	c.prect(18, 11, 19, 13, COL_WARN_ORANGE)
	c.prect(21, 9, 22, 13, COL_WARN_ORANGE)
	c.prect(24, 7, 25, 13, COL_GLITCH_MAGENTA)
	c.prect(27, 4, 28, 8, COL_GLITCH_CYAN)
	c.pset(28, 12, COL_GLITCH_MAGENTA)

	# Frame 2 (32..47): Hostile (red bars + exclamation)
	c.prect(34, 10, 35, 13, COL_BOSS_BORDER)
	c.prect(37, 7, 38, 13, COL_BOSS_BORDER)
	c.prect(41, 3, 43, 9, COL_BOSS_BORDER)
	c.prect(42, 4, 42, 8, COL_HUD_WHITE)
	c.prect(41, 11, 43, 13, COL_BOSS_BORDER)
	c.pset(42, 12, COL_HUD_WHITE)

	# Frame 3 (48..63): Offline (dim bars + X)
	c.prect(50, 11, 51, 13, COL_HUD_BORDER)
	c.prect(53, 9, 54, 13, COL_HUD_BORDER)
	c.pline(56, 5, 61, 10, COL_HUD_RED)
	c.pline(61, 5, 56, 10, COL_HUD_RED)

	c.save_to(UI_DIR + "/hud_signal_icons.png")


func _gen_hud_icon_quantum_key() -> void:
	var c: PixelCanvas = PixelCanvas.new(16, 16)
	# Crystal key head + cyan teeth
	c.prect(4, 4, 8, 8, COL_KEY_DARK)
	c.prect(5, 5, 7, 7, COL_KEY_MAGENTA)
	c.pset(6, 6, COL_KEY_WHITE)
	c.pset(6, 3, COL_KEY_CYAN)
	c.pset(3, 6, COL_KEY_CYAN)
	c.pset(6, 9, COL_KEY_CYAN)
	# Shaft & teeth
	c.prect(8, 6, 13, 7, COL_KEY_CYAN)
	c.pset(11, 8, COL_KEY_MAGENTA)
	c.pset(13, 8, COL_KEY_MAGENTA)
	c.pset(13, 9, COL_KEY_CYAN)
	c.save_to(UI_DIR + "/hud_icon_quantum_key.png")


func _gen_hud_icon_pendrive() -> void:
	var c: PixelCanvas = PixelCanvas.new(16, 16)
	# USB connector + body + green DOI LED
	c.prect(5, 2, 10, 4, COL_DOC_DARK)
	c.prect(6, 2, 9, 4, COL_DOC_LIGHT)
	c.pset(7, 3, COL_DOC_OUTLINE)
	c.pset(8, 3, COL_DOC_OUTLINE)
	c.pbox_outline(4, 5, 11, 13, COL_DOC_OUTLINE)
	c.prect(5, 6, 10, 12, COL_DOC_DARK)
	c.prect(6, 7, 9, 11, COL_DOC_LIGHT)
	c.prect(7, 9, 8, 10, COL_DOC_GREEN)
	c.save_to(UI_DIR + "/hud_icon_pendrive.png")


func _gen_hud_dir_arrow() -> void:
	var c: PixelCanvas = PixelCanvas.new(16, 16)
	# Right-pointing tech chevron
	c.pline(4, 3, 9, 8, COL_NORM_OUTLINE)
	c.pline(9, 8, 4, 13, COL_NORM_OUTLINE)
	c.pline(5, 3, 10, 8, COL_NORM_BORDER)
	c.pline(10, 8, 5, 13, COL_NORM_BORDER)
	c.pline(6, 4, 10, 8, COL_HUD_WHITE)
	c.pline(10, 8, 6, 12, COL_HUD_WHITE)
	c.pline(8, 3, 13, 8, COL_NORM_BORDER)
	c.pline(13, 8, 8, 13, COL_NORM_BORDER)
	c.save_to(UI_DIR + "/hud_dir_arrow.png")


func _gen_box_normal() -> void:
	var c: PixelCanvas = PixelCanvas.new(24, 24)
	_draw_beveled_9slice(c, COL_NORM_BG, COL_NORM_OUTLINE, COL_NORM_BORDER, COL_NORM_INNER, COL_HUD_WHITE)
	# Tiny tech pips inside 8px top corners
	c.pset(4, 4, COL_NORM_BORDER)
	c.pset(5, 4, COL_NORM_BORDER)
	c.pset(18, 4, COL_NORM_BORDER)
	c.pset(19, 4, COL_NORM_BORDER)
	c.save_to(UI_DIR + "/box_normal.png")


func _gen_box_warning() -> void:
	var c: PixelCanvas = PixelCanvas.new(24, 24)
	_draw_beveled_9slice(c, COL_WARN_BG, COL_WARN_OUTLINE, COL_WARN_RED, Color("#4A191F"), COL_WARN_ORANGE)
	# Warning hazard ticks inside top/bottom 8px corners
	c.pline(3, 3, 6, 3, COL_WARN_ORANGE)
	c.pline(17, 3, 20, 3, COL_WARN_ORANGE)
	c.pline(3, 20, 6, 20, COL_WARN_ORANGE)
	c.pline(17, 20, 20, 20, COL_WARN_ORANGE)
	c.pset(4, 5, COL_WARN_RED)
	c.pset(19, 5, COL_WARN_RED)
	c.save_to(UI_DIR + "/box_warning.png")


func _gen_box_glitch() -> void:
	var c: PixelCanvas = PixelCanvas.new(24, 24)
	c.prect(2, 2, 21, 21, COL_GLITCH_BG)
	# RGB split outer borders (magenta left/top, cyan right/bottom)
	c.pline(1, 1, 21, 1, COL_GLITCH_MAGENTA)
	c.pline(1, 1, 1, 21, COL_GLITCH_MAGENTA)
	c.pline(2, 22, 22, 22, COL_GLITCH_CYAN)
	c.pline(22, 2, 22, 22, COL_GLITCH_CYAN)
	# Inner split frame
	c.pline(2, 2, 20, 2, COL_GLITCH_CYAN)
	c.pline(3, 21, 21, 21, COL_GLITCH_MAGENTA)
	c.pline(2, 3, 2, 20, COL_GLITCH_CYAN)
	c.pline(21, 3, 21, 20, COL_GLITCH_MAGENTA)
	# Glitch slice artifacts strictly within 8px corners
	c.pline(0, 5, 4, 5, COL_GLITCH_MAGENTA)
	c.pline(19, 6, 23, 6, COL_GLITCH_CYAN)
	c.pline(0, 18, 5, 18, COL_GLITCH_CYAN)
	c.pline(18, 17, 23, 17, COL_GLITCH_MAGENTA)
	c.pset(3, 4, COL_HUD_WHITE)
	c.pset(20, 19, COL_HUD_WHITE)
	c.save_to(UI_DIR + "/box_glitch.png")


func _gen_box_boss_stage(stage: int, out_path: String) -> void:
	var c: PixelCanvas = PixelCanvas.new(24, 24)
	_draw_beveled_9slice(c, COL_BOSS_BG, COL_BOSS_OUTLINE, COL_BOSS_BORDER, COL_BOSS_INNER, Color("#FF758F"))
	# Extra thick boss frame accent
	c.pline(3, 3, 6, 3, COL_BOSS_BORDER)
	c.pline(17, 3, 20, 3, COL_BOSS_BORDER)
	c.pline(3, 20, 6, 20, COL_BOSS_BORDER)
	c.pline(17, 20, 20, 20, COL_BOSS_BORDER)

	if stage >= 1:
		# Stage 1: light fissures in top-left & bottom-right corners leaking cyan/white
		c.pline(2, 2, 5, 5, COL_BOSS_CRACK_C)
		c.pset(4, 4, COL_BOSS_CRACK_W)
		c.pset(6, 5, COL_BOSS_CRACK_C)
		c.pline(21, 21, 18, 18, COL_BOSS_CRACK_C)
		c.pset(19, 19, COL_BOSS_CRACK_W)

	if stage >= 2:
		# Stage 2: medium fissures across all 4 corners and edges
		c.pline(21, 2, 17, 6, COL_BOSS_CRACK_C)
		c.pset(19, 4, COL_BOSS_CRACK_W)
		c.pline(2, 21, 6, 17, COL_BOSS_CRACK_C)
		c.pset(4, 19, COL_BOSS_CRACK_W)
		c.pline(11, 1, 12, 4, COL_BOSS_CRACK_C)
		c.pset(12, 2, COL_BOSS_CRACK_W)
		c.pline(1, 12, 4, 11, COL_BOSS_CRACK_C)
		c.pset(2, 12, COL_BOSS_CRACK_W)

	if stage >= 3:
		# Stage 3: critical shattering — glowing white/cyan cracks radiating across frame and center
		c.pline(1, 1, 7, 7, COL_BOSS_CRACK_C)
		c.pline(2, 2, 6, 6, COL_BOSS_CRACK_W)
		c.pline(22, 1, 16, 7, COL_BOSS_CRACK_C)
		c.pline(21, 2, 17, 6, COL_BOSS_CRACK_W)
		c.pline(1, 22, 7, 16, COL_BOSS_CRACK_C)
		c.pline(2, 21, 6, 17, COL_BOSS_CRACK_W)
		c.pline(22, 22, 16, 16, COL_BOSS_CRACK_C)
		c.pline(21, 21, 17, 17, COL_BOSS_CRACK_W)
		# Cracks breaking through edges & center
		c.pline(11, 1, 13, 6, COL_BOSS_CRACK_W)
		c.pline(12, 22, 10, 17, COL_BOSS_CRACK_W)
		c.pline(22, 11, 17, 13, COL_BOSS_CRACK_W)
		c.pline(9, 10, 14, 13, COL_BOSS_CRACK_C)
		c.pline(10, 11, 13, 12, COL_BOSS_CRACK_W)
		c.pset(12, 9, COL_BOSS_CRACK_C)
		c.pset(11, 14, COL_BOSS_CRACK_C)
		# Notches chipped out of outer border
		c.pset(11, 0, COL_TRANSPARENT)
		c.pset(12, 23, COL_TRANSPARENT)
		c.pset(0, 12, COL_TRANSPARENT)
		c.pset(23, 11, COL_TRANSPARENT)

	c.save_to(out_path)


func _gen_crt_frame() -> void:
	var c: PixelCanvas = PixelCanvas.new(24, 24)
	_draw_beveled_9slice(c, COL_CRT_BG, COL_CRT_OUTLINE, COL_CRT_GREEN, COL_CRT_GRID, COL_CRT_HEADER)
	c.pset(4, 4, COL_CRT_GREEN)
	c.pset(19, 4, COL_CRT_GREEN)
	c.pset(4, 19, COL_CRT_GREEN)
	c.pset(19, 19, COL_CRT_GREEN)
	c.save_to(UI_DIR + "/crt_frame.png")


func _gen_gatoruja_diagram() -> void:
	# 96x64 CRT technical blueprint of the "Padrao Gatoruja"
	var c: PixelCanvas = PixelCanvas.new(96, 64)
	c.prect(0, 0, 95, 63, COL_CRT_BG)

	# Blueprint grid (every 8px)
	for gx: int in range(8, 96, 8):
		c.pline(gx, 1, gx, 62, COL_CRT_GRID)
	for gy: int in range(8, 64, 8):
		c.pline(1, gy, 94, gy, COL_CRT_GRID)

	# Outer schematic border
	c.pbox_outline(0, 0, 95, 63, COL_CRT_GREEN_DIM)
	c.pline(0, 0, 6, 0, COL_CRT_GREEN)
	c.pline(0, 0, 0, 6, COL_CRT_GREEN)
	c.pline(89, 0, 95, 0, COL_CRT_GREEN)
	c.pline(95, 0, 95, 6, COL_CRT_GREEN)
	c.pline(0, 63, 6, 63, COL_CRT_GREEN)
	c.pline(0, 57, 0, 63, COL_CRT_GREEN)
	c.pline(89, 63, 95, 63, COL_CRT_GREEN)
	c.pline(95, 57, 95, 63, COL_CRT_GREEN)

	# Left unit: Meowl #07 synthetic blueprint (x=10..34, y=14..52)
	# Cat-owl ears
	c.pline(15, 16, 17, 21, COL_CRT_HEADER)
	c.pline(15, 16, 14, 21, COL_CRT_HEADER)
	c.pline(29, 16, 27, 21, COL_CRT_HEADER)
	c.pline(29, 16, 30, 21, COL_CRT_HEADER)
	# Head outline
	c.pbox_outline(14, 21, 30, 32, COL_CRT_GREEN)
	# Eyes (scanning sensors)
	c.prect(17, 24, 19, 26, COL_CRT_ALERT)
	c.prect(25, 24, 27, 26, COL_CRT_ALERT)
	c.pset(18, 25, COL_CRT_HEADER)
	c.pset(26, 25, COL_CRT_HEADER)
	# Beak
	c.pset(22, 28, COL_CRT_HEADER)
	c.pset(22, 29, COL_CRT_GREEN)
	# Torso + internal synthetic battery core
	c.pbox_outline(16, 33, 28, 48, COL_CRT_GREEN)
	c.pbox_outline(19, 36, 25, 44, COL_CRT_ALERT)
	c.prect(21, 38, 23, 42, COL_HUD_CYAN)
	c.pset(22, 35, COL_CRT_ALERT)
	# Feet
	c.pline(18, 49, 18, 52, COL_CRT_GREEN)
	c.pline(26, 49, 26, 52, COL_CRT_GREEN)
	c.pline(16, 52, 20, 52, COL_CRT_GREEN)
	c.pline(24, 52, 28, 52, COL_CRT_GREEN)

	# Center: Pulse emission wave + conversion arrow (x=36..60)
	c.pline(34, 34, 58, 34, COL_CRT_ALERT)
	c.pline(55, 31, 58, 34, COL_CRT_ALERT)
	c.pline(55, 37, 58, 34, COL_CRT_ALERT)
	# Pulse arcs
	c.pline(39, 26, 41, 30, COL_HUD_CYAN)
	c.pline(41, 30, 41, 38, COL_HUD_CYAN)
	c.pline(41, 38, 39, 42, COL_HUD_CYAN)
	c.pline(45, 23, 48, 29, COL_CRT_GREEN)
	c.pline(48, 29, 48, 39, COL_CRT_GREEN)
	c.pline(48, 39, 45, 45, COL_CRT_GREEN)

	# Top callout line pointing to optical filter / GUIA_OS override
	c.pline(22, 14, 22, 9, COL_CRT_ALERT)
	c.pline(22, 9, 54, 9, COL_CRT_ALERT)
	c.prect(55, 7, 67, 11, COL_CRT_GREEN_DIM)
	c.pbox_outline(55, 7, 67, 11, COL_CRT_ALERT)

	# Right unit: Standardized Gatoruja Clone (x=64..86, y=18..52)
	c.pbox_outline(66, 22, 82, 32, COL_CRT_GREEN_DIM)
	c.pline(67, 18, 69, 22, COL_CRT_GREEN_DIM)
	c.pline(81, 18, 79, 22, COL_CRT_GREEN_DIM)
	# Hollow clone eyes
	c.pbox_outline(69, 25, 71, 27, COL_CRT_HEADER)
	c.pbox_outline(77, 25, 79, 27, COL_CRT_HEADER)
	# Clone body
	c.pbox_outline(68, 33, 80, 48, COL_CRT_GREEN_DIM)
	c.pline(70, 49, 70, 52, COL_CRT_GREEN_DIM)
	c.pline(78, 49, 78, 52, COL_CRT_GREEN_DIM)
	# Standardization bars under clone
	c.prect(65, 55, 83, 56, COL_CRT_GREEN)
	c.prect(13, 55, 31, 56, COL_CRT_ALERT)

	c.save_to(UI_DIR + "/gatoruja_diagram.png")
