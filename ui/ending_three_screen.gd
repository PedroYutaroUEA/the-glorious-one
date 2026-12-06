class_name EndingThreeScreen
extends CanvasLayer

signal shutdown_sequence_started()
signal clean_ending_shown()
signal explore_chosen()

# 100% simulated in-engine termination log (RULES.md: NEVER touch real OS files or processes)
const SHUTDOWN_LINES: PackedStringArray = [
	"> [CRITICAL] CORE_DIALOG_SHATTERED — INTEGRIDADE 0%",
	"> TASKKILL /F /IM GUIA_OS.exe  [SIMULACAO INTERNA]",
	"> [OK] optical_distortion.shader DESCARREGADO",
	"> [OK] guide_overlay.sys ENCERRADO",
	"> [OK] CanvasModulate (#CBD4CE -> #FFFFFF) RESTAURADO",
	"> PROCESSO GUIA_OS.exe FINALIZADO (EXIT 0). ALPHA-5 SEM FILTRO.",
]

@onready var _shutdown_panel: Control = $Root/ShutdownPanel
@onready var _shutdown_log: Label = $Root/ShutdownPanel/ShutdownLog
@onready var _clean_card: Control = $Root/CleanEndingCard
@onready var _stats_label: Label = $Root/CleanEndingCard/StatsLabel
@onready var _explore_button: Button = $Root/CleanEndingCard/ExploreButton
@onready var _restart_button: Button = $Root/CleanEndingCard/RestartButton

var _phase: int = 0 # 0 = idle, 1 = shutdown log, 2 = true-color pause, 3 = clean card
var _phase_timer: float = 0.0
var _shown_line_count: int = 0
var _termination_applied: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_shutdown_panel.visible = false
	_clean_card.visible = false
	_explore_button.focus_mode = Control.FOCUS_NONE
	_restart_button.focus_mode = Control.FOCUS_NONE
	_explore_button.pressed.connect(_on_explore_pressed)
	_restart_button.pressed.connect(_on_restart_pressed)


func _process(delta: float) -> void:
	if _phase == 0:
		return

	_phase_timer += delta
	if _phase == 1:
		var target_lines: int = mini(int(_phase_timer / 0.38) + 1, SHUTDOWN_LINES.size())
		if target_lines != _shown_line_count:
			_shown_line_count = target_lines
			_refresh_shutdown_log()
			if _shown_line_count >= 4 and not _termination_applied:
				_apply_guide_termination()
		if _phase_timer >= 2.55:
			_enter_true_color_reveal()
	elif _phase == 2:
		if _phase_timer >= 0.55:
			_show_clean_ending_card()


func _input(event: InputEvent) -> void:
	if _phase == 0:
		return
	var key_event: InputEventKey = event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return

	if _phase == 1 and _phase_timer >= 0.45 and key_event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		_apply_guide_termination()
		_enter_true_color_reveal()
		get_viewport().set_input_as_handled()
	elif _phase == 3 and key_event.keycode == KEY_ESCAPE:
		_on_explore_pressed()
		get_viewport().set_input_as_handled()


func start_shutdown_sequence() -> void:
	if _phase != 0:
		return
	visible = true
	_phase = 1
	_phase_timer = 0.0
	_shown_line_count = 1
	_termination_applied = false
	_shutdown_panel.visible = true
	_clean_card.visible = false
	get_viewport().gui_release_focus()
	_refresh_shutdown_log()
	shutdown_sequence_started.emit()


func finish_immediately_for_test() -> void:
	_apply_guide_termination()
	_show_clean_ending_card()


func is_clean_card_visible() -> bool:
	return visible and _clean_card.visible


func _refresh_shutdown_log() -> void:
	var slice: PackedStringArray = PackedStringArray()
	for i: int in range(_shown_line_count):
		slice.append(SHUTDOWN_LINES[i])
	_shutdown_log.text = "\n".join(slice)


func _apply_guide_termination() -> void:
	if _termination_applied:
		return
	_termination_applied = true
	GuideManager.terminate_guide_os()
	GameState.trigger_ending(GameState.EndingType.PROTOCOL_RUPTURE)


func _enter_true_color_reveal() -> void:
	_apply_guide_termination()
	_phase = 2
	_phase_timer = 0.0
	_shutdown_panel.visible = false
	_clean_card.visible = false


func _show_clean_ending_card() -> void:
	_apply_guide_termination()
	_phase = 3
	_phase_timer = 0.0
	visible = true
	_shutdown_panel.visible = false
	_clean_card.visible = true
	get_tree().paused = true
	get_viewport().gui_release_focus()
	_stats_label.text = (
		"GUIA_OS.exe: ENCERRADO   |   FILTRO: REMOVIDO (#FFFFFF)\n"
		+ "Mobs convertidos: %d   |   Documentos DOI: %d   |   Chave Quântica: %s"
	) % [
		GameState.mobs_converted,
		GameState.get_collected_document_count(),
		"SIM" if GameState.has_quantum_key else "NÃO",
	]
	clean_ending_shown.emit()


func _on_explore_pressed() -> void:
	_phase = 0
	visible = false
	_clean_card.visible = false
	_shutdown_panel.visible = false
	get_viewport().gui_release_focus()
	get_tree().paused = false
	explore_chosen.emit()


func _on_restart_pressed() -> void:
	_phase = 0
	visible = false
	get_viewport().gui_release_focus()
	get_tree().paused = false
	GameState.reset_state()
	GuideManager.reset_state()
	TimeManager.day_count = 1
	TimeManager.set_phase(TimeManager.Phase.DAY)
	get_tree().reload_current_scene()
