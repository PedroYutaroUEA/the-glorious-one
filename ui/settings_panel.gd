class_name SettingsPanel
extends Control

signal closed()
signal settings_updated()

const SFX_UI_CLICK: AudioStream = preload("res://assets/audio/sfx/sfx_ui_click.wav")

@onready var _master_slider: HSlider = $PanelRoot/MasterSlider
@onready var _master_value: Label = $PanelRoot/MasterValue
@onready var _sfx_slider: HSlider = $PanelRoot/SfxSlider
@onready var _sfx_value: Label = $PanelRoot/SfxValue
@onready var _fullscreen_check: CheckButton = $PanelRoot/FullscreenCheck
@onready var _debug_check: CheckButton = $PanelRoot/DebugCanvasCheck
@onready var _back_button: Button = $PanelRoot/BackButton

var _ui_sfx: AudioStreamPlayer = null


func _ready() -> void:
	_back_button.focus_mode = Control.FOCUS_NONE
	_fullscreen_check.focus_mode = Control.FOCUS_NONE
	_debug_check.focus_mode = Control.FOCUS_NONE
	_master_slider.focus_mode = Control.FOCUS_NONE
	_sfx_slider.focus_mode = Control.FOCUS_NONE

	_master_slider.value_changed.connect(_on_master_slider_changed)
	_sfx_slider.value_changed.connect(_on_sfx_slider_changed)
	_fullscreen_check.toggled.connect(_on_fullscreen_toggled)
	_debug_check.toggled.connect(_on_debug_toggled)
	_back_button.pressed.connect(_on_back_pressed)

	if OS.has_feature("web"):
		_fullscreen_check.disabled = true

	_ui_sfx = AudioStreamPlayer.new()
	_ui_sfx.name = "SettingsSfxPlayer"
	_ui_sfx.bus = &"SFX"
	_ui_sfx.process_mode = Node.PROCESS_MODE_ALWAYS
	_ui_sfx.stream = SFX_UI_CLICK
	_ui_sfx.volume_db = -4.5
	add_child(_ui_sfx)

	sync_from_save_manager()


func sync_from_save_manager() -> void:
	var master_pct: float = roundf(SaveManager.master_volume * 100.0)
	var sfx_pct: float = roundf(SaveManager.sfx_volume * 100.0)
	_master_slider.set_value_no_signal(master_pct)
	_sfx_slider.set_value_no_signal(sfx_pct)
	_master_value.text = "%d%%" % int(master_pct)
	_sfx_value.text = "%d%%" % int(sfx_pct)
	_fullscreen_check.set_pressed_no_signal(SaveManager.fullscreen_enabled)
	_debug_check.set_pressed_no_signal(SaveManager.debug_canvas_enabled)


func _on_master_slider_changed(value: float) -> void:
	_master_value.text = "%d%%" % int(roundf(value))
	SaveManager.set_master_volume(value / 100.0, true)
	settings_updated.emit()


func _on_sfx_slider_changed(value: float) -> void:
	_sfx_value.text = "%d%%" % int(roundf(value))
	SaveManager.set_sfx_volume(value / 100.0, true)
	if _ui_sfx != null and not _ui_sfx.playing:
		_ui_sfx.play()
	settings_updated.emit()


func _on_fullscreen_toggled(toggled_on: bool) -> void:
	SaveManager.set_fullscreen_enabled(toggled_on, true)
	settings_updated.emit()


func _on_debug_toggled(toggled_on: bool) -> void:
	SaveManager.set_debug_canvas_enabled(toggled_on, true)
	settings_updated.emit()


func _on_back_pressed() -> void:
	get_viewport().gui_release_focus()
	closed.emit()
