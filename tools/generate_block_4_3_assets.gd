extends SceneTree

const BASE_INTERACTABLES: String = "res://assets/sprites/interactables"
const BASE_COLLECTIBLES: String = "res://assets/sprites/collectibles"
const BASE_UI: String = "res://assets/sprites/ui"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(BASE_INTERACTABLES))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(BASE_COLLECTIBLES))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(BASE_UI))

	_generate_root_card()
	_generate_restore_drive()
	_generate_complementary_key()
	_generate_nexus_bridge_tile()

	print("[Block4_3Assets] Generated RootCard, RestoreDrive, and NexusBridge sprites cleanly.")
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
	fps: float = 3.5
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


func _generate_root_card() -> void:
	# 32x16 (2 frames of 16x16): obsidian & crimson Level-0 access card with white/cyan micro-chip
	var sheet: Image = Image.create(32, 16, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0, 0, 0, 0))

	var outline: Color = Color("#0F1117")
	var obsidian: Color = Color("#1F2430")
	var obsidian_hi: Color = Color("#3A4458")
	var crimson: Color = Color("#D9385A")
	var crimson_hi: Color = Color("#FF6B8B")
	var chip_white: Color = Color("#E6FAFF")
	var led_on: Color = Color("#FFFFFF")
	var led_dim: Color = Color("#7A92A8")

	for frame: int in range(2):
		var ox: int = frame * 16
		var dy: int = 0 if frame == 0 else 1
		_fill_rect(sheet, ox + 2, 3 + dy, 12, 10, outline)
		_fill_rect(sheet, ox + 3, 4 + dy, 10, 8, obsidian)
		_fill_rect(sheet, ox + 3, 4 + dy, 10, 1, obsidian_hi)
		# Crimson Level-0 security stripe along top
		_fill_rect(sheet, ox + 3, 5 + dy, 10, 2, crimson)
		_fill_rect(sheet, ox + 4, 5 + dy, 4, 1, crimson_hi)
		# Root micro-chip & circuit traces
		_fill_rect(sheet, ox + 4, 8 + dy, 3, 3, chip_white)
		_fill_rect(sheet, ox + 5, 9 + dy, 1, 1, outline)
		_fill_rect(sheet, ox + 8, 8 + dy, 4, 1, obsidian_hi)
		_fill_rect(sheet, ox + 8, 10 + dy, 2, 1, led_on if frame == 0 else led_dim)
		_fill_rect(sheet, ox + 11, 10 + dy, 1, 1, crimson_hi)

	var sheet_path: String = BASE_COLLECTIBLES + "/root_card.png"
	_save_png(sheet, sheet_path)
	_write_two_frame_spriteframes(sheet_path, BASE_COLLECTIBLES + "/root_card_frames.tres", &"idle", 16, 16, 3.5)

	var icon: Image = sheet.get_region(Rect2i(0, 0, 16, 16))
	_save_png(icon, BASE_UI + "/hud_icon_root_card.png")


func _generate_restore_drive() -> void:
	# 32x16 (2 frames of 16x16): armored emerald/cyan purge pendrive with gold USB connector
	var sheet: Image = Image.create(32, 16, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0, 0, 0, 0))

	var outline: Color = Color("#0D1514")
	var shell_dark: Color = Color("#1B3630")
	var shell_mid: Color = Color("#2C6E58")
	var shell_hi: Color = Color("#58F287")
	var gold: Color = Color("#F5B841")
	var gold_hi: Color = Color("#FFE394")
	var led_on: Color = Color("#5CF2FF")
	var led_dim: Color = Color("#287882")

	for frame: int in range(2):
		var ox: int = frame * 16
		var dy: int = 0 if frame == 0 else 1
		# USB gold plug on left
		_fill_rect(sheet, ox + 1, 5 + dy, 4, 6, outline)
		_fill_rect(sheet, ox + 2, 6 + dy, 3, 4, gold)
		_fill_rect(sheet, ox + 2, 6 + dy, 3, 1, gold_hi)
		_fill_rect(sheet, ox + 3, 7 + dy, 1, 2, outline)
		# Armored body on right
		_fill_rect(sheet, ox + 5, 3 + dy, 10, 10, outline)
		_fill_rect(sheet, ox + 6, 4 + dy, 8, 8, shell_dark)
		_fill_rect(sheet, ox + 6, 4 + dy, 8, 2, shell_mid)
		_fill_rect(sheet, ox + 7, 4 + dy, 6, 1, shell_hi)
		# Emerald purge bars + pulsing cyan beacon
		_fill_rect(sheet, ox + 7, 7 + dy, 4, 1, shell_hi)
		_fill_rect(sheet, ox + 7, 9 + dy, 3, 1, shell_mid)
		_fill_rect(sheet, ox + 12, 8 + dy, 1, 2, led_on if frame == 0 else led_dim)

	var sheet_path: String = BASE_COLLECTIBLES + "/restore_drive.png"
	_save_png(sheet, sheet_path)
	_write_two_frame_spriteframes(sheet_path, BASE_COLLECTIBLES + "/restore_drive_frames.tres", &"idle", 16, 16, 3.5)

	var icon: Image = sheet.get_region(Rect2i(0, 0, 16, 16))
	_save_png(icon, BASE_UI + "/hud_icon_restore_drive.png")


func _generate_complementary_key() -> void:
	# 32x16 (2 frames of 16x16): silver/cyan twin-prong complementary quantum key
	var sheet: Image = Image.create(32, 16, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0, 0, 0, 0))

	var outline: Color = Color("#10171D")
	var alloy_dark: Color = Color("#394B59")
	var alloy_hi: Color = Color("#8BA3B5")
	var cyan_core: Color = Color("#5CF2FF")
	var cyan_soft: Color = Color("#2C8A99")
	var white_hi: Color = Color("#E6FAFF")

	for frame: int in range(2):
		var ox: int = frame * 16
		var dy: int = 0 if frame == 0 else 1
		# Key bow (left)
		_fill_rect(sheet, ox + 2, 4 + dy, 5, 8, outline)
		_fill_rect(sheet, ox + 3, 5 + dy, 3, 6, alloy_dark)
		_fill_rect(sheet, ox + 3, 5 + dy, 3, 1, alloy_hi)
		_fill_rect(sheet, ox + 4, 7 + dy, 1, 2, cyan_core if frame == 0 else cyan_soft)
		# Shaft & twin complementary prongs (right)
		_fill_rect(sheet, ox + 7, 6 + dy, 7, 4, outline)
		_fill_rect(sheet, ox + 7, 7 + dy, 6, 2, alloy_hi)
		_fill_rect(sheet, ox + 10, 5 + dy, 2, 2, cyan_core if frame == 0 else cyan_soft)
		_fill_rect(sheet, ox + 12, 9 + dy, 2, 2, white_hi)

	var sheet_path: String = BASE_COLLECTIBLES + "/complementary_key.png"
	_save_png(sheet, sheet_path)
	_write_two_frame_spriteframes(sheet_path, BASE_COLLECTIBLES + "/complementary_key_frames.tres", &"idle", 16, 16, 3.5)

	var icon: Image = sheet.get_region(Rect2i(0, 0, 16, 16))
	_save_png(icon, BASE_UI + "/hud_icon_complementary_key.png")


func _generate_nexus_bridge_tile() -> void:
	# 32x16 seamless industrial bridge segment (#161B1F/#232B31/#4A565E + cyan energy rail)
	var img: Image = Image.create(32, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var outline: Color = Color("#12171B")
	var deck_hi: Color = Color("#6C7D87")
	var deck_mid: Color = Color("#4A565E")
	var steel_dark: Color = Color("#232B31")
	var truss_dark: Color = Color("#161B1F")
	var cyan_rail: Color = Color("#5CF2FF")
	var amber: Color = Color("#E5A93C")

	# Top walkable deck (y=0..4)
	_fill_rect(img, 0, 0, 32, 1, deck_hi)
	_fill_rect(img, 0, 1, 32, 2, deck_mid)
	_fill_rect(img, 0, 3, 32, 1, steel_dark)
	_fill_rect(img, 0, 4, 32, 1, outline)

	# Glowing energy rail along y=5..6
	_fill_rect(img, 0, 5, 32, 2, cyan_rail)
	for x: int in range(0, 32, 8):
		_fill_rect(img, x, 5, 2, 2, amber)

	# Bottom structural girder (y=7..14)
	_fill_rect(img, 0, 7, 32, 2, steel_dark)
	_fill_rect(img, 0, 9, 32, 5, truss_dark)
	_fill_rect(img, 0, 14, 32, 1, outline)
	# Vertical ribs & hollow truss cutouts
	for rx: int in range(0, 32, 16):
		_fill_rect(img, rx, 7, 2, 7, deck_mid)
		_fill_rect(img, rx + 5, 10, 6, 3, Color(0, 0, 0, 0))
		_fill_rect(img, rx + 4, 10, 1, 3, outline)
		_fill_rect(img, rx + 11, 10, 1, 3, outline)

	_save_png(img, BASE_INTERACTABLES + "/nexus_bridge_tile.png")
