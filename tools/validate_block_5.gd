extends Node

const TEST_SAVE_PATH: String = "user://test_block_5_save.json"
const TEST_SETTINGS_PATH: String = "user://test_block_5_settings.cfg"

const EXPECTED_WAV_FILES: Array[String] = [
	"res://assets/audio/sfx/sfx_step.wav",
	"res://assets/audio/sfx/sfx_jump.wav",
	"res://assets/audio/sfx/sfx_land.wav",
	"res://assets/audio/sfx/sfx_pulse_cast.wav",
	"res://assets/audio/sfx/sfx_pulse_locked.wav",
	"res://assets/audio/sfx/sfx_water_shock.wav",
	"res://assets/audio/sfx/sfx_mob_convert.wav",
	"res://assets/audio/sfx/amb_rain_loop.wav",
	"res://assets/audio/sfx/sfx_laser_charge.wav",
	"res://assets/audio/sfx/sfx_laser_fire.wav",
	"res://assets/audio/sfx/sfx_laser_disable.wav",
	"res://assets/audio/sfx/sfx_interact.wav",
	"res://assets/audio/sfx/sfx_door_open.wav",
	"res://assets/audio/sfx/sfx_item_pickup.wav",
	"res://assets/audio/sfx/sfx_item_drop.wav",
	"res://assets/audio/sfx/sfx_ui_click.wav",
	"res://assets/audio/sfx/sfx_guide_beep.wav",
	"res://assets/audio/sfx/sfx_guide_alert.wav",
	"res://assets/audio/sfx/sfx_guide_glitch.wav",
	"res://assets/audio/sfx/sfx_nexus_tick.wav",
	"res://assets/audio/sfx/sfx_nexus_betrayal.wav",
	"res://assets/audio/sfx/sfx_nexus_complete.wav",
	"res://assets/audio/sfx/sfx_boss_hit.wav",
	"res://assets/audio/sfx/sfx_boss_shatter.wav",
	"res://assets/audio/sfx/sfx_ending_shutdown.wav",
	"res://assets/audio/sfx/sfx_ending_obedience.wav",
	"res://assets/audio/sfx/sfx_ending_crash_popup.wav",
	"res://assets/audio/sfx/sfx_drip_splash.wav",
]

var _failures: Array[String] = []
var _orig_save_path: String = ""
var _orig_settings_path: String = ""
var _orig_allow_embedded: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred(&"_run")


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		printerr("[FAIL] ", msg)
	else:
		print("[PASS] ", msg)


func _cleanup_test_files() -> void:
	for p: String in [TEST_SAVE_PATH, TEST_SAVE_PATH + ".tmp", TEST_SETTINGS_PATH]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _run() -> void:
	_orig_save_path = SaveManager.save_file_path
	_orig_settings_path = SaveManager.settings_file_path
	_orig_allow_embedded = SaveManager.allow_autosave_when_embedded
	SaveManager.save_file_path = TEST_SAVE_PATH
	SaveManager.settings_file_path = TEST_SETTINGS_PATH
	SaveManager.allow_autosave_when_embedded = false
	_cleanup_test_files()

	await _test_wav_assets_and_buses()
	await _test_main_menu_audio_and_web_contract()
	await _test_main_scene_audio_wiring_and_invariants()
	_test_export_and_landing_page_files()

	_cleanup_test_files()
	SaveManager.save_file_path = _orig_save_path
	SaveManager.settings_file_path = _orig_settings_path
	SaveManager.allow_autosave_when_embedded = _orig_allow_embedded
	SaveManager.set_master_volume(1.0, false)
	SaveManager.set_sfx_volume(1.0, false)
	SaveManager.prepare_new_game(false)

	if _failures.is_empty():
		print("[ValidateBlock5] ALL CHECKS PASSED!")
		get_tree().quit(0)
	else:
		printerr("[ValidateBlock5] FAILED (%d errors):" % _failures.size())
		for err: String in _failures:
			printerr("  - ", err)
		get_tree().quit(1)


func _test_wav_assets_and_buses() -> void:
	# 1. All 24 WAV files load cleanly with non-empty PCM data
	for path: String in EXPECTED_WAV_FILES:
		var exists: bool = ResourceLoader.exists(path)
		_assert(exists, "WAV exists: %s" % path)
		if exists:
			var stream: AudioStreamWAV = load(path) as AudioStreamWAV
			_assert(stream != null, "WAV loads as AudioStreamWAV: %s" % path)
			if stream != null:
				_assert(stream.get_length() > 0.04, "WAV has non-empty length (%.2fs): %s" % [stream.get_length(), path])
				if path.ends_with("amb_rain_loop.wav"):
					_assert(stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "amb_rain_loop.wav uses LOOP_FORWARD")

	# 2. Buses strictly Master + SFX, respecting SaveManager settings.cfg
	var master_idx: int = AudioServer.get_bus_index(&"Master")
	var sfx_idx: int = AudioServer.get_bus_index(&"SFX")
	_assert(master_idx == 0, "Master bus exists at index 0")
	_assert(sfx_idx == 1, "SFX bus exists at index 1")
	_assert(AudioServer.get_bus_send(sfx_idx) == &"Master", "SFX bus routes into Master")
	_assert(AudioServer.bus_count == 2, "Only Master and SFX buses exist (bus_count=%d)" % AudioServer.bus_count)

	SaveManager.set_master_volume(0.65, true)
	SaveManager.set_sfx_volume(0.45, true)
	_assert(FileAccess.file_exists(TEST_SETTINGS_PATH), "user://settings.cfg persists audio volumes")
	_assert(absf(db_to_linear(AudioServer.get_bus_volume_db(master_idx)) - 0.65) < 0.03, "Master bus volume reflects SaveManager slider")
	_assert(absf(db_to_linear(AudioServer.get_bus_volume_db(sfx_idx)) - 0.45) < 0.03, "SFX bus volume reflects SaveManager slider")
	SaveManager.set_master_volume(1.0, false)
	SaveManager.set_sfx_volume(1.0, false)
	await get_tree().process_frame


func _test_main_menu_audio_and_web_contract() -> void:
	var menu_scene: PackedScene = load("res://scenes/main_menu.tscn") as PackedScene
	_assert(menu_scene != null, "MainMenu scene loads cleanly")
	var menu: MainMenu = menu_scene.instantiate() as MainMenu
	add_child(menu)
	await get_tree().process_frame

	var violations: Array[String] = []
	var player_count: int = _audit_audio_nodes(menu, false, violations)
	_assert(player_count >= 2, "MainMenu + SettingsPanel expose AudioStreamPlayers (%d)" % player_count)
	_assert(violations.is_empty(), "MainMenu audio bus/UI invariants clean: %s" % str(violations))

	menu.queue_free()
	await get_tree().process_frame


func _test_main_scene_audio_wiring_and_invariants() -> void:
	SaveManager.prepare_new_game(false)
	var main_scene: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_assert(main_scene != null, "res://scenes/main.tscn loads cleanly")
	var world: WorldController = main_scene.instantiate() as WorldController
	add_child(world)
	await get_tree().process_frame
	await get_tree().process_frame

	# Dev-mode disabled invariant
	_assert(WorldController.DEV_MODE_ENABLED == false, "WorldController.DEV_MODE_ENABLED == false")

	# Audit EVERY AudioStreamPlayer / AudioStreamPlayer2D in main.tscn
	var violations: Array[String] = []
	var total_players: int = _audit_audio_nodes(world, false, violations)
	_assert(total_players >= 15, "main.tscn contains wired audio players (%d found)" % total_players)
	_assert(violations.is_empty(), "Zero audio bus or CanvasLayer AudioStreamPlayer2D violations: %s" % str(violations))

	# WeatherController rain ambience gating (sheltered vs surface rain)
	var weather: WeatherController = world.get_node(^"WeatherController") as WeatherController
	_assert(weather != null and weather.get_rain_audio_player() != null, "WeatherController has RainAmbiencePlayer")
	weather.set_sheltered(true)
	TimeManager.set_phase(TimeManager.Phase.NIGHT)
	await get_tree().process_frame
	_assert(not weather.is_rain_audio_active(), "Rain ambience stays silent in sheltered room")
	weather.set_sheltered(false)
	await get_tree().process_frame
	_assert(weather.is_rain_audio_active(), "Rain ambience activates when raining outdoors")
	TimeManager.set_phase(TimeManager.Phase.DAY)
	await get_tree().process_frame
	_assert(not weather.is_rain_audio_active(), "Rain ambience stops when rain ends")

	# Player audio triggers (pulse cast, damage shock, locked pulse fail, item drop)
	var player: Player = world.get_node(^"Player") as Player
	var action_sfx: AudioStreamPlayer2D = player.get_node_or_null(^"ActionSfxPlayer") as AudioStreamPlayer2D
	var shock_sfx: AudioStreamPlayer2D = player.get_node_or_null(^"ShockSfxPlayer") as AudioStreamPlayer2D
	_assert(action_sfx != null and action_sfx.bus == &"SFX", "Player ActionSfxPlayer on SFX bus")
	_assert(shock_sfx != null and shock_sfx.bus == &"SFX", "Player ShockSfxPlayer on SFX bus")

	_assert(player.try_cast_pulse(), "Player pulse cast succeeds at full energy")
	_assert(action_sfx.stream == Player.SFX_PULSE_CAST, "Pulse cast loads sfx_pulse_cast.wav")

	player.pulse_energy = 10.0
	player.apply_instant_damage(10.0, &"water")
	_assert(player.is_pulse_regen_locked(), "Damage locks pulse regen for 3.0s")
	_assert(not player.try_cast_pulse(), "Pulse cast fails while energy < cost / locked")
	_assert(action_sfx.stream == Player.SFX_PULSE_LOCKED, "Locked/empty pulse plays sfx_pulse_locked.wav")

	GameState.item_dropped.emit({"type": &"relic", "id": &"test"})
	_assert(action_sfx.stream == Player.SFX_ITEM_DROP, "GameState.item_dropped plays sfx_item_drop.wav")

	# GuideHUD SFX routing (DIALOG, WARNING, SYSTEM_GLITCH)
	var guide_hud: GuideHUD = world.get_node(^"GuideHUD") as GuideHUD
	var guide_sfx: AudioStreamPlayer = guide_hud.get_node_or_null(^"GuideSfxPlayer") as AudioStreamPlayer
	_assert(guide_sfx != null and guide_sfx.bus == &"SFX", "GuideHUD GuideSfxPlayer is AudioStreamPlayer on SFX bus")
	GuideManager.push_message("Teste neutro", GuideManager.MessageType.DIALOG, 2.0)
	_assert(guide_sfx.stream == GuideHUD.SFX_GUIDE_BEEP, "GuideHUD DIALOG triggers sfx_guide_beep.wav")
	GuideManager.push_warning("Teste alerta", 2.0)
	_assert(guide_sfx.stream == GuideHUD.SFX_GUIDE_ALERT, "GuideHUD WARNING triggers sfx_guide_alert.wav")
	GuideManager.push_message("Teste glitch", GuideManager.MessageType.SYSTEM_GLITCH, 2.0)
	_assert(guide_sfx.stream == GuideHUD.SFX_GUIDE_GLITCH, "GuideHUD SYSTEM_GLITCH triggers sfx_guide_glitch.wav")

	# NexusTerminalScreen countdown tick, betrayal 50% SFX, and completion 100% SFX
	var nexus: NexusTerminalScreen = world.get_node(^"NexusTerminalScreen") as NexusTerminalScreen
	var nexus_sfx: AudioStreamPlayer = nexus.get_node_or_null(^"NexusSfxPlayer") as AudioStreamPlayer
	_assert(nexus_sfx != null and nexus_sfx.bus == &"SFX", "NexusTerminalScreen NexusSfxPlayer is AudioStreamPlayer on SFX bus")
	_assert(nexus_sfx.process_mode == Node.PROCESS_MODE_ALWAYS, "NexusSfxPlayer runs under PROCESS_MODE_ALWAYS")

	var player_hud: PlayerHUD = world.get_node(^"PlayerHUD") as PlayerHUD
	var hud_sfx: AudioStreamPlayer = player_hud.get_node_or_null(^"HudSfxPlayer") as AudioStreamPlayer
	_assert(hud_sfx != null and hud_sfx.bus == &"SFX", "PlayerHUD HudSfxPlayer is AudioStreamPlayer on SFX bus")

	GameState.acquire_restore_drive(&"test_restore_drive")
	_assert(hud_sfx.stream == PlayerHUD.SFX_ITEM_PICKUP, "Item pickup triggers sfx_item_pickup.wav on PlayerHUD")
	nexus.open_terminal()
	_assert(nexus.start_restoration(), "NexusTerminal starts 10s restoration with RestoreDrive")
	_assert(nexus_sfx.stream == NexusTerminalScreen.SFX_NEXUS_TICK, "NexusTerminal start triggers sfx_nexus_tick.wav")
	nexus.advance_for_test(5.05, 0.25)
	_assert(nexus.get_phase() == NexusTerminalScreen.ScreenPhase.HIJACK_FLASH, "NexusTerminal enters HIJACK_FLASH at 5.0s")
	_assert(nexus_sfx.stream == NexusTerminalScreen.SFX_NEXUS_BETRAYAL, "NexusTerminal betrayal triggers sfx_nexus_betrayal.wav")
	nexus.advance_for_test(0.8, 0.2)

	# HostileEncounterController boss hit & shatter SFX
	var boss_ctrl: HostileEncounterController = world.get_node(^"HostileEncounterController") as HostileEncounterController
	var boss_sfx: AudioStreamPlayer2D = boss_ctrl.get_node_or_null(^"BossSfxPlayer") as AudioStreamPlayer2D
	_assert(boss_sfx != null and boss_sfx.bus == &"SFX", "HostileEncounterController BossSfxPlayer on SFX bus")
	var core_box: HostileDialogBox = boss_ctrl.get_core_box()
	if core_box == null:
		GuideManager.request_hostile_ui(player.global_position)
		await get_tree().process_frame
		core_box = boss_ctrl.get_core_box()
	_assert(core_box != null, "HostileCoreBox spawned for boss SFX check")
	if core_box != null:
		core_box.receive_correction_pulse(player.global_position)
		_assert(boss_sfx.stream == HostileEncounterController.SFX_BOSS_HIT, "Boss hit triggers sfx_boss_hit.wav")
		core_box.shatter()
		_assert(boss_sfx.stream == HostileEncounterController.SFX_BOSS_SHATTER, "Boss shatter triggers sfx_boss_shatter.wav")
	await get_tree().process_frame

	# Complete 50% -> 100% Nexus restoration SFX
	nexus.open_terminal()
	_assert(nexus.start_restoration(), "NexusTerminal resumes 50% -> 100% after Guide terminated")
	nexus.advance_for_test(10.1, 0.5)
	_assert(nexus_sfx.stream == NexusTerminalScreen.SFX_NEXUS_COMPLETE, "NexusTerminal 100% completion triggers sfx_nexus_complete.wav")

	# EndingThreeScreen crash pop-up SFX + Web vs Desktop termination contract
	var ending3: EndingThreeScreen = world.get_node(^"EndingThreeScreen") as EndingThreeScreen
	var ending3_popup_sfx: AudioStreamPlayer = ending3.get_node_or_null(^"EndingThreePopupSfxPlayer") as AudioStreamPlayer
	_assert(ending3_popup_sfx != null and ending3_popup_sfx.bus == &"SFX" and ending3_popup_sfx.process_mode == Node.PROCESS_MODE_ALWAYS, "EndingThreeScreen EndingThreePopupSfxPlayer on SFX bus under PROCESS_MODE_ALWAYS")
	_assert(ending3.resolve_terminate_action(true) == &"reload_main_menu", "EndingThreeScreen redirects to MainMenu on Web")
	_assert(ending3.resolve_terminate_action(false) == &"quit_desktop", "EndingThreeScreen quits cleanly on Desktop")
	ending3.suppress_quit_for_test = true
	ending3.present_critical_crash_ending()
	_assert(ending3.is_crash_visible(), "EndingThreeScreen presents cleanly")
	_assert(ending3_popup_sfx.stream == EndingThreeScreen.SFX_ENDING_CRASH_POPUP, "EndingThreeScreen crash pop-up triggers sfx_ending_crash_popup.wav")
	ending3._on_terminate_pressed()
	_assert(not FileAccess.file_exists(TEST_SAVE_PATH), "EndingThreeScreen wipes savegame on terminate")

	# EndingScreen per-ending SFX + highlighted Fim 2 explore button
	var ending_screen: EndingScreen = world.get_node(^"EndingScreen") as EndingScreen
	var ending_sfx: AudioStreamPlayer = ending_screen.get_node_or_null(^"EndingSfxPlayer") as AudioStreamPlayer
	var ending_ui_sfx: AudioStreamPlayer = ending_screen.get_node_or_null(^"EndingUiSfxPlayer") as AudioStreamPlayer
	_assert(ending_sfx != null and ending_sfx.bus == &"SFX" and ending_sfx.process_mode == Node.PROCESS_MODE_ALWAYS, "EndingScreen EndingSfxPlayer on SFX bus under PROCESS_MODE_ALWAYS")
	_assert(ending_ui_sfx != null and ending_ui_sfx.bus == &"SFX", "EndingScreen EndingUiSfxPlayer on SFX bus")
	ending_screen.present_ending(GameState.EndingType.SHUTDOWN)
	_assert(ending_sfx.stream == EndingScreen.SFX_ENDING_SHUTDOWN, "Ending 1 SHUTDOWN plays sfx_ending_shutdown.wav")
	ending_screen.dismiss()
	ending_screen.present_ending(GameState.EndingType.OBEDIENCE)
	_assert(ending_sfx.stream == EndingScreen.SFX_ENDING_OBEDIENCE, "Ending 2 OBEDIENCE plays sfx_ending_obedience.wav")
	_assert(ending_screen._explore_button.visible and ending_screen._explore_button.text == "Continuar Explorando", "Ending 2 exposes highlighted 'Continuar Explorando' primary option")
	ending_screen.dismiss()

	# Ruins WaterDripHazard audio bus check
	var r_detour: BaseRoom = world._rooms.get(&"s2_ruins_detour", null) as BaseRoom
	var drip_node: WaterDripHazard = null
	if r_detour != null and r_detour.entities_container != null:
		for ch_r: Node in r_detour.entities_container.get_children():
			if ch_r is WaterDripHazard:
				drip_node = ch_r as WaterDripHazard
				break
	_assert(drip_node != null, "s2_ruins_detour spawns WaterDripHazard")
	if drip_node != null:
		var drip_sfx: AudioStreamPlayer2D = drip_node.get_node_or_null(^"DripSfxPlayer") as AudioStreamPlayer2D
		_assert(drip_sfx != null and drip_sfx.bus == &"SFX" and drip_sfx.stream == WaterDripHazard.SFX_DRIP_SPLASH, "WaterDripHazard DripSfxPlayer on SFX bus with sfx_drip_splash.wav")

	world.queue_free()
	await get_tree().process_frame


func _test_export_and_landing_page_files() -> void:
	# project.godot checks
	var proj_text: String = FileAccess.get_file_as_string("res://project.godot")
	_assert(proj_text.contains("viewport_width=1280"), "project.godot viewport_width=1280")
	_assert(proj_text.contains("viewport_height=720"), "project.godot viewport_height=720")
	_assert(proj_text.contains('window/stretch/mode="canvas_items"'), "project.godot stretch mode canvas_items")
	_assert(
		proj_text.contains('window/stretch/aspect="keep"') or String(ProjectSettings.get_setting("display/window/stretch/aspect", "keep")) == "keep",
		"project.godot stretch aspect keep"
	)
	_assert(proj_text.contains("default_texture_filter=0"), "project.godot texture filter Nearest (0)")
	_assert(
		proj_text.contains('renderer/rendering_method.web="gl_compatibility"') or String(ProjectSettings.get_setting("rendering/renderer/rendering_method.web", "gl_compatibility")) == "gl_compatibility",
		"project.godot Web renderer gl_compatibility"
	)

	# export_presets.cfg checks
	_assert(FileAccess.file_exists("res://export_presets.cfg"), "export_presets.cfg exists")
	var presets_text: String = FileAccess.get_file_as_string("res://export_presets.cfg")
	_assert(presets_text.contains('platform="Windows Desktop"'), "export_presets.cfg configures Windows Desktop")
	_assert(presets_text.contains('platform="Web"'), "export_presets.cfg configures Web (HTML5)")
	_assert(presets_text.contains('export_path="docs/play/index.html"'), "Web preset exports to docs/play/index.html")
	_assert(presets_text.contains("variant/thread_support=false"), "Web preset single-threaded for GitHub Pages")

	# Web guard presence across menus & SaveManager
	for script_path: String in [
		"res://scenes/main_menu.gd",
		"res://ui/pause_menu.gd",
		"res://ui/ending_three_screen.gd",
		"res://ui/loading_screen.gd",
		"res://autoloads/SaveManager.gd",
	]:
		var src: String = FileAccess.get_file_as_string(script_path)
		_assert(src.contains('OS.has_feature("web")'), "OS.has_feature('web') guard present in %s" % script_path)

	# GitHub Pages static site checks
	_assert(FileAccess.file_exists("res://docs/index.html"), "docs/index.html exists")
	_assert(FileAccess.file_exists("res://docs/styles.css"), "docs/styles.css exists")
	_assert(FileAccess.file_exists("res://docs/.nojekyll"), "docs/.nojekyll exists")
	var html: String = FileAccess.get_file_as_string("res://docs/index.html")
	_assert(html.contains("The Glorious One"), "Landing page presents The Glorious One")
	_assert(html.contains("./play/index.html"), "Landing page links to Web build ./play/index.html")
	_assert(html.contains("UEA"), "Landing page contains UEA-EST academic credits")
	_assert(
		not html.contains("cdn.") and not html.contains("unpkg.com") and not html.contains("fonts.googleapis") and not html.contains("<script"),
		"Landing page has zero external CDN dependencies"
	)
	for token: String in ["<kbd>A</kbd>", "<kbd>D</kbd>", "<kbd>Shift</kbd>", "<kbd>Espaço</kbd>", "<kbd>E</kbd>", "<kbd>F</kbd>", "<kbd>LMB</kbd>", "<kbd>X</kbd>", "<kbd>I</kbd>", "<kbd>G</kbd>", "<kbd>Q</kbd>", "<kbd>Esc</kbd>"]:
		_assert(html.contains(token), "Landing page documents control %s" % token)


func _audit_audio_nodes(node: Node, inside_canvas_layer: bool, violations: Array[String]) -> int:
	var in_ui: bool = inside_canvas_layer or (node is CanvasLayer)
	var count: int = 0

	if node is AudioStreamPlayer:
		var p: AudioStreamPlayer = node as AudioStreamPlayer
		count += 1
		if p.bus != &"Master" and p.bus != &"SFX":
			violations.append("Invalid bus '%s' on %s" % [String(p.bus), node.get_path()])
	elif node is AudioStreamPlayer2D:
		var p2d: AudioStreamPlayer2D = node as AudioStreamPlayer2D
		count += 1
		if p2d.bus != &"Master" and p2d.bus != &"SFX":
			violations.append("Invalid bus '%s' on %s" % [String(p2d.bus), node.get_path()])
		if in_ui:
			violations.append("Forbidden AudioStreamPlayer2D inside CanvasLayer: %s" % node.get_path())

	for child: Node in node.get_children():
		count += _audit_audio_nodes(child, in_ui, violations)
	return count
