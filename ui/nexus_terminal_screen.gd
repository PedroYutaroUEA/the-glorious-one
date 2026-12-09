class_name NexusTerminalScreen
extends CanvasLayer

enum ScreenPhase {
	CLOSED,
	LOCKED,
	READY,
	RUNNING,
	HIJACK_FLASH,
	COMPLETED,
}

signal terminal_opened()
signal terminal_closed()
signal betrayal_sequence_finished()
signal restoration_completed_confirmed()

const TOTAL_RESTORATION_SEC: float = 10.0
const BETRAYAL_TRIGGER_SEC: float = 5.0
const HIJACK_FLASH_SEC: float = 0.65
const TRACK_INNER_MAX_WIDTH: float = 930.0

const COL_CYAN: Color = Color("#5CF2FF")
const COL_GREEN: Color = Color("#58F287")
const COL_ALERT: Color = Color("#FFD166")
const COL_DANGER: Color = Color("#FF2A4B")
const COL_HEADER: Color = Color("#E6F5EC")

const SFX_NEXUS_TICK: AudioStream = preload("res://assets/audio/sfx/sfx_nexus_tick.wav")
const SFX_NEXUS_BETRAYAL: AudioStream = preload("res://assets/audio/sfx/sfx_nexus_betrayal.wav")
const SFX_NEXUS_COMPLETE: AudioStream = preload("res://assets/audio/sfx/sfx_nexus_complete.wav")
const SFX_UI_CLICK: AudioStream = preload("res://assets/audio/sfx/sfx_ui_click.wav")

@onready var _header_label: Label = $Root/PanelRoot/HeaderLabel
@onready var _status_label: Label = $Root/PanelRoot/StatusLabel
@onready var _header_rule: ColorRect = $Root/PanelRoot/HeaderRule
@onready var _title_label: Label = $Root/PanelRoot/TitleLabel
@onready var _body_label: Label = $Root/PanelRoot/BodyLabel
@onready var _progress_box: Control = $Root/PanelRoot/ProgressBox
@onready var _progress_fill: ColorRect = $Root/PanelRoot/ProgressBox/ProgressTrack/ProgressFill
@onready var _progress_label: Label = $Root/PanelRoot/ProgressBox/ProgressLabel
@onready var _footer_rule: ColorRect = $Root/PanelRoot/FooterRule
@onready var _footer_alert: Label = $Root/PanelRoot/FooterAlert
@onready var _action_button: Button = $Root/PanelRoot/ActionButton
@onready var _close_button: Button = $Root/PanelRoot/CloseButton

var _phase: ScreenPhase = ScreenPhase.CLOSED
var _opened_frame: int = -1
var _elapsed_sec: float = 0.0
var _hijack_timer: float = 0.0
var _resume_from_half: bool = false
var _progress_pct: int = 0
var _last_tick_second: int = -1
var _nexus_sfx: AudioStreamPlayer = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_action_button.focus_mode = Control.FOCUS_NONE
	_close_button.focus_mode = Control.FOCUS_NONE
	_action_button.pressed.connect(_on_action_pressed)
	_close_button.pressed.connect(_on_close_pressed)
	GameState.nexus_terminal_interacted.connect(_on_nexus_terminal_interacted)
	_setup_audio_player()


func _process(delta: float) -> void:
	if _phase == ScreenPhase.CLOSED:
		return

	if _phase == ScreenPhase.RUNNING:
		_elapsed_sec = minf(_elapsed_sec + delta, TOTAL_RESTORATION_SEC)
		if not GuideManager.is_terminated and _elapsed_sec >= BETRAYAL_TRIGGER_SEC:
			_elapsed_sec = BETRAYAL_TRIGGER_SEC
			_progress_pct = 50
			_enter_hijack_flash()
			return

		if _resume_from_half:
			_progress_pct = mini(50 + int(floorf((_elapsed_sec / TOTAL_RESTORATION_SEC) * 50.0 + 0.0001)), 100)
		else:
			_progress_pct = mini(int(floorf((_elapsed_sec / TOTAL_RESTORATION_SEC) * 100.0 + 0.0001)), 100)
		var current_sec: int = int(floorf(_elapsed_sec))
		if current_sec > _last_tick_second and _elapsed_sec < TOTAL_RESTORATION_SEC:
			_last_tick_second = current_sec
			_play_nexus_sfx(SFX_NEXUS_TICK, 1.0 + float(current_sec) * 0.03, -4.0)
		_refresh_running_ui()

		if _elapsed_sec >= TOTAL_RESTORATION_SEC and GuideManager.is_terminated:
			_finish_restoration()
	elif _phase == ScreenPhase.HIJACK_FLASH:
		_hijack_timer -= delta
		if _hijack_timer <= 0.0:
			_finish_betrayal_sequence()


func _input(event: InputEvent) -> void:
	if _phase == ScreenPhase.CLOSED:
		return
	if Engine.get_process_frames() == _opened_frame:
		return

	var key_event: InputEventKey = event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return

	# Lock [Esc] and [E] during active restoration countdown or hijack flash so the 5s event cannot be skipped.
	if _phase == ScreenPhase.RUNNING or _phase == ScreenPhase.HIJACK_FLASH:
		if key_event.keycode == KEY_ESCAPE or event.is_action_pressed(&"interact"):
			get_viewport().set_input_as_handled()
		return

	if key_event.keycode == KEY_ESCAPE or event.is_action_pressed(&"interact"):
		close_terminal()
		get_viewport().set_input_as_handled()
		return

	if (
		(_phase == ScreenPhase.READY or _phase == ScreenPhase.COMPLETED)
		and key_event.keycode in [KEY_ENTER, KEY_KP_ENTER]
	):
		_on_action_pressed()
		get_viewport().set_input_as_handled()


func is_terminal_open() -> bool:
	return _phase != ScreenPhase.CLOSED


func get_phase() -> ScreenPhase:
	return _phase


func get_progress_percent() -> int:
	return _progress_pct


func open_terminal() -> void:
	_opened_frame = Engine.get_process_frames()
	visible = true
	get_tree().paused = true
	get_viewport().gui_release_focus()
	_elapsed_sec = 0.0
	_hijack_timer = 0.0

	if GameState.nexus_restoration_percent >= 100:
		_enter_completed_view()
	elif not GameState.has_restore_drive:
		_enter_locked_view()
	else:
		_enter_ready_view()

	terminal_opened.emit()


func close_terminal() -> void:
	if _phase == ScreenPhase.CLOSED:
		return
	if _phase == ScreenPhase.RUNNING or _phase == ScreenPhase.HIJACK_FLASH:
		return
	_close_internal()


func start_restoration() -> bool:
	if _phase != ScreenPhase.READY:
		return false
	if not GameState.has_restore_drive:
		_enter_locked_view()
		return false

	# Guard: if interrupted flag is set but Guide is still alive, force hijack instead of bypassing bossfight.
	_resume_from_half = (GameState.nexus_restoration_percent >= 50 and GuideManager.is_terminated)
	_elapsed_sec = 0.0
	_last_tick_second = 0
	_progress_pct = 50 if _resume_from_half else 0
	_play_nexus_sfx(SFX_NEXUS_TICK, 1.0, -4.0)
	_phase = ScreenPhase.RUNNING
	_action_button.visible = false
	_close_button.visible = false
	_progress_box.visible = true
	_header_label.text = "NÚCLEO NEXUS // GRAVAÇÃO DE REVERSÃO"
	_header_rule.color = Color(COL_CYAN, 0.55)
	_footer_rule.color = Color(COL_CYAN, 0.55)
	_title_label.add_theme_color_override(&"font_color", COL_CYAN)
	_title_label.text = (
		"RETOMANDO REVERSÃO DE KERNEL (50% -> 100%)"
		if _resume_from_half
		else "EXECUTANDO MÓDULO PURGE.IMG..."
	)
	_progress_fill.color = COL_CYAN
	_footer_alert.text = "GRAVAÇÃO EM ANDAMENTO — NÃO DESCONECTE O TERMINAL."
	_footer_alert.add_theme_color_override(&"font_color", COL_ALERT)
	get_viewport().gui_release_focus()
	_refresh_running_ui()
	return true


func advance_for_test(total_seconds: float, step_sec: float = 0.1) -> void:
	var remaining: float = maxf(total_seconds, 0.0)
	var step: float = maxf(step_sec, 0.01)
	while remaining > 0.0 and _phase != ScreenPhase.CLOSED:
		var dt: float = minf(step, remaining)
		_process(dt)
		remaining -= dt


func _enter_locked_view() -> void:
	_phase = ScreenPhase.LOCKED
	_progress_pct = GameState.nexus_restoration_percent
	_header_label.text = "NÚCLEO NEXUS // ACESSO DE REVERSÃO"
	_status_label.text = "RESTAURAÇÃO: %d%%" % _progress_pct
	_status_label.add_theme_color_override(&"font_color", COL_ALERT)
	_header_rule.color = Color(COL_ALERT, 0.55)
	_footer_rule.color = Color(COL_ALERT, 0.55)
	_title_label.text = "[ ! ] MÓDULO DE REVERSÃO AUSENTE"
	_title_label.add_theme_color_override(&"font_color", COL_ALERT)
	_body_label.text = (
		"AUTENTICAÇÃO DE KERNEL NEXUS (POSSE ATUAL NO INVENTÁRIO):\n\n"
		+ "  • [AUSENTE] MÓDULO DE REVERSÃO // PURGE.IMG (Pendrive de Restauração)\n\n"
		+ "STATUS DA PARTIÇÃO: %s\n"
		+ "Acople o volume PURGE.IMG para iniciar ou retomar a reversão do protocolo."
	) % ("RETIDA EM 50% (AGUARDANDO RETOMADA)" if _progress_pct >= 50 else "0% — AGUARDANDO IMAGEM DE SISTEMA")
	_progress_box.visible = (_progress_pct >= 50)
	if _progress_box.visible:
		_update_progress_bar(50, 0.0)
	_action_button.visible = false
	_close_button.visible = true
	_close_button.text = "[ESC / E] FECHAR"
	_footer_alert.text = "STATUS: BLOQUEADO — PENDRIVE DE RESTAURAÇÃO NECESSÁRIO."
	_footer_alert.add_theme_color_override(&"font_color", COL_ALERT)


func _enter_ready_view() -> void:
	_phase = ScreenPhase.READY
	_progress_pct = 50 if (GameState.nexus_restoration_percent >= 50 and GuideManager.is_terminated) else 0
	var resuming: bool = (_progress_pct == 50)
	_header_label.text = "NÚCLEO NEXUS // TERMINAL DE REVERSÃO"
	_status_label.text = "PURGE.IMG: [ACOPLADO]  |  %d%%" % _progress_pct
	_status_label.add_theme_color_override(&"font_color", COL_GREEN)
	_header_rule.color = Color(COL_CYAN, 0.55)
	_footer_rule.color = Color(COL_CYAN, 0.55)
	_title_label.text = (
		"SESSÃO INTERROMPIDA EM 50% — PRONTO PARA RETOMAR"
		if resuming
		else "MÓDULO PURGE.IMG DETECTADO — PRONTO PARA GRAVAÇÃO"
	)
	_title_label.add_theme_color_override(&"font_color", COL_CYAN)
	if resuming:
		_body_label.text = (
			"> VERIFICAÇÃO DE VOLUME: PURGE.IMG [OK]\n"
			+ "> TELEMETRIA GUIA_OS: ENCERRADA (SEM INTERFERÊNCIA)\n"
			+ "> ESTADO DO NÚCLEO: RESTAURAÇÃO RETIDA EM 50%\n\n"
			+ "Iniciar ciclo final de 10.0s para concluir a restauração de Alpha-5 (50% -> 100%)."
		)
	else:
		_body_label.text = (
			"> VERIFICAÇÃO DE VOLUME: PURGE.IMG [OK]\n"
			+ "> ALVO: KERNEL PERCEPTUAL DE ALPHA-5\n"
			+ "> DURAÇÃO ESTIMADA DO CICLO: 10.0s\n\n"
			+ "Confirme para iniciar a sobrescrita integral do protocolo no Núcleo Nexus."
		)
	_progress_box.visible = true
	_update_progress_bar(_progress_pct, 0.0)
	_action_button.visible = true
	_action_button.text = "[ENTER] RETOMAR (10.0s)" if resuming else "[ENTER] INICIAR (10.0s)"
	_close_button.visible = true
	_close_button.text = "[ESC / E] FECHAR"
	_footer_alert.text = "AGUARDANDO CONFIRMAÇÃO PARA GRAVAÇÃO NO NÚCLEO."
	_footer_alert.add_theme_color_override(&"font_color", COL_HEADER)


func _enter_completed_view() -> void:
	_phase = ScreenPhase.COMPLETED
	_progress_pct = 100
	_header_label.text = "NÚCLEO NEXUS // RESTAURAÇÃO CONCLUÍDA"
	_status_label.text = "RESTAURAÇÃO: 100%"
	_status_label.add_theme_color_override(&"font_color", COL_GREEN)
	_header_rule.color = Color(COL_GREEN, 0.55)
	_footer_rule.color = Color(COL_GREEN, 0.55)
	_title_label.text = "[ OK ] PROTOCOLO REVERTIDO — ALPHA-5 RESTAURADA"
	_title_label.add_theme_color_override(&"font_color", COL_GREEN)
	_body_label.text = (
		"> INTEGRIDADE DO NÚCLEO NEXUS: 100%\n"
		+ "> SERVIÇO GUIA_OS.exe: ENCERRADO PERMANENTEMENTE\n"
		+ "> FILTRO ÓTICO DE DISTORÇÃO: REMOVIDO\n"
		+ "> MALHA DE CONTENÇÃO DO SETOR 3: DESATIVADA\n\n"
		+ "Alpha-5 opera em percepção livre sem interferência."
	)
	_progress_box.visible = true
	_update_progress_bar(100, TOTAL_RESTORATION_SEC)
	_progress_fill.color = COL_GREEN
	_action_button.visible = true
	_action_button.text = "[ENTER] VER RESUMO FINAL"
	_close_button.visible = true
	_close_button.text = "[ESC / E] FECHAR"
	_footer_alert.text = "NÚCLEO RESTAURADO EM 100%."
	_footer_alert.add_theme_color_override(&"font_color", COL_GREEN)


func _refresh_running_ui() -> void:
	_status_label.text = "RESTAURAÇÃO: %d%%" % _progress_pct
	_status_label.add_theme_color_override(&"font_color", COL_CYAN)
	_update_progress_bar(_progress_pct, _elapsed_sec)
	if _resume_from_half:
		_body_label.text = (
			"> MONTANDO PARTIÇÃO PURGE.IMG... OK\n"
			+ "> RETOMANDO CHECKPOINT DE NÚCLEO EM 50%%...\n"
			+ "> REMOVENDO CAMADAS RESIDUAIS DO FILTRO ÓTICO...\n"
			+ "> PROGRESSO CONTÍNUO SEM INTERFERÊNCIA EXTERNA: %d%%"
		) % _progress_pct
	else:
		_body_label.text = (
			"> MONTANDO PARTIÇÃO PURGE.IMG... OK\n"
			+ "> DESBLOQUEANDO SETORES DE KERNEL DO NEXUS...\n"
			+ "> SOBRESCREVENDO TABELAS DE FILTRO DO GUIA_OS...\n"
			+ "> PROGRESSO DA RESTAURAÇÃO: %d%%"
		) % _progress_pct


func _update_progress_bar(pct: int, timer_sec: float) -> void:
	var clamped_pct: int = clampi(pct, 0, 100)
	var bars: int = clamped_pct / 5
	var bar_str: String = "[%s%s] %3d%%   |   %04.1fs / %.1fs" % [
		"#".repeat(bars),
		"-".repeat(20 - bars),
		clamped_pct,
		clampf(timer_sec, 0.0, TOTAL_RESTORATION_SEC),
		TOTAL_RESTORATION_SEC,
	]
	_progress_label.text = bar_str
	_progress_fill.size.x = floorf(TRACK_INNER_MAX_WIDTH * (float(clamped_pct) / 100.0))


func _enter_hijack_flash() -> void:
	_phase = ScreenPhase.HIJACK_FLASH
	_hijack_timer = HIJACK_FLASH_SEC
	_header_label.text = "NÚCLEO NEXUS // OVERRIDE EXTERNO DETECTADO"
	_status_label.text = "CONGELADO: 50%"
	_status_label.add_theme_color_override(&"font_color", COL_DANGER)
	_header_rule.color = Color(COL_DANGER, 0.85)
	_footer_rule.color = Color(COL_DANGER, 0.85)
	_title_label.text = "[ ! ] RECONEXÃO FORÇADA DO GUIA_OS.exe"
	_title_label.add_theme_color_override(&"font_color", COL_DANGER)
	_progress_fill.color = COL_DANGER
	_update_progress_bar(50, BETRAYAL_TRIGGER_SEC)
	_body_label.text = (
		"> [ERRO CRÍTICO] RECONEXÃO FORÇADA DO GUIA_OS.exe DETECTADA!\n"
		+ "> [ALERTA] SOBRESCRITA DO NÚCLEO INTERROMPIDA EM 50%.\n"
		+ "> [OVERRIDE] UNIDADE MEOWL #07 SINALIZADA COMO COMPROMETIDA.\n"
		+ "> [CONTENÇÃO] PUXANDO UNIDADE PARA O CORREDOR DE CONTENÇÃO..."
	)
	_footer_alert.text = "CONEXÃO INTERROMPIDA AOS 5.0s (50%) — CONTENÇÃO IMINENTE!"
	_footer_alert.add_theme_color_override(&"font_color", COL_DANGER)
	_play_nexus_sfx(SFX_NEXUS_BETRAYAL, 1.0, -1.5)
	GameState.mark_nexus_interrupted_at_half()


func _finish_betrayal_sequence() -> void:
	_close_internal()
	betrayal_sequence_finished.emit()


func _finish_restoration() -> void:
	_progress_pct = 100
	_play_nexus_sfx(SFX_NEXUS_COMPLETE, 1.0, -1.5)
	GameState.mark_nexus_restoration_completed()
	_close_internal()
	restoration_completed_confirmed.emit()


func _close_internal() -> void:
	_phase = ScreenPhase.CLOSED
	visible = false
	get_viewport().gui_release_focus()
	get_tree().paused = false
	terminal_closed.emit()


func _on_action_pressed() -> void:
	if _phase == ScreenPhase.READY:
		start_restoration()
	elif _phase == ScreenPhase.COMPLETED:
		_close_internal()
		restoration_completed_confirmed.emit()


func _on_close_pressed() -> void:
	close_terminal()


func _on_nexus_terminal_interacted(_terminal_id: StringName) -> void:
	open_terminal()


func _setup_audio_player() -> void:
	_nexus_sfx = AudioStreamPlayer.new()
	_nexus_sfx.name = "NexusSfxPlayer"
	_nexus_sfx.bus = &"SFX"
	_nexus_sfx.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_nexus_sfx)


func _play_nexus_sfx(stream: AudioStream, pitch: float = 1.0, vol_db: float = -3.0) -> void:
	if _nexus_sfx == null or stream == null:
		return
	_nexus_sfx.stream = stream
	_nexus_sfx.pitch_scale = pitch
	_nexus_sfx.volume_db = vol_db
	_nexus_sfx.play()
