extends SceneTree

# Block 2.5 — Interativos & Colecionaveis Pixel-Art Generator (Godot Headless)
#
# Strict pixel-art rules:
# - PNG-32 RGBA with clean alpha (zero mixels, no fractional scaling).
# - Official palettes from ASSET_SPEC.md:
#     Base/Door/Capsule/Sensors: #495866 | OFF #D94141 | ON #4AF2A1 | Pulse #5CF2FF
#     Warning Sign:              #F2B705 | #1E1E22 | #FF3B3B
#     False Memory:              #FFD659 | #FFF4B8 | #C4811E
#     Quantum Key:               #D85CFF | #5CF2FF | #2D1B4E
#     Document / Pendrive:       #DCE4E8 | #3D4C57 | #47D18C
# - Collectibles are 16x16 with inner silhouette strictly within 8x8..12x12.

const INTERACTABLES_DIR: String = "res://assets/sprites/interactables"
const COLLECTIBLES_DIR: String = "res://assets/sprites/collectibles"

const COL_TRANSPARENT: Color = Color(0.0, 0.0, 0.0, 0.0)

# Shared Metallic / Hardware palette (anchored on #495866)
const COL_METAL_OUTLINE: Color = Color("#1B2229")
const COL_METAL_DARK: Color = Color("#2D3842")
const COL_METAL_BASE: Color = Color("#495866")
const COL_METAL_LIGHT: Color = Color("#718596")
const COL_METAL_SPEC: Color = Color("#9FB2C2")
const COL_INTERIOR: Color = Color("#12181E")

# State LEDs & Accents
const COL_OFF: Color = Color("#D94141")
const COL_OFF_DARK: Color = Color("#7A2024")
const COL_ON: Color = Color("#4AF2A1")
const COL_ON_DARK: Color = Color("#1E7A50")
const COL_PULSE: Color = Color("#5CF2FF")
const COL_PULSE_DARK: Color = Color("#1F6B82")
const COL_PULSE_WHITE: Color = Color("#E6FAFF")

# RSA Terminal CRT tones (ASSET_SPEC.md)
const COL_CRT_BG: Color = Color("#08120C")
const COL_CRT_GREEN: Color = Color("#58F287")
const COL_CRT_WARN: Color = Color("#FFD166")

# Warning Sign palette
const COL_SIGN_YELLOW: Color = Color("#F2B705")
const COL_SIGN_YELLOW_DARK: Color = Color("#B58104")
const COL_SIGN_DARK: Color = Color("#1E1E22")
const COL_SIGN_RED: Color = Color("#FF3B3B")
const COL_SIGN_RED_DIM: Color = Color("#751B1B")

# Collectible: False Memory
const COL_MEM_OUTLINE: Color = Color("#59360B")
const COL_MEM_DARK: Color = Color("#C4811E")
const COL_MEM_MID: Color = Color("#FFD659")
const COL_MEM_HIGH: Color = Color("#FFF4B8")

# Collectible: Quantum Key
const COL_KEY_DARK: Color = Color("#2D1B4E")
const COL_KEY_MAGENTA: Color = Color("#D85CFF")
const COL_KEY_CYAN: Color = Color("#5CF2FF")
const COL_KEY_WHITE: Color = Color("#F5E8FF")

# Collectible: Document / Pendrive
const COL_DOC_OUTLINE: Color = Color("#1D262D")
const COL_DOC_DARK: Color = Color("#3D4C57")
const COL_DOC_LIGHT: Color = Color("#DCE4E8")
const COL_DOC_GREEN: Color = Color("#47D18C")

# World [E] Prompt
const COL_PROMPT_BG: Color = Color("#10161D")
const COL_PROMPT_SHADOW: Color = Color("#1F3545")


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

	func pbox(x0: int, y0: int, x1: int, y1: int, col: Color) -> void:
		for x: int in range(x0, x1 + 1):
			pset(x, y0, col)
			pset(x, y1, col)
		for y: int in range(y0, y1 + 1):
			pset(x0, y, col)
			pset(x1, y, col)

	func phline(x0: int, x1: int, y: int, col: Color) -> void:
		for x: int in range(mini(x0, x1), maxi(x0, x1) + 1):
			pset(x, y, col)

	func pvline(x: int, y0: int, y1: int, col: Color) -> void:
		for y: int in range(mini(y0, y1), maxi(y0, y1) + 1):
			pset(x, y, col)

	func save_png(res_path: String) -> void:
		var abs_path: String = ProjectSettings.globalize_path(res_path)
		var dir_path: String = abs_path.get_base_dir()
		DirAccess.make_dir_recursive_absolute(dir_path)
		var err: Error = img.save_png(abs_path)
		assert(err == OK, "Failed to save PNG: " + res_path)
		print("Generated PNG: ", res_path, " (", w, "x", h, ")")


func _init() -> void:
	call_deferred(&"_generate_all")


func _generate_all() -> void:
	_gen_wake_capsule()
	_gen_bulkhead_door()
	_gen_rsa_terminal()
	_gen_switch_lever()
	_gen_pulse_sensor()
	_gen_warning_sign()
	_gen_interact_prompt_e()

	_gen_false_memory()
	_gen_quantum_key()
	_gen_data_document()

	print("ALL_BLOCK2_5_SPRITES_GENERATED")
	quit(0)


# ---------------------------------------------------------------------------
# 1. Wake Capsule (64x48 -> 2 frames of 32x48: closed, open)
# ---------------------------------------------------------------------------
func _gen_wake_capsule() -> void:
	var c: PixelCanvas = PixelCanvas.new(64, 48)
	for frame_idx: int in range(2):
		var ox: int = frame_idx * 32
		var is_open: bool = (frame_idx == 1)

		# Top conduit pipe
		c.prect(ox + 12, 0, ox + 19, 3, COL_METAL_DARK)
		c.pvline(ox + 13, 0, 3, COL_METAL_BASE)
		c.pvline(ox + 14, 0, 3, COL_METAL_LIGHT)
		c.pvline(ox + 12, 0, 3, COL_METAL_OUTLINE)
		c.pvline(ox + 19, 0, 3, COL_METAL_OUTLINE)

		# Outer pod shell (x: 4..27, y: 4..45)
		c.prect(ox + 4, 4, ox + 27, 45, COL_METAL_BASE)
		c.pbox(ox + 4, 4, ox + 27, 45, COL_METAL_OUTLINE)
		# Bevel corners
		c.pset(ox + 4, 4, COL_TRANSPARENT)
		c.pset(ox + 27, 4, COL_TRANSPARENT)
		c.pset(ox + 5, 5, COL_METAL_OUTLINE)
		c.pset(ox + 26, 5, COL_METAL_OUTLINE)

		# Side metallic shading
		c.prect(ox + 5, 6, ox + 7, 41, COL_METAL_LIGHT)
		c.prect(ox + 24, 6, ox + 26, 41, COL_METAL_DARK)
		c.phline(ox + 6, ox + 25, 5, COL_METAL_LIGHT)
		c.phline(ox + 6, ox + 25, 6, COL_METAL_BASE)

		# Heavy base plinth resting on floor (y: 42..47)
		c.prect(ox + 2, 42, ox + 29, 47, COL_METAL_DARK)
		c.pbox(ox + 2, 42, ox + 29, 47, COL_METAL_OUTLINE)
		c.phline(ox + 3, ox + 28, 43, COL_METAL_BASE)
		c.phline(ox + 4, ox + 27, 44, COL_METAL_LIGHT)
		# Base bolts
		c.pset(ox + 4, 45, COL_METAL_SPEC)
		c.pset(ox + 27, 45, COL_METAL_SPEC)

		# Top status LED bar
		var led_col: Color = COL_ON if is_open else COL_OFF
		var led_dim: Color = COL_ON_DARK if is_open else COL_OFF_DARK
		c.prect(ox + 11, 7, ox + 20, 9, COL_METAL_OUTLINE)
		c.phline(ox + 12, ox + 19, 8, led_dim)
		c.phline(ox + 13, ox + 18, 8, led_col)

		# Chamber recess (x: 8..23, y: 11..40)
		c.prect(ox + 8, 11, ox + 23, 40, COL_METAL_OUTLINE)
		if not is_open:
			# Sealed frosted cryo-glass
			c.prect(ox + 9, 12, ox + 22, 39, COL_PULSE_DARK)
			c.prect(ox + 10, 13, ox + 21, 38, Color("#2A7D94"))
			# Subtle internal silhouette & vertical glow bars
			c.prect(ox + 13, 18, ox + 18, 34, Color("#1D596B"))
			c.prect(ox + 14, 15, ox + 17, 17, Color("#22687D"))
			# Diagonal specular glass streaks
			for s: int in range(6):
				c.pset(ox + 10 + s, 14 + s, COL_PULSE)
				c.pset(ox + 11 + s, 14 + s, COL_PULSE_WHITE)
				c.pset(ox + 15 + s, 26 + s, COL_PULSE)
			# Mid horizontal seal bar
			c.prect(ox + 8, 24, ox + 23, 26, COL_METAL_DARK)
			c.phline(ox + 9, ox + 22, 25, COL_METAL_BASE)
			c.pset(ox + 15, 25, COL_OFF)
			c.pset(ox + 16, 25, COL_OFF)
		else:
			# Open hollow chamber
			c.prect(ox + 9, 12, ox + 22, 39, COL_INTERIOR)
			# Inner ribs & back cushion tubes
			for ry: int in [15, 20, 25, 30, 35]:
				c.phline(ox + 10, ox + 21, ry, Color("#1D2630"))
			# Residual cyan energy filaments along inner side rails
			c.pvline(ox + 9, 13, 38, COL_PULSE_DARK)
			c.pvline(ox + 22, 13, 38, COL_PULSE_DARK)
			c.pset(ox + 9, 16, COL_PULSE)
			c.pset(ox + 9, 28, COL_PULSE)
			c.pset(ox + 22, 16, COL_PULSE)
			c.pset(ox + 22, 28, COL_PULSE)
			# Floor grating inside open pod
			c.prect(ox + 10, 37, ox + 21, 39, COL_METAL_DARK)
			c.phline(ox + 11, ox + 20, 38, COL_METAL_BASE)
			# Slid-open glass rim tucked at right edge
			c.prect(ox + 24, 12, ox + 26, 39, COL_PULSE_DARK)
			c.pvline(ox + 25, 13, 38, COL_PULSE)
			c.pbox(ox + 24, 12, ox + 26, 39, COL_METAL_OUTLINE)

	c.save_png(INTERACTABLES_DIR + "/wake_capsule.png")


# ---------------------------------------------------------------------------
# 2. Bulkhead Door (128x48 -> 4 frames of 32x48: locked, opening_1, opening_2, open)
# ---------------------------------------------------------------------------
func _gen_bulkhead_door() -> void:
	var c: PixelCanvas = PixelCanvas.new(128, 48)
	var open_heights: Array[int] = [0, 12, 26, 38] # pixels retracted from bottom

	for frame_idx: int in range(4):
		var ox: int = frame_idx * 32
		var is_locked: bool = (frame_idx == 0)
		var retract: int = open_heights[frame_idx]

		# Outer doorframe (left/right pillars x: 2..5 and 26..29, top header y: 0..6)
		c.prect(ox + 2, 0, ox + 29, 6, COL_METAL_BASE)
		c.prect(ox + 2, 0, ox + 5, 47, COL_METAL_BASE)
		c.prect(ox + 26, 0, ox + 29, 47, COL_METAL_BASE)

		# Highlights & shadows on pillars
		c.pvline(ox + 3, 1, 46, COL_METAL_LIGHT)
		c.pvline(ox + 5, 6, 46, COL_METAL_DARK)
		c.pvline(ox + 26, 6, 46, COL_METAL_DARK)
		c.pvline(ox + 28, 1, 46, COL_METAL_DARK)
		c.phline(ox + 3, ox + 28, 1, COL_METAL_LIGHT)
		c.phline(ox + 6, ox + 25, 6, COL_METAL_OUTLINE)

		# Frame outlines
		c.pbox(ox + 2, 0, ox + 29, 47, COL_METAL_OUTLINE)
		c.pvline(ox + 5, 6, 47, COL_METAL_OUTLINE)
		c.pvline(ox + 26, 6, 47, COL_METAL_OUTLINE)

		# Clear open aperture (interior stays transparent when retracted!)
		c.prect(ox + 6, 7, ox + 25, 47, COL_TRANSPARENT)

		# Status beacon on header & side strips
		var led_col: Color = COL_OFF if is_locked else COL_ON
		var led_dim: Color = COL_OFF_DARK if is_locked else COL_ON_DARK
		c.prect(ox + 11, 2, ox + 20, 4, COL_METAL_OUTLINE)
		c.phline(ox + 12, ox + 19, 3, led_dim)
		c.phline(ox + 13, ox + 18, 3, led_col)
		# Side indicator pips
		for py: int in [14, 24, 34]:
			c.pset(ox + 4, py, led_col)
			c.pset(ox + 27, py, led_col)

		# Retracting bulkhead shutter leaf (y: 7 .. 47 - retract)
		var leaf_bottom: int = 47 - retract
		if leaf_bottom >= 9:
			c.prect(ox + 6, 7, ox + 25, leaf_bottom, COL_METAL_BASE)
			c.prect(ox + 7, 7, ox + 9, leaf_bottom - 1, COL_METAL_LIGHT)
			c.prect(ox + 22, 7, ox + 24, leaf_bottom - 1, COL_METAL_DARK)
			# Armored horizontal ribs
			var rib_y: int = leaf_bottom - 6
			while rib_y >= 10:
				c.phline(ox + 7, ox + 24, rib_y, COL_METAL_DARK)
				c.phline(ox + 7, ox + 24, rib_y - 1, COL_METAL_LIGHT)
				rib_y -= 9
			# Center vertical lock seam
			c.pvline(ox + 15, 7, leaf_bottom - 1, COL_METAL_DARK)
			c.pvline(ox + 16, 7, leaf_bottom - 1, COL_METAL_OUTLINE)
			# Center lock core emblem (visible while leaf tall enough)
			var core_y: int = leaf_bottom - 20
			if core_y >= 10 and core_y + 4 <= leaf_bottom - 2:
				c.prect(ox + 12, core_y, ox + 19, core_y + 4, COL_METAL_OUTLINE)
				c.prect(ox + 13, core_y + 1, ox + 18, core_y + 3, COL_METAL_DARK)
				c.phline(ox + 14, ox + 17, core_y + 2, led_col)
			# Bottom hazard lip of shutter
			c.prect(ox + 6, leaf_bottom - 2, ox + 25, leaf_bottom, COL_METAL_DARK)
			c.phline(ox + 6, ox + 25, leaf_bottom, COL_METAL_OUTLINE)
			for hx: int in range(7, 25, 4):
				c.pset(ox + hx, leaf_bottom - 1, led_col)
				c.pset(ox + hx + 1, leaf_bottom - 1, led_col)

	c.save_png(INTERACTABLES_DIR + "/bulkhead_door.png")


# ---------------------------------------------------------------------------
# 3. RSA Terminal (96x32 -> 3 frames of 32x32: off, active, decrypted)
# ---------------------------------------------------------------------------
func _gen_rsa_terminal() -> void:
	var c: PixelCanvas = PixelCanvas.new(96, 32)
	for frame_idx: int in range(3):
		var ox: int = frame_idx * 32

		# Pedestal base (y: 23..31)
		c.prect(ox + 5, 23, ox + 26, 31, COL_METAL_DARK)
		c.pbox(ox + 5, 23, ox + 26, 31, COL_METAL_OUTLINE)
		c.prect(ox + 7, 24, ox + 24, 29, COL_METAL_BASE)
		# Vent slats on pedestal
		for vy: int in [26, 28]:
			c.phline(ox + 9, ox + 18, vy, COL_METAL_OUTLINE)
		# Quantum Key reader slot on right side of pedestal
		c.prect(ox + 20, 25, ox + 24, 29, COL_METAL_OUTLINE)
		if frame_idx == 0:
			c.prect(ox + 21, 26, ox + 23, 28, COL_INTERIOR)
		elif frame_idx == 1:
			c.prect(ox + 21, 26, ox + 23, 28, COL_PULSE_DARK)
			c.pset(ox + 22, 27, COL_PULSE)
		else:
			# Quantum Key inserted & glowing
			c.prect(ox + 21, 26, ox + 23, 28, COL_KEY_MAGENTA)
			c.pset(ox + 22, 27, COL_PULSE)
			c.pset(ox + 25, 27, COL_KEY_MAGENTA)
			c.pset(ox + 26, 27, COL_PULSE)

		# Keyboard / control desk lip (y: 19..23)
		c.prect(ox + 3, 19, ox + 28, 23, COL_METAL_BASE)
		c.pbox(ox + 3, 19, ox + 28, 23, COL_METAL_OUTLINE)
		c.phline(ox + 4, ox + 27, 20, COL_METAL_LIGHT)
		# Key rows
		for kx: int in range(6, 21, 2):
			c.pset(ox + kx, 21, COL_METAL_DARK)
		# Status LED on keyboard deck
		var deck_led: Color = COL_OFF if frame_idx == 0 else (COL_CRT_WARN if frame_idx == 1 else COL_ON)
		c.pset(ox + 25, 21, deck_led)
		c.pset(ox + 26, 21, deck_led)

		# CRT monitor casing (x: 4..27, y: 2..19)
		c.prect(ox + 4, 2, ox + 27, 19, COL_METAL_BASE)
		c.pbox(ox + 4, 2, ox + 27, 19, COL_METAL_OUTLINE)
		c.phline(ox + 5, ox + 26, 3, COL_METAL_LIGHT)
		c.pvline(ox + 5, 3, 18, COL_METAL_LIGHT)
		c.pvline(ox + 26, 3, 18, COL_METAL_DARK)

		# Small antenna / receiver nub on top right
		c.prect(ox + 23, 0, ox + 25, 2, COL_METAL_OUTLINE)
		c.pset(ox + 24, 1, COL_PULSE if frame_idx == 2 else (COL_OFF if frame_idx == 0 else COL_CRT_WARN))

		# CRT Screen inner glass (x: 7..24, y: 5..16)
		c.pbox(ox + 6, 4, ox + 25, 17, COL_METAL_OUTLINE)
		c.prect(ox + 7, 5, ox + 24, 16, COL_CRT_BG)

		if frame_idx == 0:
			# OFF: dead CRT reflection & dim red power dot
			c.pset(ox + 8, 6, Color("#1A2622"))
			c.pset(ox + 9, 6, Color("#1A2622"))
			c.pset(ox + 8, 7, Color("#1A2622"))
			c.pset(ox + 23, 15, COL_OFF)
		elif frame_idx == 1:
			# ACTIVE: locked RSA prompt (amber padlock + scanlines)
			for sy: int in range(6, 16, 2):
				c.phline(ox + 8, ox + 23, sy, Color("#0F2418"))
			# Padlock shackle
			c.phline(ox + 14, ox + 17, 7, COL_CRT_WARN)
			c.pset(ox + 14, 8, COL_CRT_WARN)
			c.pset(ox + 17, 8, COL_CRT_WARN)
			# Padlock body
			c.prect(ox + 13, 9, ox + 18, 13, COL_CRT_WARN)
			c.pset(ox + 15, 11, COL_CRT_BG)
			c.pset(ox + 16, 11, COL_CRT_BG)
			# Red lock bar below
			c.phline(ox + 10, ox + 21, 15, COL_OFF)
		else:
			# DECRYPTED: bright green CRT dossier lines + cyan key badge
			for sy: int in range(5, 17, 2):
				c.phline(ox + 7, ox + 24, sy, Color("#0F291A"))
			c.phline(ox + 8, ox + 17, 6, COL_PULSE_WHITE)
			c.phline(ox + 8, ox + 22, 8, COL_CRT_GREEN)
			c.phline(ox + 8, ox + 19, 10, COL_CRT_GREEN)
			c.phline(ox + 8, ox + 21, 12, COL_ON)
			c.phline(ox + 8, ox + 15, 14, COL_PULSE)
			# Unlocked check mark at top right of screen
			c.pset(ox + 21, 7, COL_ON)
			c.pset(ox + 22, 6, COL_ON)
			c.pset(ox + 20, 6, COL_ON)

	c.save_png(INTERACTABLES_DIR + "/rsa_terminal.png")


# ---------------------------------------------------------------------------
# 4. Switch / Lever (32x16 -> 2 frames of 16x16: off, on)
# ---------------------------------------------------------------------------
func _gen_switch_lever() -> void:
	var c: PixelCanvas = PixelCanvas.new(32, 16)
	for frame_idx: int in range(2):
		var ox: int = frame_idx * 16
		var is_on: bool = (frame_idx == 1)
		var state_col: Color = COL_ON if is_on else COL_OFF
		var state_dim: Color = COL_ON_DARK if is_on else COL_OFF_DARK

		# Base housing anchored to floor (y: 10..15)
		c.prect(ox + 2, 10, ox + 13, 15, COL_METAL_BASE)
		c.pbox(ox + 2, 10, ox + 13, 15, COL_METAL_OUTLINE)
		c.phline(ox + 3, ox + 12, 11, COL_METAL_LIGHT)
		c.phline(ox + 3, ox + 12, 14, COL_METAL_DARK)
		# Center LED strip on base
		c.phline(ox + 6, ox + 9, 13, state_dim)
		c.phline(ox + 7, ox + 8, 13, state_col)

		# Pivot collar
		c.prect(ox + 6, 8, ox + 9, 10, COL_METAL_DARK)
		c.pbox(ox + 6, 8, ox + 9, 10, COL_METAL_OUTLINE)

		# Lever shaft & glowing bulb (tilted left for OFF, right for ON)
		if not is_on:
			c.pset(ox + 7, 8, COL_METAL_LIGHT)
			c.pset(ox + 6, 7, COL_METAL_LIGHT)
			c.pset(ox + 5, 6, COL_METAL_BASE)
			c.pset(ox + 7, 7, COL_METAL_OUTLINE)
			c.pset(ox + 6, 6, COL_METAL_OUTLINE)
			c.pset(ox + 4, 6, COL_METAL_OUTLINE)
			# Red handle bulb
			c.prect(ox + 2, 2, ox + 6, 5, COL_METAL_OUTLINE)
			c.prect(ox + 3, 3, ox + 5, 4, COL_OFF)
			c.pset(ox + 3, 3, Color("#FF9B9B"))
		else:
			c.pset(ox + 8, 8, COL_METAL_LIGHT)
			c.pset(ox + 9, 7, COL_METAL_LIGHT)
			c.pset(ox + 10, 6, COL_METAL_BASE)
			c.pset(ox + 8, 7, COL_METAL_OUTLINE)
			c.pset(ox + 9, 6, COL_METAL_OUTLINE)
			c.pset(ox + 11, 6, COL_METAL_OUTLINE)
			# Green handle bulb
			c.prect(ox + 9, 2, ox + 13, 5, COL_METAL_OUTLINE)
			c.prect(ox + 10, 3, ox + 12, 4, COL_ON)
			c.pset(ox + 10, 3, COL_PULSE_WHITE)

	c.save_png(INTERACTABLES_DIR + "/switch_lever.png")


# ---------------------------------------------------------------------------
# 5. Pulse Sensor (32x16 -> 2 frames of 16x16: off, on)
# ---------------------------------------------------------------------------
func _gen_pulse_sensor() -> void:
	var c: PixelCanvas = PixelCanvas.new(32, 16)
	for frame_idx: int in range(2):
		var ox: int = frame_idx * 16
		var is_on: bool = (frame_idx == 1)

		# Octagonal armored sensor mount (x: 2..13, y: 2..13)
		c.prect(ox + 3, 2, ox + 12, 13, COL_METAL_BASE)
		c.prect(ox + 2, 3, ox + 13, 12, COL_METAL_BASE)
		# Outline
		c.phline(ox + 3, ox + 12, 1, COL_METAL_OUTLINE)
		c.phline(ox + 3, ox + 12, 14, COL_METAL_OUTLINE)
		c.pvline(ox + 1, 3, 12, COL_METAL_OUTLINE)
		c.pvline(ox + 14, 3, 12, COL_METAL_OUTLINE)
		c.pset(ox + 2, 2, COL_METAL_OUTLINE)
		c.pset(ox + 13, 2, COL_METAL_OUTLINE)
		c.pset(ox + 2, 13, COL_METAL_OUTLINE)
		c.pset(ox + 13, 13, COL_METAL_OUTLINE)

		# Top bevel highlight & bottom shadow
		c.phline(ox + 4, ox + 11, 2, COL_METAL_LIGHT)
		c.phline(ox + 4, ox + 11, 13, COL_METAL_DARK)

		# Inner receiver dish (x: 4..11, y: 4..11)
		c.prect(ox + 4, 4, ox + 11, 11, COL_METAL_OUTLINE)
		if not is_on:
			c.prect(ox + 5, 5, ox + 10, 10, COL_INTERIOR)
			# Uncharged cyan coils + OFF red core pip
			c.pbox(ox + 5, 5, ox + 10, 10, COL_PULSE_DARK)
			c.prect(ox + 7, 7, ox + 8, 8, COL_OFF)
			# Corner inactive pips
			c.pset(ox + 3, 3, COL_OFF_DARK)
			c.pset(ox + 12, 3, COL_OFF_DARK)
			c.pset(ox + 3, 12, COL_OFF_DARK)
			c.pset(ox + 12, 12, COL_OFF_DARK)
		else:
			# Energized #5CF2FF resonance ring + bright core + #4AF2A1 latch corners
			c.prect(ox + 5, 5, ox + 10, 10, COL_PULSE_DARK)
			c.pbox(ox + 5, 5, ox + 10, 10, COL_PULSE)
			c.prect(ox + 6, 6, ox + 9, 9, COL_PULSE)
			c.prect(ox + 7, 7, ox + 8, 8, COL_PULSE_WHITE)
			# Green latched corner LEDs
			c.pset(ox + 3, 3, COL_ON)
			c.pset(ox + 12, 3, COL_ON)
			c.pset(ox + 3, 12, COL_ON)
			c.pset(ox + 12, 12, COL_ON)
			# Top harmonic prongs
			c.pset(ox + 7, 0, COL_PULSE)
			c.pset(ox + 8, 0, COL_PULSE)

	c.save_png(INTERACTABLES_DIR + "/pulse_sensor.png")


# ---------------------------------------------------------------------------
# 6. Guide Warning Sign (32x32 -> 2 frames of 16x32, aligned to 16px grid)
# ---------------------------------------------------------------------------
func _gen_warning_sign() -> void:
	var c: PixelCanvas = PixelCanvas.new(32, 32)
	for frame_idx: int in range(2):
		var ox: int = frame_idx * 16
		var beacon_on: bool = (frame_idx == 0)

		# Top red alert beacon (y: 1..4)
		c.prect(ox + 6, 1, ox + 9, 4, COL_SIGN_DARK)
		c.prect(ox + 7, 2, ox + 8, 3, COL_SIGN_RED if beacon_on else COL_SIGN_RED_DIM)
		if beacon_on:
			c.pset(ox + 7, 2, Color("#FF9E9E"))

		# Support post anchored to floor (x: 6..9, y: 18..31)
		c.prect(ox + 6, 18, ox + 9, 30, COL_SIGN_DARK)
		c.pvline(ox + 7, 18, 29, COL_METAL_BASE)
		c.pvline(ox + 8, 18, 29, COL_METAL_DARK)
		# Floor foot plate (y: 29..31)
		c.prect(ox + 3, 29, ox + 12, 31, COL_SIGN_DARK)
		c.phline(ox + 4, ox + 11, 30, COL_METAL_BASE)

		# Yellow hazard sign board (x: 1..14, y: 4..18)
		c.prect(ox + 1, 4, ox + 14, 18, COL_SIGN_DARK)
		c.prect(ox + 2, 5, ox + 13, 17, COL_SIGN_YELLOW)
		# Lower shading border on yellow plate
		c.phline(ox + 2, ox + 13, 16, COL_SIGN_YELLOW_DARK)
		c.pvline(ox + 13, 5, 16, COL_SIGN_YELLOW_DARK)

		# Red top caution trim
		c.phline(ox + 2, ox + 13, 5, COL_SIGN_RED)

		# Bold dark exclamation mark inside board
		c.prect(ox + 7, 7, ox + 8, 11, COL_SIGN_DARK)
		c.prect(ox + 7, 13, ox + 8, 14, COL_SIGN_DARK)

		# Hazard diagonal stripes along bottom edge of sign
		for sx: int in [2, 3, 6, 7, 10, 11]:
			c.pset(ox + sx, 16, COL_SIGN_DARK)
			c.pset(ox + sx + 1, 17, COL_SIGN_DARK)

	c.save_png(INTERACTABLES_DIR + "/warning_sign.png")


# ---------------------------------------------------------------------------
# 7. World [E] Indicator (32x16 -> 2 frames of 16x16, pixel-perfect keycap)
# ---------------------------------------------------------------------------
func _gen_interact_prompt_e() -> void:
	var c: PixelCanvas = PixelCanvas.new(32, 16)
	for frame_idx: int in range(2):
		var ox: int = frame_idx * 16
		var dy: int = -1 if frame_idx == 1 else 0

		# Outer rounded badge (x: 2..13, y: 2+dy..12+dy)
		c.prect(ox + 3, 2 + dy, ox + 12, 12 + dy, COL_PROMPT_BG)
		c.prect(ox + 2, 3 + dy, ox + 13, 11 + dy, COL_PROMPT_BG)

		# Cyan crisp border
		c.phline(ox + 3, ox + 12, 1 + dy, COL_PULSE)
		c.phline(ox + 3, ox + 12, 12 + dy, COL_PULSE)
		c.pvline(ox + 2, 2 + dy, 11 + dy, COL_PULSE)
		c.pvline(ox + 13, 2 + dy, 11 + dy, COL_PULSE)

		# Subtle dark inner bevel at bottom
		c.phline(ox + 3, ox + 12, 11 + dy, COL_PROMPT_SHADOW)

		# Downward pointer caret
		c.phline(ox + 6, ox + 9, 13 + dy, COL_PULSE)
		c.phline(ox + 7, ox + 8, 14 + dy, COL_PULSE)

		# Crisp 5x7 pixel glyph 'E' centered at x: 6..10, y: 4+dy..10+dy
		c.pvline(ox + 6, 4 + dy, 10 + dy, COL_PULSE_WHITE)
		c.phline(ox + 6, ox + 10, 4 + dy, COL_PULSE_WHITE)
		c.phline(ox + 6, ox + 9, 7 + dy, COL_PULSE_WHITE)
		c.phline(ox + 6, ox + 10, 10 + dy, COL_PULSE_WHITE)

	c.save_png(INTERACTABLES_DIR + "/interact_prompt_e.png")


# ---------------------------------------------------------------------------
# 8. Collectible: False Memory (32x16 -> 2 frames of 16x16, inner 10x10)
#    Palette: #FFD659, #FFF4B8, #C4811E
# ---------------------------------------------------------------------------
func _gen_false_memory() -> void:
	var c: PixelCanvas = PixelCanvas.new(32, 16)
	for frame_idx: int in range(2):
		var ox: int = frame_idx * 16
		var dy: int = -1 if frame_idx == 1 else 0

		# Diamond / hexagonal golden memory shard strictly inside x: 3..12 (10px), y: 3..12 (10px)
		# Row offsets forming a crisp 10x10 crystal
		var rows: Array = [
			[7, 8],
			[6, 9],
			[5, 10],
			[4, 11],
			[4, 11],
			[4, 11],
			[5, 10],
			[6, 9],
			[7, 8],
		]
		for i: int in range(rows.size()):
			var y: int = 4 + i + dy
			var x0: int = rows[i][0]
			var x1: int = rows[i][1]
			c.phline(ox + x0, ox + x1, y, COL_MEM_MID)
			c.pset(ox + x0, y, COL_MEM_OUTLINE)
			c.pset(ox + x1, y, COL_MEM_OUTLINE)
			if i == 0 or i == rows.size() - 1:
				c.phline(ox + x0, ox + x1, y, COL_MEM_OUTLINE)

		# Inner shading (right/bottom facet #C4811E, upper-left core #FFF4B8)
		c.pvline(ox + 10, 7 + dy, 9 + dy, COL_MEM_DARK)
		c.phline(ox + 7, ox + 9, 10 + dy, COL_MEM_DARK)
		c.pset(ox + 8, 11 + dy, COL_MEM_DARK)
		c.prect(ox + 6, 6 + dy, ox + 8, 8 + dy, COL_MEM_HIGH)
		c.pset(ox + 7, 5 + dy, COL_MEM_HIGH)

		# Animated glint sparkle within 12x12 bounds
		if frame_idx == 0:
			c.pset(ox + 3, 5 + dy, COL_MEM_HIGH)
			c.pset(ox + 12, 10 + dy, COL_MEM_MID)
		else:
			c.pset(ox + 12, 5 + dy, COL_MEM_HIGH)
			c.pset(ox + 3, 10 + dy, COL_MEM_MID)

	c.save_png(COLLECTIBLES_DIR + "/false_memory.png")


# ---------------------------------------------------------------------------
# 9. Collectible: Quantum Key (32x16 -> 2 frames of 16x16, inner 12x10)
#    Palette: #D85CFF, #5CF2FF, #2D1B4E
# ---------------------------------------------------------------------------
func _gen_quantum_key() -> void:
	var c: PixelCanvas = PixelCanvas.new(32, 16)
	for frame_idx: int in range(2):
		var ox: int = frame_idx * 16
		var dy: int = -1 if frame_idx == 1 else 0
		var core_col: Color = COL_KEY_CYAN if frame_idx == 0 else COL_KEY_WHITE
		var ring_accent: Color = COL_KEY_MAGENTA if frame_idx == 0 else COL_KEY_CYAN

		# Strictly within x: 2..13 (12px), y: 4..12 (9px)
		# Key bow (left hexagonal quantum head x: 2..7, y: 5..11)
		c.prect(ox + 3, 5 + dy, ox + 6, 11 + dy, COL_KEY_DARK)
		c.prect(ox + 2, 6 + dy, ox + 7, 10 + dy, COL_KEY_DARK)
		c.pbox(ox + 3, 6 + dy, ox + 6, 10 + dy, COL_KEY_MAGENTA)
		c.prect(ox + 4, 7 + dy, ox + 5, 9 + dy, core_col)
		c.pset(ox + 3, 6 + dy, ring_accent)

		# Key shaft (x: 7..13, y: 7..9)
		c.prect(ox + 7, 7 + dy, ox + 13, 9 + dy, COL_KEY_DARK)
		c.phline(ox + 7, ox + 12, 8 + dy, COL_KEY_CYAN)
		c.pset(ox + 12, 8 + dy, COL_KEY_MAGENTA)

		# Quantum key teeth (x: 9..13, y: 10..11)
		c.prect(ox + 9, 10 + dy, ox + 10, 11 + dy, COL_KEY_DARK)
		c.pset(ox + 9, 10 + dy, COL_KEY_MAGENTA)
		c.prect(ox + 12, 10 + dy, ox + 13, 11 + dy, COL_KEY_DARK)
		c.pset(ox + 12, 10 + dy, COL_KEY_CYAN)

		# Quantum orbital pixel pips (within 12x12)
		if frame_idx == 0:
			c.pset(ox + 4, 4 + dy, COL_KEY_CYAN)
			c.pset(ox + 11, 5 + dy, COL_KEY_MAGENTA)
		else:
			c.pset(ox + 5, 4 + dy, COL_KEY_MAGENTA)
			c.pset(ox + 10, 5 + dy, COL_KEY_CYAN)

	c.save_png(COLLECTIBLES_DIR + "/quantum_key.png")


# ---------------------------------------------------------------------------
# 10. Collectible: Document / Pendrive (32x16 -> 2 frames of 16x16, inner 10x11)
#     Palette: #DCE4E8, #3D4C57, #47D18C
# ---------------------------------------------------------------------------
func _gen_data_document() -> void:
	var c: PixelCanvas = PixelCanvas.new(32, 16)
	for frame_idx: int in range(2):
		var ox: int = frame_idx * 16
		var dy: int = -1 if frame_idx == 1 else 0

		# Strictly within x: 3..12 (10px), y: 3..13 (11px)
		# USB / data cartridge metal connector at top (x: 6..9, y: 3..5)
		c.prect(ox + 5, 3 + dy, ox + 10, 5 + dy, COL_DOC_OUTLINE)
		c.prect(ox + 6, 4 + dy, ox + 9, 5 + dy, COL_DOC_LIGHT)
		c.pset(ox + 7, 4 + dy, COL_DOC_DARK)

		# Main drive / dossier shell (x: 4..11, y: 5..13)
		c.prect(ox + 4, 5 + dy, ox + 11, 13 + dy, COL_DOC_OUTLINE)
		c.prect(ox + 5, 6 + dy, ox + 10, 12 + dy, COL_DOC_LIGHT)
		c.pvline(ox + 10, 6 + dy, 12 + dy, COL_DOC_DARK)
		c.phline(ox + 5, ox + 10, 12 + dy, COL_DOC_DARK)

		# Document data label stripes
		c.phline(ox + 6, ox + 9, 7 + dy, COL_DOC_DARK)
		c.phline(ox + 6, ox + 8, 9 + dy, COL_DOC_DARK)

		# Blinking emerald #47D18C integrity LED
		if frame_idx == 0:
			c.phline(ox + 6, ox + 8, 11 + dy, COL_DOC_GREEN)
			c.pset(ox + 6, 11 + dy, Color("#B4FAD4"))
		else:
			c.phline(ox + 6, ox + 8, 11 + dy, Color("#26754D"))
			c.pset(ox + 7, 11 + dy, COL_DOC_GREEN)

	c.save_png(COLLECTIBLES_DIR + "/data_document.png")
