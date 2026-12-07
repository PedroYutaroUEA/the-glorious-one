extends SceneTree

# Block 2.2 Refinements — Contextual Foreground (FG) Variants Generator (Godot Headless)
# Generates:
#   - res://assets/backgrounds/fg_vertical_shaft.png (432x240, seamless vertically)
#   - res://assets/backgrounds/fg_horizontal_corridor.png (432x240, seamless horizontally)
# Palette matches fg_framing_universal.png: deep silhouette near-black with subtle steel/concrete rims.

const BG_DIR: String = "res://assets/backgrounds"
const WIDTH: int = 432
const HEIGHT: int = 240

const COL_TRANSPARENT: Color = Color(0.0, 0.0, 0.0, 0.0)
const COL_VOID: Color = Color("#080B0E")
const COL_DARK: Color = Color("#10151B")
const COL_MID: Color = Color("#1B222A")
const COL_RIM: Color = Color("#2C3640")
const COL_REBAR: Color = Color("#141A21")


func _init() -> void:
	var abs_dir: String = ProjectSettings.globalize_path(BG_DIR)
	DirAccess.make_dir_recursive_absolute(abs_dir)

	var shaft_img: Image = _build_vertical_shaft()
	var shaft_path: String = "%s/fg_vertical_shaft.png" % abs_dir
	var err_shaft: Error = shaft_img.save_png(shaft_path)
	if err_shaft != OK:
		push_error("Failed to save fg_vertical_shaft.png: %d" % err_shaft)
		quit(1)
		return

	var corridor_img: Image = _build_horizontal_corridor()
	var corridor_path: String = "%s/fg_horizontal_corridor.png" % abs_dir
	var err_corridor: Error = corridor_img.save_png(corridor_path)
	if err_corridor != OK:
		push_error("Failed to save fg_horizontal_corridor.png: %d" % err_corridor)
		quit(1)
		return

	print("Generated Block 2.2 FG variants: fg_vertical_shaft.png, fg_horizontal_corridor.png")
	quit(0)


func _new_canvas() -> Image:
	var img: Image = Image.create(WIDTH, HEIGHT, false, Image.FORMAT_RGBA8)
	img.fill(COL_TRANSPARENT)
	return img


func _set_px(img: Image, x: int, y: int, col: Color) -> void:
	if x < 0 or x >= WIDTH or y < 0 or y >= HEIGHT:
		return
	img.set_pixel(x, y, col)


func _set_px_wrap_x(img: Image, x: int, y: int, col: Color) -> void:
	if y < 0 or y >= HEIGHT:
		return
	img.set_pixel(posmod(x, WIDTH), y, col)


func _set_px_wrap_y(img: Image, x: int, y: int, col: Color) -> void:
	if x < 0 or x >= WIDTH:
		return
	img.set_pixel(x, posmod(y, HEIGHT), col)


func _fill_rect(img: Image, x0: int, y0: int, w: int, h: int, col: Color) -> void:
	for y: int in range(y0, y0 + h):
		for x: int in range(x0, x0 + w):
			_set_px(img, x, y, col)


func _build_vertical_shaft() -> Image:
	var img: Image = _new_canvas()

	# 1. Organic broken concrete shaft walls on left & right (periodic in Y for seamless vertical repeat)
	for y: int in range(HEIGHT):
		var t: float = TAU * float(y) / float(HEIGHT)
		var left_w: int = int(round(20.0 + 7.0 * sin(t * 2.0 + 0.4) + 4.0 * cos(t * 5.0)))
		var right_w: int = int(round(21.0 + 6.0 * cos(t * 2.0 - 0.8) + 4.0 * sin(t * 4.0 + 1.1)))

		for x: int in range(0, left_w):
			var col: Color = COL_VOID
			if x == left_w - 1:
				col = COL_RIM
			elif x >= left_w - 4:
				col = COL_MID if ((x + y) % 3 == 0) else COL_DARK
			elif x >= left_w - 8:
				col = COL_DARK
			_set_px(img, x, y, col)

		var right_start: int = WIDTH - right_w
		for x: int in range(right_start, WIDTH):
			var col: Color = COL_VOID
			if x == right_start:
				col = COL_RIM
			elif x <= right_start + 3:
				col = COL_MID if ((x + y) % 3 == 0) else COL_DARK
			elif x <= right_start + 7:
				col = COL_DARK
			_set_px(img, x, y, col)

	# 2. Continuous vertical structural I-beam on left (x=28..36) & right pipe column (x=394..404)
	for y: int in range(HEIGHT):
		# Left vertical girder
		for x: int in range(28, 37):
			var col: Color = COL_DARK
			if x == 28 or x == 36:
				col = COL_VOID
			elif x == 35:
				col = COL_RIM
			elif x == 31 or x == 32:
				col = COL_MID
			_set_px(img, x, y, col)

		# Right vertical industrial conduit
		for x: int in range(394, 405):
			var col: Color = COL_DARK
			if x == 394 or x == 404:
				col = COL_VOID
			elif x == 395 or x == 396:
				col = COL_RIM
			elif x == 397 or x == 398:
				col = COL_MID
			_set_px(img, x, y, col)

	# 3. Periodic flanges/brackets along the vertical girder & pipe (every 60 px -> 4 per 240 px tile)
	for y_anchor: int in [15, 75, 135, 195]:
		# Left bracket tying girder into wall
		_fill_rect(img, 14, y_anchor - 3, 25, 7, COL_VOID)
		_fill_rect(img, 16, y_anchor - 2, 21, 5, COL_DARK)
		_fill_rect(img, 27, y_anchor - 2, 10, 1, COL_RIM)
		# Right pipe collar + wall strut
		_fill_rect(img, 392, y_anchor + 10, 26, 7, COL_VOID)
		_fill_rect(img, 393, y_anchor + 11, 22, 5, COL_DARK)
		_fill_rect(img, 393, y_anchor + 11, 13, 1, COL_RIM)

	# 4. Exposed rebar stubs & wire grid near wall edges (staying strictly outside x=50..382)
	for y_stub: int in [36, 42, 48, 152, 158]:
		for x: int in range(24, 44):
			_set_px(img, x, y_stub, COL_REBAR)
	for x_vert: int in [39, 43]:
		for y: int in range(34, 52):
			_set_px(img, x_vert, y, COL_REBAR)

	for y_stub: int in [96, 102, 108, 210, 216]:
		for x: int in range(386, 406):
			_set_px(img, x, y_stub, COL_REBAR)
	for x_vert: int in [388, 392]:
		for y: int in range(94, 112):
			_set_px(img, x_vert, y, COL_REBAR)

	# 5. Draped vertical cables hugging left & right edges (periodic in Y)
	for y: int in range(HEIGHT):
		var t: float = TAU * float(y) / float(HEIGHT)
		var cx_left: int = int(round(40.0 + 4.0 * sin(t * 2.0)))
		_set_px_wrap_y(img, cx_left, y, COL_VOID)
		_set_px_wrap_y(img, cx_left + 1, y, COL_DARK)

		var cx_right: int = int(round(390.0 + 4.0 * cos(t * 3.0 + 0.5)))
		_set_px_wrap_y(img, cx_right, y, COL_VOID)
		_set_px_wrap_y(img, cx_right - 1, y, COL_DARK)

	return img


func _build_horizontal_corridor() -> Image:
	var img: Image = _new_canvas()

	# 1. Continuous rough concrete ceiling & floor sills (periodic in X for seamless horizontal repeat)
	for x: int in range(WIDTH):
		var t: float = TAU * float(x) / float(WIDTH)
		var top_h: int = int(round(14.0 + 4.5 * sin(t * 3.0 + 0.3) + 2.5 * cos(t * 7.0)))
		var bot_h: int = int(round(15.0 + 4.0 * cos(t * 2.0 - 0.6) + 3.0 * sin(t * 6.0 + 1.0)))

		for y: int in range(0, top_h):
			var col: Color = COL_VOID
			if y == top_h - 1:
				col = COL_RIM
			elif y >= top_h - 3:
				col = COL_MID if ((x + y) % 3 == 0) else COL_DARK
			elif y >= top_h - 6:
				col = COL_DARK
			_set_px(img, x, y, col)

		var bot_start: int = HEIGHT - bot_h
		for y: int in range(bot_start, HEIGHT):
			var col: Color = COL_VOID
			if y == bot_start:
				col = COL_RIM
			elif y <= bot_start + 3:
				col = COL_MID if ((x + y) % 3 == 0) else COL_DARK
			elif y <= bot_start + 6:
				col = COL_DARK
			_set_px(img, x, y, col)

	# 2. Continuous overhead industrial pipe (y=18..27) and lower steel rail (y=216..223)
	for x: int in range(WIDTH):
		# Overhead pipe
		for y: int in range(18, 28):
			var col: Color = COL_DARK
			if y == 18 or y == 27:
				col = COL_VOID
			elif y == 25 or y == 26:
				col = COL_RIM
			elif y == 23 or y == 24:
				col = COL_MID
			_set_px(img, x, y, col)

		# Bottom foreground steel girder
		for y: int in range(216, 224):
			var col: Color = COL_DARK
			if y == 216 or y == 223:
				col = COL_VOID
			elif y == 217:
				col = COL_RIM
			elif y == 218 or y == 219:
				col = COL_MID
			_set_px(img, x, y, col)

	# 3. Periodic pipe collars & ceiling mounts (every 108 px -> 4 per 432 px tile)
	for x_anchor: int in [27, 135, 243, 351]:
		# Ceiling hanger + pipe collar
		_fill_rect(img, x_anchor - 4, 8, 9, 22, COL_VOID)
		_fill_rect(img, x_anchor - 3, 10, 7, 19, COL_DARK)
		_fill_rect(img, x_anchor - 3, 25, 7, 2, COL_RIM)
		# Lower girder rivets/brackets
		_fill_rect(img, x_anchor + 48, 214, 10, 14, COL_VOID)
		_fill_rect(img, x_anchor + 49, 215, 8, 12, COL_DARK)
		_fill_rect(img, x_anchor + 49, 215, 8, 1, COL_RIM)

	# 4. Exposed rebar mesh hanging slightly below ceiling & poking above floor sill (outside y=38..204)
	for x_seg: int in [72, 288]:
		for x: int in range(x_seg, x_seg + 44, 6):
			for y: int in range(12, 32):
				_set_px_wrap_x(img, x, y, COL_REBAR)
		for y: int in [22, 28]:
			for x: int in range(x_seg - 2, x_seg + 46):
				_set_px_wrap_x(img, x, y, COL_REBAR)

	for x_seg: int in [176, 372]:
		for x: int in range(x_seg, x_seg + 36, 6):
			for y: int in range(210, 228):
				_set_px_wrap_x(img, x, y, COL_REBAR)
		for y: int in [212, 218]:
			for x: int in range(x_seg - 2, x_seg + 38):
				_set_px_wrap_x(img, x, y, COL_REBAR)

	# 5. Seamless catenary hanging cables along the ceiling (periodic in X, max y <= 37)
	for x: int in range(WIDTH):
		var t: float = TAU * float(x) / float(WIDTH)
		var cy1: int = int(round(27.0 + 8.0 * absf(sin(t * 2.0))))
		_set_px_wrap_x(img, x, cy1, COL_VOID)
		_set_px_wrap_x(img, x, cy1 + 1, COL_DARK)

		var cy2: int = int(round(25.0 + 6.0 * absf(cos(t * 3.0 + 0.6))))
		_set_px_wrap_x(img, x, cy2, COL_VOID)

	return img
