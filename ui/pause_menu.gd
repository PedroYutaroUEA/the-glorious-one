class_name PauseMenu
extends CanvasLayer

signal pause_opened()
signal pause_closed()
signal return_to_menu_requested()

const MAIN_MENU_SCENE_PATH: String = "res://scenes/main_menu.tscn"
const SFX_UI_CLICK: AudioStream = preload("res://assets/audio/sfx/sfx_ui_click.wav")

@onready var _menu_card: Control = $Root/MenuCard
@onready var _continue_button: Button = $Root/MenuCard/ButtonList/ContinueButton
@onready var _settings_button: Button = $Root/MenuCard/ButtonList/SettingsButton
@onready var _main_menu_button: Button = $Root/MenuCard/ButtonList/MainMenuButton
@onready var _quit_button: Button = $Root/MenuCard/ButtonList/QuitButton
@onready var _settings_panel: SettingsPanel = $Root/SettingsPanel

var _is_open: bool = false
var _rsa_screen: RSATerminalScreen = null
var _ending_three: EndingThreeScreen = null
var _ending_screen: EndingScreen = null
var _transition_curtain: TransitionCurtain = null
var _relic_inspect: RelicInspectScreen = null
var _nexus_screen: NexusTerminalScreen = null
var _ui_sfx: AudioStreamPlayer = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_settings_panel.visible = false

	_continue_button.focus_mode = Control.FOCUS_NONE
	_settings_button.focus_mode = Control.FOCUS_NONE
	_main_menu_button.focus_mode = Control.FOCUS_NONE
	_quit_button.focus_mode = Control.FOCUS_NONE

	if OS.has_feature("web"):
		_quit_button.visible = false

	_continue_button.pressed.connect(_on_continue_pressed)
	_settings_button.pressed.connect(_on_settings_pressed)
	_main_menu_button.pressed.connect(_on_main_menu_pressed)
	_quit_button.pressed.connect(_on_quit_pressed)
	_settings_panel.closed.connect(_on_settings_closed)

	_ui_sfx = AudioStreamPlayer.new()
	_ui_sfx.name = "PauseSfxPlayer"
	_ui_sfx.bus = &"SFX"
	_ui_sfx.process_mode = Node.PROCESS_MODE_ALWAYS
	_ui_sfx.stream = SFX_UI_CLICK
	_ui_sfx.volume_db = -4.0
	add_child(_ui_sfx)


func bind_modal_blockers(
	rsa_screen: RSATerminalScreen,
	ending_three: EndingThreeScreen,
	ending_screen: EndingScreen,
	curtain: TransitionCurtain,
	relic_inspect: RelicInspectScreen = null,
	nexus_screen: NexusTerminalScreen = null
) -> void:
	_rsa_screen = rsa_screen
	_ending_three = ending_three
	_ending_screen = ending_screen
	_transition_curtain = curtain
	_relic_inspect = relic_inspect
	_nexus_screen = nexus_screen


func is_escape_blocked() -> bool:
	if LoadingScreen.is_loading() or GameState.is_ending_sequence_active:
		return true
	if _relic_inspect != null and is_instance_valid(_relic_inspect) and _relic_inspect.is_inspect_open():
		return true
	if _rsa_screen != null and is_instance_valid(_rsa_screen) and _rsa_screen.is_terminal_open():
		return true
	if _nexus_screen != null and is_instance_valid(_nexus_screen) and _nexus_screen.is_terminal_open():
		return true
	if _ending_three != null and is_instance_valid(_ending_three) and _ending_three.visible:
		return true
	if _ending_screen != null and is_instance_valid(_ending_screen) and _ending_screen.is_ending_active():
		return true
	if _transition_curtain != null and is_instance_valid(_transition_curtain) and _transition_curtain.is_active():
		return true
	return false


func is_pause_open() -> bool:
	return _is_open


func is_settings_open() -> bool:
	return _is_open and _settings_panel.visible


func open_pause() -> bool:
	if _is_open or is_escape_blocked():
		return false
	if get_tree().paused:
		return false

	_is_open = true
	visible = true
	_menu_card.visible = true
	_settings_panel.visible = false
	get_tree().paused = true
	get_viewport().gui_release_focus()
	pause_opened.emit()
	return true


func close_pause() -> bool:
	if not _is_open or is_escape_blocked():
		return false

	_is_open = false
	visible = false
	_settings_panel.visible = false
	_menu_card.visible = true
	get_viewport().gui_release_focus()
	get_tree().paused = false
	pause_closed.emit()
	return true


func open_settings() -> void:
	if not _is_open:
		return
	_menu_card.visible = false
	_settings_panel.sync_from_save_manager()
	_settings_panel.visible = true
	get_viewport().gui_release_focus()


func close_settings() -> void:
	if not _is_open:
		return
	_settings_panel.visible = false
	_menu_card.visible = true
	get_viewport().gui_release_focus()


func _unhandled_input(event: InputEvent) -> void:
	var key_event: InputEventKey = event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return
	if key_event.keycode != KEY_ESCAPE:
		return

	# Hard precedence guard: never open or close PauseMenu while higher-priority modals/curtain are active.
	if is_escape_blocked():
		return

	if _is_open:
		if _settings_panel.visible:
			close_settings()
		else:
			close_pause()
		get_viewport().set_input_as_handled()
	else:
		if open_pause():
			get_viewport().set_input_as_handled()


func _on_continue_pressed() -> void:
	_play_click()
	close_pause()


func _on_settings_pressed() -> void:
	_play_click()
	open_settings()


func _on_settings_closed() -> void:
	_play_click()
	close_settings()


func _on_main_menu_pressed() -> void:
	_play_click()
	SaveManager.request_autosave(&"return_to_menu")
	_is_open = false
	visible = false
	_settings_panel.visible = false
	get_viewport().gui_release_focus()
	get_tree().paused = false
	TimeManager.pause_cycle()
	return_to_menu_requested.emit()
	LoadingScreen.transition_to_scene(MAIN_MENU_SCENE_PATH, "VOLTANDO AO MENU...", "SALVANDO ESTADO ATUAL")


func _on_quit_pressed() -> void:
	_play_click()
	if OS.has_feature("web"):
		return
	LoadingScreen.quit_game()


func _play_click() -> void:
	if _ui_sfx != null:
		_ui_sfx.play()
