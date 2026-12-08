extends SceneTree

const BASE_INTERACTABLES: String = "res://assets/sprites/interactables"
const BASE_COLLECTIBLES: String = "res://assets/sprites/collectibles"
const BASE_UI: String = "res://assets/sprites/ui"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(BASE_INTERACTABLES))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(BASE_COLLECTIBLES))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(BASE_UI))

	_generate_ground_hatch()
	_generate_access_module()
	_generate_relic_drawing()
	_generate_relic_chassis_plate()
	_generate_relic_organic_fruit()
	_generate_relic_optical_lens()
	_generate_hud_relic_icon()

	print("[Block4RefinementAssets] Generated all 8-bit sprites & SpriteFrames cleanly.")
	quit(0)


func _save_png(img: Image, res_path: String) -> void:
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	var err: Error = img.save_png(abs_path)
	if err != OK:
		push_error("Failed to save PNG: %s (%d)" % [res_path, err])
	else:
		print("  [PNG] %s (%dx%d)" % [res_path, img.get_width(), img.get_height()])


func _write_two_frame_spriteframes(
	sheet_res_path: String,
	frames_res_path: String,
	anim_name: StringName,
	frame_w: int,
	frame_h: int,
	fps: float = 4.0
) -> void:
	var tres_text: String = (
		"[gd_resource type=\"SpriteFrames\" load_steps=4 format=3]\n\n"
		+ "[ext_resource type=\"Texture2D\" path=\"%s\" id=\"1_sheet\"]\n\n"
		+ "[sub_resource type=\"AtlasTexture\" id=\"AtlasTexture_f0\"]\n"
		+ "atlas = ExtResource(\"1_sheet\")\n"
		+ "region = Rect2(0, 0, %d, %d)\n\n"
		+ "[sub_resource type=\"AtlasTexture\" id=\"AtlasTexture_f1\"]\n"
		+ "atlas = ExtResource(\"1_sheet\")\n"
		+ "region = Rect2(%d, 0, %d, %d)\n\n"
		+ "[resource]\n"
		+ "animations = [{\n"
		+ "\"frames\": [{\n"
		+ "\"duration\": 1.0,\n"
		+ "\"texture\": SubResource(\"AtlasTexture_f0\")\n"
		+ "}, {\n"
		+ "\"duration\": 1.0,\n"
		+ "\"texture\": SubResource(\"AtlasTexture_f1\")\n"
		+ "}],\n"
		+ "\"loop\": true,\n"
		+ "\"name\": &\"%s\",\n"
		+ "\"speed\": %.1f\n"
		+ "}]\n"
	) % [sheet_res_path, frame_w, frame_h, frame_w, frame_w, frame_h, String(anim_name), fps]
	var abs_path: String = ProjectSettings.globalize_path(frames_res_path)
	var f: FileAccess = FileAccess.open(abs_path, FileAccess.WRITE)
	if f != null:
		f.store_string(tres_text)
		f.close()
		print("  [TRES] %s" % frames_res_path)


func _fill_rect(img: Image, x0: int, y0: int, w: int, h: int, col: Color) -> void:
	for y: int in range(maxi(y0, 0), mini(y0 + h, img.get_height())):
		for x: int in range(maxi(x0, 0), mini(x0 + w, img.get_width())):
			img.set_pixel(x, y, col)


func _draw_outline_rect(img: Image, x0: int, y0: int, w: int, h: int, col: Color) -> void:
	_fill_rect(img, x0, y0, w, 1, col)
	_fill_rect(img, x0, y0 + h - 1, w, 1, col)
	_fill_rect(img, x0, y0, 1, h, col)
	_fill_rect(img, x0 + w - 1, y0, 1, h, col)


func _generate_ground_hatch() -> void:
	# 64x16 (2 frames of 32x16): industrial flush ground hatch with ladder recess + pulsing indicator LEDs
	var img: Image = Image.create(64, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var outline: Color = Color("#12171B")
	var steel_dark: Color = Color("#2C3840")
	var steel_mid: Color = Color("#4D5F6B")
	var steel_hi: Color = Color("#7E93A1")
	var abyss: Color = Color("#0C1014")
	var hazard_y: Color = Color("#D99B30")
	var led_on: Color = Color("#5CF2FF")
	var led_dim: Color = Color("#2B6A73")

	for frame: int in range(2):
		var ox: int = frame * 32
		# Raised sloped concrete/steel collar flush on ground (y=7..15)
		_fill_rect(img, ox + 1, 8, 30, 8, outline)
		_fill_rect(img, ox + 2, 9, 28, 6, steel_dark)
		_fill_rect(img, ox + 3, 9, 26, 2, steel_mid)
		_fill_rect(img, ox + 4, 9, 24, 1, steel_hi)

		# Open hatch lid tilted slightly on left & right hinges
		_fill_rect(img, ox + 2, 5, 5, 4, outline)
		_fill_rect(img, ox + 3, 6, 3, 2, steel_mid)
		_fill_rect(img, ox + 25, 5, 5, 4, outline)
		_fill_rect(img, ox + 26, 6, 3, 2, steel_mid)

		# Dark descending shaft opening in the middle
		_fill_rect(img, ox + 8, 9, 16, 6, abyss)
		# Ladder rungs visible inside
		_fill_rect(img, ox + 10, 10, 1, 5, steel_mid)
		_fill_rect(img, ox + 21, 10, 1, 5, steel_mid)
		_fill_rect(img, ox + 11, 11, 10, 1, steel_hi)
		_fill_rect(img, ox + 11, 14, 10, 1, steel_mid)

		# Hazard stripes along front lip
		for sx: int in range(4, 28, 4):
			_fill_rect(img, ox + sx, 14, 2, 1, hazard_y)

		# Status beacon LEDs on side pillars
		var led_col: Color = led_on if frame == 0 else led_dim
		_fill_rect(img, ox + 4, 7, 2, 1, led_col)
		_fill_rect(img, ox + 26, 7, 2, 1, led_col)
		# Subtle downward chevron above shaft on frame 0
		if frame == 0:
			_fill_rect(img, ox + 14, 3, 4, 1, led_on)
			_fill_rect(img, ox + 15, 4, 2, 1, led_on)
		else:
			_fill_rect(img, ox + 14, 4, 4, 1, led_dim)
			_fill_rect(img, ox + 15, 5, 2, 1, led_dim)

	var sheet_path: String = BASE_INTERACTABLES + "/ground_hatch.png"
	_save_png(img, sheet_path)
	_write_two_frame_spriteframes(sheet_path, BASE_INTERACTABLES + "/ground_hatch_frames.tres", &"open", 32, 16, 3.0)


func _generate_access_module() -> void:
	# 32x16 (2f of 16x16): amber/gold bunker keycard module
	var sheet: Image = Image.create(32, 16, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0, 0, 0, 0))

	var outline: Color = Color("#161412")
	var casing: Color = Color("#3D4B54")
	var casing_hi: Color = Color("#6C818F")
	var gold: Color = Color("#F5B841")
	var gold_hi: Color = Color("#FFE394")
	var led_bright: Color = Color("#FF6B4A")
	var led_soft: Color = Color("#A83B28")

	for frame: int in range(2):
		var ox: int = frame * 16
		var dy: int = 0 if frame == 0 else 1
		_fill_rect(sheet, ox + 2, 3 + dy, 12, 10, outline)
		_fill_rect(sheet, ox + 3, 4 + dy, 10, 8, casing)
		_fill_rect(sheet, ox + 3, 4 + dy, 10, 1, casing_hi)
		# Gold chip contact + security stripe
		_fill_rect(sheet, ox + 4, 6 + dy, 4, 4, gold)
		_fill_rect(sheet, ox + 5, 6 + dy, 2, 1, gold_hi)
		_fill_rect(sheet, ox + 9, 6 + dy, 3, 1, gold_hi)
		_fill_rect(sheet, ox + 9, 8 + dy, 3, 1, casing_hi)
		_fill_rect(sheet, ox + 9, 10 + dy, 2, 1, led_bright if frame == 0 else led_soft)

	var sheet_path: String = BASE_COLLECTIBLES + "/access_module.png"
	_save_png(sheet, sheet_path)
	_write_two_frame_spriteframes(sheet_path, BASE_COLLECTIBLES + "/access_module_frames.tres", &"idle", 16, 16, 3.5)

	# Single 16x16 icon for HUD & player held sprite
	var icon: Image = sheet.get_region(Rect2i(0, 0, 16, 16))
	_save_png(icon, BASE_UI + "/hud_icon_access_module.png")


func _generate_relic_drawing() -> void:
	# 16x16 sprite (32x16 sheet): folded paper with colorful crayon sketch
	var sheet: Image = Image.create(32, 16, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0, 0, 0, 0))
	var out: Color = Color("#1A1715")
	var paper: Color = Color("#EDE6D3")
	var shade: Color = Color("#CFC3A8")
	var c_pink: Color = Color("#F06595")
	var c_blue: Color = Color("#4DABF7")
	var c_green: Color = Color("#69DB7C")
	var c_dark: Color = Color("#2B2630")

	for f: int in range(2):
		var ox: int = f * 16
		var dy: int = 0 if f == 0 else 1
		_fill_rect(sheet, ox + 3, 2 + dy, 10, 12, out)
		_fill_rect(sheet, ox + 4, 3 + dy, 8, 10, paper)
		_fill_rect(sheet, ox + 10, 3 + dy, 2, 2, shade)
		# Tiny colorful scribbles + dark owl shadow
		_fill_rect(sheet, ox + 5, 5 + dy, 2, 2, c_pink)
		_fill_rect(sheet, ox + 8, 6 + dy, 2, 2, c_blue)
		_fill_rect(sheet, ox + 5, 9 + dy, 6, 2, c_green)
		_fill_rect(sheet, ox + 6, 7 + dy, 2, 2, c_dark)

	var sheet_path: String = BASE_COLLECTIBLES + "/relic_drawing.png"
	_save_png(sheet, sheet_path)
	_write_two_frame_spriteframes(sheet_path, BASE_COLLECTIBLES + "/relic_drawing_frames.tres", &"idle", 16, 16, 3.0)
	_save_png(sheet.get_region(Rect2i(0, 0, 16, 16)), BASE_COLLECTIBLES + "/relic_drawing_icon.png")

	# 96x64 inspection art: child's crayon drawing of colorful Alpha-5 natives fleeing a glowing Gatoruja shadow
	var art: Image = Image.create(96, 64, false, Image.FORMAT_RGBA8)
	art.fill(Color("#EAE2CC"))
	_draw_outline_rect(art, 0, 0, 96, 64, Color("#8E826B"))
	_fill_rect(art, 2, 48, 92, 14, Color("#8CE08A")) # green meadow
	_fill_rect(art, 2, 2, 92, 14, Color("#A5D8FF"))  # blue sky strip
	# Bright sun
	_fill_rect(art, 8, 6, 9, 9, Color("#FFD43B"))
	# 3 colorful small Alpha-5 creatures fleeing left
	var native_cols: Array[Color] = [Color("#F06595"), Color("#4DABF7"), Color("#FFA94D")]
	for i: int in range(3):
		var nx: int = 12 + i * 16
		var ny: int = 38 + (i % 2) * 3
		_fill_rect(art, nx, ny, 7, 9, native_cols[i])
		_fill_rect(art, nx + 1, ny + 2, 2, 2, Color("#1A1715"))
		_fill_rect(art, nx + 1, ny + 9, 2, 3, Color("#3B332C"))
		_fill_rect(art, nx + 4, ny + 9, 2, 3, Color("#3B332C"))
	# Dark looming Gatoruja silhouette on the right with cyan pulse rings
	_fill_rect(art, 66, 20, 18, 28, Color("#24202B"))
	_fill_rect(art, 64, 16, 5, 6, Color("#24202B"))  # left ear tuft
	_fill_rect(art, 81, 16, 5, 6, Color("#24202B"))  # right ear tuft
	_fill_rect(art, 69, 27, 4, 4, Color("#5CF2FF"))  # glowing eye L
	_fill_rect(art, 77, 27, 4, 4, Color("#5CF2FF"))  # glowing eye R
	# Red X / danger scribbles above Gatoruja
	for k: int in range(8):
		art.set_pixel(71 + k, 8 + k, Color("#E03131"))
		art.set_pixel(78 - k, 8 + k, Color("#E03131"))
	# Cyan pulse arc
	_fill_rect(art, 58, 25, 2, 18, Color("#5CF2FF"))
	_fill_rect(art, 54, 28, 2, 12, Color("#74C0FC"))
	_save_png(art, BASE_UI + "/relic_art_drawing.png")


func _generate_relic_chassis_plate() -> void:
	# 16x16 sprite (32x16 sheet): riveted metallic serial tag
	var sheet: Image = Image.create(32, 16, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0, 0, 0, 0))
	var out: Color = Color("#12161A")
	var steel: Color = Color("#637582")
	var steel_hi: Color = Color("#9CB0BD")
	var rust: Color = Color("#9E5B3A")
	var text_c: Color = Color("#E6FAFF")

	for f: int in range(2):
		var ox: int = f * 16
		var dy: int = 0 if f == 0 else 1
		_fill_rect(sheet, ox + 2, 4 + dy, 12, 8, out)
		_fill_rect(sheet, ox + 3, 5 + dy, 10, 6, steel)
		_fill_rect(sheet, ox + 3, 5 + dy, 10, 1, steel_hi)
		_fill_rect(sheet, ox + 4, 6 + dy, 1, 1, out)
		_fill_rect(sheet, ox + 11, 6 + dy, 1, 1, out)
		_fill_rect(sheet, ox + 4, 8 + dy, 5, 1, text_c)
		_fill_rect(sheet, ox + 10, 8 + dy, 2, 2, rust)

	var sheet_path: String = BASE_COLLECTIBLES + "/relic_chassis_plate.png"
	_save_png(sheet, sheet_path)
	_write_two_frame_spriteframes(sheet_path, BASE_COLLECTIBLES + "/relic_chassis_plate_frames.tres", &"idle", 16, 16, 3.0)
	_save_png(sheet.get_region(Rect2i(0, 0, 16, 16)), BASE_COLLECTIBLES + "/relic_chassis_plate_icon.png")

	# 96x64 inspection art: industrial serial plate "CHASSI #07 / GUIA-EXEC"
	var art: Image = Image.create(96, 64, false, Image.FORMAT_RGBA8)
	art.fill(Color("#1A2229"))
	_fill_rect(art, 6, 8, 84, 48, Color("#4D5F6B"))
	_draw_outline_rect(art, 6, 8, 84, 48, Color("#8BA0AD"))
	# 4 corner bolts
	for bx: int in [10, 82]:
		for by: int in [12, 48]:
			_fill_rect(art, bx, by, 4, 4, Color("#242E36"))
			_fill_rect(art, bx + 1, by + 1, 2, 2, Color("#A8BCC7"))
	# Stamped header stripe
	_fill_rect(art, 16, 15, 64, 8, Color("#222C34"))
	_fill_rect(art, 19, 18, 40, 2, Color("#5CF2FF"))
	_fill_rect(art, 64, 18, 12, 2, Color("#F5B841"))
	# Stylized "07" large block digits
	_fill_rect(art, 20, 28, 12, 16, Color("#1A2229"))
	_draw_outline_rect(art, 22, 30, 8, 12, Color("#E6FAFF"))
	_fill_rect(art, 36, 28, 12, 16, Color("#1A2229"))
	_fill_rect(art, 38, 30, 8, 2, Color("#E6FAFF"))
	_fill_rect(art, 44, 32, 2, 10, Color("#E6FAFF"))
	# Barcode lines & corrosion patch
	for ix: int in range(54, 78, 3):
		var h: int = 12 if (ix % 2 == 0) else 8
		_fill_rect(art, ix, 30, 2, h, Color("#12171B"))
	_fill_rect(art, 74, 42, 12, 10, Color("#8A4E31"))
	_fill_rect(art, 77, 45, 6, 4, Color("#B56A43"))
	_save_png(art, BASE_UI + "/relic_art_chassis_plate.png")


func _generate_relic_organic_fruit() -> void:
	# 16x16 sprite (32x16 sheet): vivid alien fruit with twin leaves
	var sheet: Image = Image.create(32, 16, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0, 0, 0, 0))
	var out: Color = Color("#1B1418")
	var fruit_dark: Color = Color("#C23B5A")
	var fruit_mid: Color = Color("#FF6B6B")
	var fruit_hi: Color = Color("#FFD166")
	var leaf: Color = Color("#58F287")

	for f: int in range(2):
		var ox: int = f * 16
		var dy: int = 0 if f == 0 else 1
		_fill_rect(sheet, ox + 7, 2 + dy, 2, 3, leaf)
		_fill_rect(sheet, ox + 9, 3 + dy, 3, 2, leaf)
		_fill_rect(sheet, ox + 4, 5 + dy, 8, 8, out)
		_fill_rect(sheet, ox + 5, 6 + dy, 6, 6, fruit_mid)
		_fill_rect(sheet, ox + 5, 10 + dy, 6, 2, fruit_dark)
		_fill_rect(sheet, ox + 6, 7 + dy, 2, 2, fruit_hi)

	var sheet_path: String = BASE_COLLECTIBLES + "/relic_organic_fruit.png"
	_save_png(sheet, sheet_path)
	_write_two_frame_spriteframes(sheet_path, BASE_COLLECTIBLES + "/relic_organic_fruit_frames.tres", &"idle", 16, 16, 3.0)
	_save_png(sheet.get_region(Rect2i(0, 0, 16, 16)), BASE_COLLECTIBLES + "/relic_organic_fruit_icon.png")

	# 96x64 inspection art: vivid organic fruit on a dusty concrete shelf + "ZERO INGESTION" scan line
	var art: Image = Image.create(96, 64, false, Image.FORMAT_RGBA8)
	art.fill(Color("#20262B"))
	_fill_rect(art, 0, 46, 96, 18, Color("#3B454D"))
	_fill_rect(art, 0, 46, 96, 2, Color("#606F7A"))
	# Leaf stem
	_fill_rect(art, 46, 10, 4, 10, Color("#2F9E44"))
	_fill_rect(art, 50, 11, 14, 6, Color("#58F287"))
	_fill_rect(art, 34, 13, 12, 5, Color("#40C057"))
	# Plump alien fruit body
	_fill_rect(art, 32, 20, 32, 28, Color("#B52B4A"))
	_fill_rect(art, 34, 18, 28, 26, Color("#FF5C77"))
	_fill_rect(art, 38, 22, 10, 8, Color("#FFD166"))
	_fill_rect(art, 40, 24, 4, 3, Color("#FFF3BF"))
	# Faint cyan biometric scan brackets around fruit
	_draw_outline_rect(art, 22, 8, 52, 44, Color(0.36, 0.95, 1.0, 0.65))
	_save_png(art, BASE_UI + "/relic_art_organic_fruit.png")


func _generate_relic_optical_lens() -> void:
	# 16x16 sprite (32x16 sheet): half-gray / half-vibrant cracked lens
	var sheet: Image = Image.create(32, 16, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0, 0, 0, 0))
	var out: Color = Color("#12171B")
	var rim: Color = Color("#5B6B75")
	var mono: Color = Color("#7A8488")
	var vivid_sky: Color = Color("#4DABF7")
	var vivid_grass: Color = Color("#58F287")
	var crack: Color = Color("#FFFFFF")

	for f: int in range(2):
		var ox: int = f * 16
		var dy: int = 0 if f == 0 else 1
		_fill_rect(sheet, ox + 3, 3 + dy, 10, 10, out)
		_fill_rect(sheet, ox + 4, 4 + dy, 8, 8, rim)
		_fill_rect(sheet, ox + 5, 5 + dy, 3, 6, mono)
		_fill_rect(sheet, ox + 8, 5 + dy, 3, 3, vivid_sky)
		_fill_rect(sheet, ox + 8, 8 + dy, 3, 3, vivid_grass)
		_fill_rect(sheet, ox + 7, 5 + dy, 1, 6, crack)

	var sheet_path: String = BASE_COLLECTIBLES + "/relic_optical_lens.png"
	_save_png(sheet, sheet_path)
	_write_two_frame_spriteframes(sheet_path, BASE_COLLECTIBLES + "/relic_optical_lens_frames.tres", &"idle", 16, 16, 3.0)
	_save_png(sheet.get_region(Rect2i(0, 0, 16, 16)), BASE_COLLECTIBLES + "/relic_optical_lens_icon.png")

	# 96x64 inspection art: split optical lens — left monochrome gray filter, right vivid colorful Alpha-5 sky & flora
	var art: Image = Image.create(96, 64, false, Image.FORMAT_RGBA8)
	art.fill(Color("#14191D"))
	# Outer metallic visor ring
	_fill_rect(art, 10, 6, 76, 52, Color("#495863"))
	_draw_outline_rect(art, 10, 6, 76, 52, Color("#8BA0AD"))
	# Left half: Guide's oppressive gray filter
	_fill_rect(art, 14, 10, 34, 24, Color("#6A7478"))
	_fill_rect(art, 14, 34, 34, 20, Color("#3E4548"))
	_fill_rect(art, 22, 24, 10, 18, Color("#4E5659"))
	# Right half: True vibrant Alpha-5 colors
	_fill_rect(art, 48, 10, 34, 24, Color("#4DABF7"))
	_fill_rect(art, 68, 14, 8, 8, Color("#FFD43B"))
	_fill_rect(art, 48, 34, 34, 20, Color("#40C057"))
	_fill_rect(art, 56, 26, 8, 14, Color("#F06595"))
	_fill_rect(art, 68, 28, 7, 12, Color("#FFA94D"))
	# Jagged white crack down the center
	for cy: int in range(10, 54):
		var cx: int = 47 + ((cy / 6) % 2)
		_fill_rect(art, cx, cy, 2, 1, Color("#E6FAFF"))
	_save_png(art, BASE_UI + "/relic_art_optical_lens.png")


func _generate_hud_relic_icon() -> void:
	# 16x16 generic relic emblem for HUD slot
	var icon: Image = Image.create(16, 16, false, Image.FORMAT_RGBA8)
	icon.fill(Color(0, 0, 0, 0))
	var out: Color = Color("#15191F")
	var gold: Color = Color("#FFD166")
	var cyan: Color = Color("#5CF2FF")
	var magenta: Color = Color("#F06595")
	_fill_rect(icon, 3, 2, 10, 12, out)
	_fill_rect(icon, 4, 3, 8, 10, Color("#2E3A46"))
	_draw_outline_rect(icon, 4, 3, 8, 10, gold)
	_fill_rect(icon, 6, 5, 4, 3, cyan)
	_fill_rect(icon, 6, 9, 4, 2, magenta)
	_save_png(icon, BASE_UI + "/hud_icon_relic.png")
