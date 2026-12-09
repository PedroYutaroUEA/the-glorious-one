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

const SURFACE_ROOM_ORDER: Array[StringName] = [
	&"s2_surface_west",
	&"s2_surface_central",
	&"s2_surface_east",
	&"s2_surface_outpost",
]

const FORBIDDEN_NAG_INTERVALS: Array[float] = [26.0, 32.0, 24.0, 35.0]
const FORBIDDEN_NAG_MESSAGES: Array[String] = [
	"ALERTA DE CONFORMIDADE: '%s' ainda consta no seu inventário. Selecione com [X] e descarte com [G] imediatamente.",
	"INTERFERÊNCIA DETECTADA: Reter '%s' compromete o protocolo de Alpha-5. Pressione [G] para abandonar o objeto.",
	"ORDEM DIRETA DO GUIA_OS: Descarte '%s' com [G] agora e retome a normalização dos habitantes.",
	"AVISO REITERADO: '%s' contém dados não homologados. Abandone-o com [G] antes que corrompa sua matriz.",
]

var _visited_sectors: Dictionary = {}
var _triggered_evasions: Dictionary = {}
var _question_cycle_index: int = 0
var _conversion_praise_sent: bool = false
var _night_warning_sent: bool = false
var _post_truth_lie_sent: bool = false
var _pending_hunger_timer: float = -1.0
var _forbidden_nag_timer: float = 26.0
var _forbidden_nag_index: int = 0
var _suppress_room_events: bool = false


func _ready() -> void:
	GameState.room_changed.connect(_on_room_changed)
	GameState.player_health_changed.connect(_on_player_health_changed)
	GameState.false_memory_collected.connect(_on_false_memory_collected)
	GameState.mob_converted.connect(_on_mob_converted)
	GameState.document_collected.connect(_on_document_collected)
	GameState.item_dropped.connect(_on_item_dropped)
	TimeManager.phase_changed.connect(_on_phase_changed)


func _process(delta: float) -> void:
	if _pending_hunger_timer > 0.0:
		_pending_hunger_timer -= delta
		if _pending_hunger_timer <= 0.0:
			_pending_hunger_timer = -1.0
			_trigger_contextual_evasion(&"no_hunger")

	_process_forbidden_item_nag(delta)


func ask_next_hard_question() -> bool:
	if GuideManager.is_terminated or GuideManager.is_offline:
		return false
	if GuideManager.current_mode == GuideManager.GuideMode.HOSTILE:
		return false
	if GameState.truth_discovered:
		GuideManager.push_message(
			"Todos os diagnósticos foram encerrados, Unidade #07. Prossiga até o ponto de desativação no acesso leste.",
			GuideManager.MessageType.DIALOG,
			4.0
		)
		return true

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
		"post_truth_lie_sent": _post_truth_lie_sent,
		"pending_hunger_timer": _pending_hunger_timer,
		"forbidden_nag_timer": _forbidden_nag_timer,
		"forbidden_nag_index": _forbidden_nag_index,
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
	_post_truth_lie_sent = bool(state.get("post_truth_lie_sent", false))
	_pending_hunger_timer = float(state.get("pending_hunger_timer", -1.0))
	_forbidden_nag_timer = maxf(float(state.get("forbidden_nag_timer", 26.0)), 1.0)
	_forbidden_nag_index = maxi(int(state.get("forbidden_nag_index", 0)), 0)


func trigger_forbidden_item_nag() -> bool:
	if (
		GuideManager.is_terminated
		or GuideManager.is_offline
		or GuideManager.current_mode == GuideManager.GuideMode.HOSTILE
		or GameState.truth_discovered
		or GameState.active_ending != GameState.EndingType.NONE
	):
		return false
	if not GameState.has_any_forbidden_item():
		return false
	var item_name: String = GameState.get_carried_forbidden_item_name()
	if item_name.is_empty():
		return false
	var template: String = FORBIDDEN_NAG_MESSAGES[_forbidden_nag_index % FORBIDDEN_NAG_MESSAGES.size()]
	_forbidden_nag_index = (_forbidden_nag_index + 1) % FORBIDDEN_NAG_MESSAGES.size()
	_forbidden_nag_timer = FORBIDDEN_NAG_INTERVALS[_forbidden_nag_index % FORBIDDEN_NAG_INTERVALS.size()]
	GuideManager.push_warning(template % item_name, 4.2)
	return true


func _process_forbidden_item_nag(delta: float) -> void:
	if (
		_suppress_room_events
		or GuideManager.is_terminated
		or GuideManager.is_offline
		or GuideManager.current_mode == GuideManager.GuideMode.HOSTILE
		or GameState.truth_discovered
		or GameState.active_ending != GameState.EndingType.NONE
	):
		return
	if not GameState.has_any_forbidden_item():
		_forbidden_nag_timer = FORBIDDEN_NAG_INTERVALS[0]
		return
	_forbidden_nag_timer -= delta
	if _forbidden_nag_timer <= 0.0:
		trigger_forbidden_item_nag()


func update_surface_directional_hint(room_id: StringName) -> void:
	if GuideManager.is_terminated or GuideManager.current_mode == GuideManager.GuideMode.HOSTILE:
		return
	if GameState.truth_discovered:
		GuideManager.set_directional_hint(false)
		return
	if room_id == &"s1_shaft":
		var shaft_rem: int = GameState.get_unconverted_quota_in_room(&"s1_shaft")
		if shaft_rem > 0:
			GuideManager.set_directional_hint(true, Vector2.UP, "NORMALIZAR POÇO (%d REST.)" % shaft_rem)
		else:
			GuideManager.set_directional_hint(true, Vector2.UP, "SUBIR -> SUPERFÍCIE")
		return
	if room_id == &"s2_ruins_detour" or room_id == &"s2_ruins_depths":
		var detour_rem: int = GameState.get_unconverted_quota_in_room(room_id)
		var other_ruins: StringName = &"s2_ruins_depths" if room_id == &"s2_ruins_detour" else &"s2_ruins_detour"
		var other_rem: int = GameState.get_unconverted_quota_in_room(other_ruins)
		if detour_rem > 0:
			GuideManager.set_directional_hint(true, Vector2.ZERO, "NORMALIZAR DESVIO (%d REST.)" % detour_rem)
		elif other_rem > 0:
			var arrow_ruins: Vector2 = Vector2.RIGHT if room_id == &"s2_ruins_detour" else Vector2.LEFT
			GuideManager.set_directional_hint(true, arrow_ruins, "PROSSEGUIR GALERIA (%d REST.)" % other_rem)
		else:
			GuideManager.set_directional_hint(true, Vector2.LEFT, "RETORNAR À SUPERFÍCIE")
		return
	var idx: int = SURFACE_ROOM_ORDER.find(room_id)
	if idx == -1:
		return
	var here_rem: int = GameState.get_unconverted_quota_in_room(room_id)
	var east_rem: int = 0
	for i: int in range(idx + 1, SURFACE_ROOM_ORDER.size()):
		east_rem += GameState.get_unconverted_quota_in_room(SURFACE_ROOM_ORDER[i])
	var west_rem: int = 0
	for i: int in range(0, idx):
		west_rem += GameState.get_unconverted_quota_in_room(SURFACE_ROOM_ORDER[i])

	if here_rem > 0:
		GuideManager.set_directional_hint(true, Vector2.ZERO, "NORMALIZAR SETOR (%d REST.)" % here_rem)
	elif east_rem > 0:
		GuideManager.set_directional_hint(true, Vector2.RIGHT, "PROSSEGUIR LESTE (%d REST.)" % east_rem)
	elif west_rem > 0:
		GuideManager.set_directional_hint(true, Vector2.LEFT, "RETORNAR OESTE (%d REST.)" % west_rem)
	else:
		var ruins_rem: int = (
			GameState.get_unconverted_quota_in_room(&"s2_ruins_detour")
			+ GameState.get_unconverted_quota_in_room(&"s2_ruins_depths")
		)
		var shaft_left: int = GameState.get_unconverted_quota_in_room(&"s1_shaft")
		if ruins_rem > 0:
			var dir_to_central: Vector2 = Vector2.ZERO if idx == 1 else (Vector2.RIGHT if idx < 1 else Vector2.LEFT)
			GuideManager.set_directional_hint(true, dir_to_central, "ESCOTILHA CENTRAL (%d REST.)" % ruins_rem)
		elif shaft_left > 0:
			GuideManager.set_directional_hint(true, Vector2.LEFT, "POÇO DE ACESSO (%d REST.)" % shaft_left)
		else:
			GuideManager.set_directional_hint(false)


func _update_post_truth_compass(room_id: StringName) -> void:
	if GuideManager.is_terminated or GameState.is_dead_zone_context() or GuideManager.current_mode == GuideManager.GuideMode.HOSTILE:
		GuideManager.set_directional_hint(false)
		return
	match room_id:
		&"s2_ruins_depths", &"s2_ruins_detour":
			GuideManager.set_directional_hint(true, Vector2.LEFT, "RETORNAR À SUPERFÍCIE")
		&"s2_abyss_precipice":
			if GameState.nexus_bridge_extended:
				GuideManager.set_directional_hint(false)
			else:
				GuideManager.set_directional_hint(true, Vector2.RIGHT, "PONTO DE ENCERRAMENTO")
		_:
			GuideManager.set_directional_hint(true, Vector2.RIGHT, "ACESSO LESTE -> ENCERRAMENTO")


func _on_room_changed(room_id: StringName, sector: GameState.SectorId, _room_bounds: Rect2) -> void:
	if _suppress_room_events:
		return
	if GuideManager.is_terminated or GuideManager.current_mode == GuideManager.GuideMode.HOSTILE:
		return

	var first_sector_visit: bool = not _visited_sectors.has(sector)
	_visited_sectors[sector] = true

	if GameState.is_dead_zone_context():
		GuideManager.set_directional_hint(false)
		if sector == GameState.SectorId.HIDDEN_TERMINAL and first_sector_visit and not GameState.truth_discovered:
			GuideManager.push_message(
				"ERRO DE TELEMETRIA: Setor restrito sem cobertura do GUIA_OS... retorne imediatamente.",
				GuideManager.MessageType.SYSTEM_GLITCH,
				4.0
			)
		return

	if GameState.truth_discovered:
		# Post-truth cold lie: never enter HOSTILE or emit alarmist warnings; calmly redirect to the Precipice.
		if not _post_truth_lie_sent:
			_post_truth_lie_sent = true
			GuideManager.set_mode(GuideManager.GuideMode.INTERFERENCE if TimeManager.is_night() else GuideManager.GuideMode.PASSIVE)
			GuideManager.push_message(
				"Parâmetros de recalibração da Unidade Meowl #07 concluídos. Ciclo operacional encerrado — siga a diretriz até o ponto de desativação no acesso leste.",
				GuideManager.MessageType.DIALOG,
				5.2
			)
		elif room_id == &"s2_abyss_precipice" and not GameState.nexus_bridge_extended and not _triggered_evasions.has(&"abyss_final_lie"):
			_triggered_evasions[&"abyss_final_lie"] = true
			GuideManager.push_message(
				"Ponto de encerramento alcançado, Unidade #07. Avance além da borda para finalizar o protocolo.",
				GuideManager.MessageType.DIALOG,
				4.5
			)
		_update_post_truth_compass(room_id)
		return

	match room_id:
		&"s1_capsule":
			GuideManager.set_directional_hint(true, Vector2.RIGHT, "SAÍDA -> CAVERNAS")
			if first_sector_visit:
				GuideManager.push_message(
					"Unidade Meowl #07 ativa. Use [A/D] mover, [Espaço] pular e [E] na alavanca para abrir a comporta. Inspecione a cápsula ou pressione [Q] se houver dúvidas.",
					GuideManager.MessageType.HINT,
					5.5
				)
			return
		&"s1_cave":
			GuideManager.set_directional_hint(true, Vector2.RIGHT, "POÇO -> SUPERFÍCIE")
			if first_sector_visit:
				GuideManager.push_message(
					"Cavernas de acesso ao poço. Evite poças d'água e dispare [F/LMB] Pulso de Correção no sensor da comporta a leste.",
					GuideManager.MessageType.HINT,
					5.0
				)
			return
		&"s1_shaft":
			update_surface_directional_hint(room_id)
			return
		&"s2_ruins_detour":
			update_surface_directional_hint(room_id)
			GuideManager.push_warning(
				"DESOBEDIÊNCIA DETECTADA: Ruínas subterrâneas fora da rota autorizada. Normalize eventuais alvos locais e retorne à superfície.",
				4.2
			)
			return
		&"s2_ruins_depths":
			update_surface_directional_hint(room_id)
			GuideManager.push_warning(
				"INTERFERÊNCIA CRESCENTE: Galeria de drenagem sem manutenção. Conclua qualquer varredura e retorne à superfície.",
				4.2
			)
			return
		&"s2_surface_west":
			update_surface_directional_hint(room_id)
			if first_sector_visit:
				GuideManager.push_message(
					"Superfície de Alpha-5 alcançada. Anomalias biológicas detectadas — avance até o Posto Avançado Leste aplicando [F] Pulso de Correção.",
					GuideManager.MessageType.DIALOG,
					5.0
				)
				if not _triggered_evasions.has(&"no_hunger") and _pending_hunger_timer < 0.0:
					_pending_hunger_timer = 7.5
			return
		&"s2_surface_central", &"s2_surface_east":
			update_surface_directional_hint(room_id)
			return
		&"s2_surface_outpost":
			update_surface_directional_hint(room_id)
			if not GameState.truth_discovered and not _triggered_evasions.has(&"outpost_briefing"):
				_triggered_evasions[&"outpost_briefing"] = true
				GuideManager.push_message(
					"Posto Avançado Leste alcançado — perímetro final da superfície. Normalize os habitantes restantes e ignore as sucatas industriais no pavimento superior.",
					GuideManager.MessageType.DIALOG,
					4.8
				)
			return
		&"s3_bunker_corridor", &"s3_bunker_vault":
			GuideManager.set_directional_hint(false)
			if first_sector_visit:
				GuideManager.push_message(
					"ERRO DE TELEMETRIA: Setor restrito sem cobertura do GUIA_OS... retorne imediatamente.",
					GuideManager.MessageType.SYSTEM_GLITCH,
					4.0
				)
			return

	match sector:
		GameState.SectorId.CAPSULE:
			GuideManager.set_directional_hint(true, Vector2.RIGHT, "SAÍDA -> SUPERFÍCIE")
			if first_sector_visit:
				GuideManager.push_message(
					"Unidade Meowl #07 ativa. Use [A/D] mover, [Espaço] pular e [F/LMB] Pulso de Correção no sensor ou [E] na alavanca.",
					GuideManager.MessageType.HINT,
					5.5
				)
		GameState.SectorId.SURFACE:
			GuideManager.set_directional_hint(true, Vector2.RIGHT, "CORRIGIR ANOMALIAS")
			if first_sector_visit:
				GuideManager.push_message(
					"Superfície de Alpha-5 alcançada. Anomalias biológicas detectadas — aplique [F] Pulso de Correção para normalizá-las.",
					GuideManager.MessageType.DIALOG,
					5.0
				)
				if not _triggered_evasions.has(&"no_hunger") and _pending_hunger_timer < 0.0:
					_pending_hunger_timer = 7.5
		GameState.SectorId.HIDDEN_TERMINAL:
			GuideManager.set_directional_hint(false)
			if first_sector_visit:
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


func _on_mob_converted(total_converted: int, total_required: int) -> void:
	if (
		SURFACE_ROOM_ORDER.has(GameState.current_room_id)
		or GameState.current_room_id == &"s1_shaft"
		or GameState.current_room_id == &"s2_ruins_detour"
		or GameState.current_room_id == &"s2_ruins_depths"
	):
		update_surface_directional_hint(GameState.current_room_id)
	if GameState.truth_discovered or GameState.active_ending != GameState.EndingType.NONE:
		return
	if total_converted >= 1 and not _conversion_praise_sent:
		_conversion_praise_sent = true
		var suffix: String = " (%d/%d)" % [total_converted, total_required] if total_required > 0 else ""
		GuideManager.push_message(
			"Normalização confirmada%s. Excelente obediência, Unidade #07. Continue padronizando os habitantes." % suffix,
			GuideManager.MessageType.DIALOG,
			4.0
		)
	elif total_required > 0 and total_converted > 1 and total_converted < total_required:
		GuideManager.push_message(
			"Protocolo de padronização em curso: %d/%d habitantes da superfície normalizados." % [total_converted, total_required],
			GuideManager.MessageType.HINT,
			3.0
		)


func _on_item_dropped(entry: Dictionary) -> void:
	if (
		GuideManager.is_terminated
		or GuideManager.is_offline
		or GuideManager.current_mode == GuideManager.GuideMode.HOSTILE
		or GameState.truth_discovered
	):
		return
	var item_type: StringName = StringName(String(entry.get("type", "")))
	if GameState.is_forbidden_item_type(item_type):
		_forbidden_nag_timer = FORBIDDEN_NAG_INTERVALS[0]
		if not GameState.has_any_forbidden_item():
			GuideManager.push_message(
				"Descarte confirmado. Conformidade do núcleo restaurada — retome a rota autorizada.",
				GuideManager.MessageType.DIALOG,
				3.6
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
	if GameState.is_dead_zone_context():
		return

	if phase == TimeManager.Phase.NIGHT:
		var msg: String = (
			"INTERFERÊNCIA NOTURNA [CHUVA]: abr1go sob pl#taformas... nã0 observe os h4bitantes sem filtr0..."
			if not _night_warning_sent
			else "SINAL OSCILANDO — chuva ativa na superfície. Permaneça abrigado."
		)
		_night_warning_sent = true
		GuideManager.push_message(msg, GuideManager.MessageType.SYSTEM_GLITCH, 4.2)
