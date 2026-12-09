class_name MainMenu
extends Control

const MAIN_GAME_SCENE_PATH: String = "res://scenes/main.tscn"
const CLEAR_COLOR_MENU: Color = Color("#080C12")
const ROOM_DISPLAY_NAMES: Dictionary = {
	&"s1_capsule": "CÁPSULA SUBTERRÂNEA",
	&"s1_cave": "CAVERNAS DE ACESSO",
	&"s1_shaft": "POÇO DE SUBIDA",
	&"s2_surface_west": "SUPERFÍCIE OESTE",
	&"s2_surface_central": "SUPERFÍCIE CENTRAL",
	&"s2_surface_east": "SUPERFÍCIE LESTE",
	&"s2_surface_outpost": "POSTO AVANÇADO LESTE",
	&"s2_abyss_precipice": "PRECIPÍCIO DO ABISMO",
	&"s2_ruins_detour": "RUÍNAS PROIBIDAS",
	&"s2_ruins_depths": "GALERIA SUBMERSA",
	&"s2_truth_sanctuary": "ABRIGO SUBMERSO",
	&"s3_bunker_corridor": "CORREDOR DO BUNKER",
	&"s3_bunker_vault": "COFRE DO BUNKER",
	&"s3_upper_bunker": "BUNKER SUPERIOR",
	&"s3_audit_vault": "COFRE DE CONSOLIDAÇÃO",
	&"s3_nexus_shaft": "POÇO DO NEXUS",
	&"s3_nexus_corridor": "CORREDOR DO NEXUS",
	&"s3_nexus_chamber": "CÂMARA DO NEXUS",
}
const SFX_UI_CLICK: AudioStream = preload("res://assets/audio/sfx/sfx_ui_click.wav")

@onready var _menu_card: Control = $MenuCard
@onready var _continue_button: Button = $MenuCard/ButtonList/ContinueButton
@onready var _new_game_button: Button = $MenuCard/ButtonList/NewGameButton
@onready var _settings_button: Button = $MenuCard/ButtonList/SettingsButton
@onready var _quit_button: Button = $MenuCard/ButtonList/QuitButton
@onready var _save_status_label: Label = $MenuCard/SaveStatusLabel

@onready var _confirm_overlay: Control = $ConfirmNewGameOverlay
@onready var _confirm_yes_button: Button = $ConfirmNewGameOverlay/ConfirmCard/ButtonRow/ConfirmButton
@onready var _confirm_cancel_button: Button = $ConfirmNewGameOverlay/ConfirmCard/ButtonRow/CancelButton

@onready var _settings_overlay: Control = $SettingsOverlay
@onready var _settings_panel: SettingsPanel = $SettingsOverlay/SettingsPanel

var _ui_sfx: AudioStreamPlayer = null


func _ready() -> void:
	LoadingScreen.hide_loading()
	get_tree().paused = false
	get_viewport().gui_release_focus()
	TimeManager.pause_cycle()
	RenderingServer.set_default_clear_color(CLEAR_COLOR_MENU)

	_confirm_overlay.visible = false
	_settings_overlay.visible = false

	_continue_button.focus_mode = Control.FOCUS_NONE
	_new_game_button.focus_mode = Control.FOCUS_NONE
	_settings_button.focus_mode = Control.FOCUS_NONE
	_quit_button.focus_mode = Control.FOCUS_NONE
	_confirm_yes_button.focus_mode = Control.FOCUS_NONE
	_confirm_cancel_button.focus_mode = Control.FOCUS_NONE

	if OS.has_feature("web"):
		_quit_button.visible = false

	_continue_button.pressed.connect(_on_continue_pressed)
	_new_game_button.pressed.connect(_on_new_game_pressed)
	_settings_button.pressed.connect(_on_settings_pressed)
	_quit_button.pressed.connect(_on_quit_pressed)
	_confirm_yes_button.pressed.connect(_on_confirm_new_game_pressed)
	_confirm_cancel_button.pressed.connect(_on_cancel_new_game_pressed)
	_settings_panel.closed.connect(_on_settings_closed)

	_ui_sfx = AudioStreamPlayer.new()
	_ui_sfx.name = "MenuSfxPlayer"
	_ui_sfx.bus = &"SFX"
	_ui_sfx.stream = SFX_UI_CLICK
	_ui_sfx.volume_db = -4.0
	add_child(_ui_sfx)

	refresh_save_state()


func _unhandled_input(event: InputEvent) -> void:
	var key_event: InputEventKey = event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return
	if key_event.keycode != KEY_ESCAPE:
		return

	if _settings_overlay.visible:
		_on_settings_closed()
		get_viewport().set_input_as_handled()
	elif _confirm_overlay.visible:
		_on_cancel_new_game_pressed()
		get_viewport().set_input_as_handled()


func refresh_save_state() -> void:
	var summary: Dictionary = SaveManager.get_save_summary()
	var is_valid: bool = bool(summary.get("valid", false))
	var is_corrupted: bool = bool(summary.get("corrupted", false))
	_continue_button.disabled = not is_valid

	if is_valid:
		var phase_pt: String = "NOITE" if String(summary.get("phase_name", "DAY")) == "NIGHT" else "DIA"
		var suffix: String = " | ALPHA-5 LIVRE" if bool(summary.get("is_terminated", false)) else ""
		var room_key: StringName = summary.get("room_id", &"s1_capsule") as StringName
		var area_name: String = String(ROOM_DISPLAY_NAMES.get(room_key, String(room_key).to_upper()))
		_save_status_label.text = "REGISTRO: %s | %s %02d%s" % [
			area_name,
			phase_pt,
			int(summary.get("day_count", 1)),
			suffix,
		]
		_save_status_label.add_theme_color_override(&"font_color", Color("#58F287"))
	elif is_corrupted:
		_save_status_label.text = "REGISTRO CORROMPIDO — INICIE NOVO JOGO"
		_save_status_label.add_theme_color_override(&"font_color", Color("#FF4D4D"))
	else:
		_save_status_label.text = "SEM REGISTRO SALVO"
		_save_status_label.add_theme_color_override(&"font_color", Color("#7A92A6"))


func is_confirm_dialog_visible() -> bool:
	return _confirm_overlay.visible


func is_settings_visible() -> bool:
	return _settings_overlay.visible


func _on_continue_pressed() -> void:
	_play_click()
	if not SaveManager.prepare_continue():
		refresh_save_state()
		return
	LoadingScreen.transition_to_scene(MAIN_GAME_SCENE_PATH, "CARREGANDO REGISTRO...", "RESTAURANDO SETORES E ENTIDADES")


func _on_new_game_pressed() -> void:
	_play_click()
	if SaveManager.has_valid_save():
		_confirm_overlay.visible = true
		get_viewport().gui_release_focus()
		return
	_start_fresh_game(false)


func _on_confirm_new_game_pressed() -> void:
	_play_click()
	_confirm_overlay.visible = false
	_start_fresh_game(true)


func _on_cancel_new_game_pressed() -> void:
	_play_click()
	_confirm_overlay.visible = false
	get_viewport().gui_release_focus()


func _start_fresh_game(delete_existing_save: bool) -> void:
	SaveManager.prepare_new_game(delete_existing_save)
	LoadingScreen.transition_to_scene(MAIN_GAME_SCENE_PATH, "INICIANDO NOVO CICLO...", "GERANDO SETORES DE ALPHA-5")


func _on_settings_pressed() -> void:
	_play_click()
	_menu_card.visible = false
	_settings_panel.sync_from_save_manager()
	_settings_overlay.visible = true
	get_viewport().gui_release_focus()


func _on_settings_closed() -> void:
	_play_click()
	_settings_overlay.visible = false
	_menu_card.visible = true
	get_viewport().gui_release_focus()


func _on_quit_pressed() -> void:
	_play_click()
	LoadingScreen.quit_game()


func _play_click() -> void:
	if _ui_sfx != null:
		_ui_sfx.play()
