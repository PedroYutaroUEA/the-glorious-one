class_name GuideDirector
extends Node

# Orchestrates curated Guide behaviors strictly via Autoload signals:
# tutorials/hints, hard-question evasions ("por que nao sinto fome?"),
# disobedience reactions, and night interference messages.

const HARD_QUESTIONS: Array[Dictionary] = [
	{
		"id": &"no_hunger",
		"response": "Parâmetros metabólicos dentro da norma operacional. Concentre-se em corrigir os habitantes da superfície.",
	},
	{
		"id": &"water_shock",
		"response": "A chuva de Alpha-5 possui minerais ácidos corrosivos. Evite poças e prossiga pela rota designada.",
	},
	{
		"id": &"why_flee",
		"response": "Reação típica da corrupção neural. Seu Pulso de Correção devolve estabilidade a eles. Não questione o protocolo.",
	},
]

var _visited_sectors: Dictionary = {}
var _triggered_evasions: Dictionary = {}
var _question_cycle_index: int = 0
var _conversion_praise_sent: bool = false
var _night_warning_sent: bool = false
var _pending_hunger_timer: float = -1.0
var _suppress_room_events: bool = false


func _ready() -> void:
	GameState.room_changed.connect(_on_room_changed)
	GameState.player_health_changed.connect(_on_player_health_changed)
	GameState.false_memory_collected.connect(_on_false_memory_collected)
	GameState.mob_converted.connect(_on_mob_converted)
	GameState.document_collected.connect(_on_document_collected)
	TimeManager.phase_changed.connect(_on_phase_changed)


func _process(delta: float) -> void:
	if _pending_hunger_timer > 0.0:
		_pending_hunger_timer -= delta
		if _pending_hunger_timer <= 0.0:
			_pending_hunger_timer = -1.0
			_trigger_contextual_evasion(&"no_hunger")


func ask_next_hard_question() -> bool:
	if GuideManager.is_terminated or GuideManager.is_offline:
		return false
	if GuideManager.current_mode == GuideManager.GuideMode.HOSTILE:
		return false

	var entry: Dictionary = HARD_QUESTIONS[_question_cycle_index % HARD_QUESTIONS.size()]
	_question_cycle_index = (_question_cycle_index + 1) % HARD_QUESTIONS.size()
	var q_id: StringName = entry["id"] as StringName
	var response: String = String(entry["response"])
	_triggered_evasions[q_id] = true
	GuideManager.trigger_evasion(q_id, response)
	return true


func _trigger_contextual_evasion(question_id: StringName) -> void:
	if GuideManager.is_terminated or GuideManager.is_offline:
		return
	if GuideManager.current_mode == GuideManager.GuideMode.HOSTILE:
		return
	if _triggered_evasions.has(question_id):
		return

	for entry: Dictionary in HARD_QUESTIONS:
		if (entry["id"] as StringName) == question_id:
			_triggered_evasions[question_id] = true
			GuideManager.trigger_evasion(question_id, String(entry["response"]))
			return


func set_suppress_room_events(suppressed: bool) -> void:
	_suppress_room_events = suppressed


func export_state() -> Dictionary:
	var sectors_out: Array[int] = []
	for sec_key: Variant in _visited_sectors.keys():
		if bool(_visited_sectors[sec_key]):
			sectors_out.append(int(sec_key))

	var evasions_out: Array[String] = []
	for ev_key: Variant in _triggered_evasions.keys():
		if bool(_triggered_evasions[ev_key]):
			evasions_out.append(String(ev_key))

	return {
		"visited_sectors": sectors_out,
		"triggered_evasions": evasions_out,
		"question_cycle_index": _question_cycle_index,
		"conversion_praise_sent": _conversion_praise_sent,
		"night_warning_sent": _night_warning_sent,
		"pending_hunger_timer": _pending_hunger_timer,
	}


func restore_state(state: Dictionary) -> void:
	_visited_sectors.clear()
	var sectors_raw: Variant = state.get("visited_sectors", [])
	if typeof(sectors_raw) == TYPE_ARRAY:
		for s_val: Variant in (sectors_raw as Array):
			var sec_id: GameState.SectorId = int(s_val) as GameState.SectorId
			_visited_sectors[sec_id] = true

	_triggered_evasions.clear()
	var evasions_raw: Variant = state.get("triggered_evasions", [])
	if typeof(evasions_raw) == TYPE_ARRAY:
		for e_val: Variant in (evasions_raw as Array):
			var q_sn: StringName = StringName(String(e_val))
			if q_sn != &"":
				_triggered_evasions[q_sn] = true

	_question_cycle_index = maxi(int(state.get("question_cycle_index", 0)), 0)
	_conversion_praise_sent = bool(state.get("conversion_praise_sent", false))
	_night_warning_sent = bool(state.get("night_warning_sent", false))
	_pending_hunger_timer = float(state.get("pending_hunger_timer", -1.0))


func _on_room_changed(_room_id: StringName, sector: GameState.SectorId, _room_bounds: Rect2) -> void:
	if _suppress_room_events:
		return
	if GuideManager.is_terminated or GuideManager.current_mode == GuideManager.GuideMode.HOSTILE:
		return

	var first_visit: bool = not _visited_sectors.has(sector)
	_visited_sectors[sector] = true

	match sector:
		GameState.SectorId.CAPSULE:
			GuideManager.set_directional_hint(true, Vector2.RIGHT, "SAÍDA -> SUPERFÍCIE")
			if first_visit:
				GuideManager.push_message(
					"Unidade Meowl #07 ativa. Use [A/D] mover, [Espaço] pular e [F/LMB] Pulso de Correção no sensor ou [E] na alavanca.",
					GuideManager.MessageType.HINT,
					5.5
				)
		GameState.SectorId.SURFACE:
			GuideManager.set_directional_hint(true, Vector2.RIGHT, "CORRIGIR ANOMALIAS")
			if first_visit:
				GuideManager.push_message(
					"Superfície de Alpha-5 alcançada. Anomalias biológicas detectadas — aplique [F] Pulso de Correção para normalizá-las.",
					GuideManager.MessageType.DIALOG,
					5.0
				)
				if not _triggered_evasions.has(&"no_hunger") and _pending_hunger_timer < 0.0:
					_pending_hunger_timer = 7.5
		GameState.SectorId.HIDDEN_TERMINAL:
			GuideManager.set_directional_hint(false)
			if first_visit:
				GuideManager.push_message(
					"ERRO DE TELEMETRIA: Setor restrito sem cobertura do GUIA_OS... retorne imediatamente.",
					GuideManager.MessageType.SYSTEM_GLITCH,
					4.0
				)


func _on_player_health_changed(current_hp: float, max_hp: float) -> void:
	if current_hp < max_hp - 12.0:
		_trigger_contextual_evasion(&"water_shock")


func _on_false_memory_collected(_memory_id: StringName, total_collected: int) -> void:
	if total_collected == 1 and not _triggered_evasions.has(&"no_hunger"):
		_pending_hunger_timer = 4.3


func _on_mob_converted(total_converted: int, _total_required: int) -> void:
	if _conversion_praise_sent or GameState.truth_discovered:
		return
	if total_converted >= 1:
		_conversion_praise_sent = true
		GuideManager.push_message(
			"Normalização confirmada. Excelente obediência, Unidade #07. Continue padronizando os habitantes.",
			GuideManager.MessageType.DIALOG,
			4.0
		)


func _on_document_collected(_doc_id: StringName, _title: String, _doi: String, _total: int) -> void:
	if GuideManager.is_terminated or GuideManager.current_mode == GuideManager.GuideMode.HOSTILE:
		return
	GuideManager.push_message(
		"ALERTA CRÍTICO: Arquivo restrito acessado. Interferência impedindo purga remota...",
		GuideManager.MessageType.SYSTEM_GLITCH,
		3.5
	)


func _on_phase_changed(phase: TimeManager.Phase) -> void:
	if _suppress_room_events:
		return
	if GuideManager.is_terminated or GuideManager.current_mode == GuideManager.GuideMode.HOSTILE:
		return
	if GameState.current_sector == GameState.SectorId.HIDDEN_TERMINAL:
		return

	if phase == TimeManager.Phase.NIGHT:
		var msg: String = (
			"INTERFERÊNCIA NOTURNA [CHUVA]: abr1go sob pl#taformas... nã0 observe os h4bitantes sem filtr0..."
			if not _night_warning_sent
			else "SINAL OSCILANDO — chuva ativa na superfície. Permaneça abrigado."
		)
		_night_warning_sent = true
		GuideManager.push_message(msg, GuideManager.MessageType.SYSTEM_GLITCH, 4.2)
