class_name EndingThreeScreen
extends CanvasLayer

signal crash_screen_shown()
signal terminate_program_requested()

@onready var _white_overlay: ColorRect = $Root/WhiteFrostOverlay
@onready var _crash_window: Panel = $Root/CrashWindow
@onready var _stats_label: Label = $Root/CrashWindow/StatsBox/StatsLabel
@onready var _terminate_button: Button = $Root/CrashWindow/TerminateButton

var suppress_quit_for_test: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_terminate_button.focus_mode = Control.FOCUS_NONE
	_terminate_button.pressed.connect(_on_terminate_pressed)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	var key_event: InputEventKey = event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return
	if key_event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()


func present_critical_crash_ending() -> void:
	visible = true
	_white_overlay.visible = true
	_white_overlay.color = Color(1.0, 1.0, 1.0, 0.35)
	_crash_window.visible = true
	get_tree().paused = true
	get_viewport().gui_release_focus()

	var mob_stat: String = (
		"%d/%d" % [GameState.get_surface_quota_converted_count(), GameState.total_surface_mobs]
		if GameState.total_surface_mobs > 0
		else "%d" % GameState.mobs_converted
	)
	_stats_label.text = (
		"RESTAURAÇÃO NEXUS: %d%%   |   GUIA_OS.exe: ENCERRADO   |   DIA %02d\n"
		+ "Habitantes normalizados: %s   |   Relíquias: %d/4   |   DOIs Decriptados: %d"
	) % [
		maxi(GameState.nexus_restoration_percent, 100),
		TimeManager.day_count,
		mob_stat,
		GameState.get_collected_relic_count(),
		GameState.get_decrypted_document_count(),
	]
	crash_screen_shown.emit()


func is_crash_visible() -> bool:
	return visible and _crash_window.visible and _white_overlay.visible


func _on_terminate_pressed() -> void:
	SaveManager.prepare_new_game(true)
	get_viewport().gui_release_focus()
	terminate_program_requested.emit()
	get_tree().paused = false
	if suppress_quit_for_test:
		visible = false
		return
	if OS.has_feature("web"):
		LoadingScreen.transition_to_scene("res://scenes/main_menu.tscn", "ENCERRANDO PROGRAMA...", "REGISTRO REINICIADO")
	else:
		get_tree().quit(0)
