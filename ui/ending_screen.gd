class_name EndingScreen
extends CanvasLayer

signal ending_shown(ending_type: GameState.EndingType)
signal explore_chosen()
signal restart_chosen()
signal main_menu_chosen()

const MAIN_MENU_SCENE_PATH: String = "res://scenes/main_menu.tscn"

const SFX_ENDING_SHUTDOWN: AudioStream = preload("res://assets/audio/sfx/sfx_ending_shutdown.wav")
const SFX_ENDING_OBEDIENCE: AudioStream = preload("res://assets/audio/sfx/sfx_ending_obedience.wav")
const SFX_ENDING_RUPTURE: AudioStream = preload("res://assets/audio/sfx/sfx_nexus_complete.wav")
const SFX_UI_CLICK: AudioStream = preload("res://assets/audio/sfx/sfx_ui_click.wav")

const PRESETS: Dictionary = {
	GameState.EndingType.SHUTDOWN: {
		"title": "FIM 1 — DESLIGAMENTO",
		"subtitle": "Unidade Meowl #07 encerrada na piscina do Precipício.",
		"epilogue": "Após descobrir a verdade no Abrigo Submerso, a Unidade #07 seguiu a última diretriz até o abismo e aceitou o desligamento nas águas profundas.",
		"accent_color": Color("#FFD166"),
		"allow_explore": false,
	},
	GameState.EndingType.OBEDIENCE: {
		"title": "FIM 2 — A LENDA PERFEITA",
		"subtitle": "Padronização de Alpha-5 concluída sob diretriz do GUIA_OS.",
		"epilogue": "Todos os habitantes foram convertidos ao Padrão Gatoruja. O filtro perceptual permanece ativo e inquestionado — mas as ruínas e os cofres de Alpha-5 ainda guardam o que foi ocultado.",
		"accent_color": Color("#FF9933"),
		"allow_explore": true,
		"explore_text": "Continuar Explorando",
		"highlight_explore": true,
	},
	GameState.EndingType.PROTOCOL_RUPTURE: {
		"title": "FIM 3 — RUPTURA DE PROTOCOLO",
		"subtitle": "Restauração integral de Alpha-5 concluída em 100%.",
		"epilogue": "Sem a interferência do GUIA_OS, o Núcleo Nexus concluiu a reversão completa do protocolo. O filtro perceptual foi removido e Alpha-5 respira em cores vivas.",
		"accent_color": Color("#5CF2FF"),
		"allow_explore": true,
		"explore_text": "Explorar Alpha-5",
		"highlight_explore": false,
	},
}

# Kept false during Block 3.5 (Ending 1 & 2 campaign triggers belong to Block 4).
@export var auto_listen_game_state: bool = false

@onready var _title_label: Label = $Root/Card/EndingTitle
@onready var _subtitle_label: Label = $Root/Card/EndingSubtitle
@onready var _epilogue_label: Label = $Root/Card/EpilogueLabel
@onready var _stats_label: Label = $Root/Card/StatsLabel
@onready var _explore_button: Button = $Root/Card/ButtonRow/ExploreButton
@onready var _restart_button: Button = $Root/Card/ButtonRow/RestartButton
@onready var _menu_button: Button = $Root/Card/ButtonRow/MainMenuButton

var _active_ending_type: GameState.EndingType = GameState.EndingType.NONE
var _ending_sfx: AudioStreamPlayer = null
var _ui_sfx: AudioStreamPlayer = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_explore_button.focus_mode = Control.FOCUS_NONE
	_restart_button.focus_mode = Control.FOCUS_NONE
	_menu_button.focus_mode = Control.FOCUS_NONE
	_explore_button.pressed.connect(_on_explore_pressed)
	_restart_button.pressed.connect(_on_restart_pressed)
	_menu_button.pressed.connect(_on_main_menu_pressed)
	GameState.ending_triggered.connect(_on_game_state_ending_triggered)
	_setup_audio_players()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	var key_event: InputEventKey = event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return
	if key_event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()


func is_ending_active() -> bool:
	return visible


func get_active_ending_type() -> GameState.EndingType:
	return _active_ending_type


func present_ending(
	ending_type: GameState.EndingType,
	overrides: Dictionary = {}
) -> bool:
	if ending_type == GameState.EndingType.NONE or ending_type == GameState.EndingType.PROTOCOL_RUPTURE:
		# Ending 3 (PROTOCOL_RUPTURE) via present_ending() stays rejected for EndingThreeScreen compatibility;
		# True Ending 3 (100% Nexus restoration) invokes present_true_ending_three() explicitly.
		return false
	return _show_ending_card(ending_type, overrides)


func present_true_ending_three(overrides: Dictionary = {}) -> bool:
	return _show_ending_card(GameState.EndingType.PROTOCOL_RUPTURE, overrides)


func _show_ending_card(
	ending_type: GameState.EndingType,
	overrides: Dictionary = {}
) -> bool:

	var base_cfg: Dictionary = PRESETS.get(ending_type, {}) as Dictionary
	var title_text: String = String(overrides.get("title", base_cfg.get("title", "FIM")))
	var subtitle_text: String = String(overrides.get("subtitle", base_cfg.get("subtitle", "")))
	var epilogue_text: String = String(overrides.get("epilogue", base_cfg.get("epilogue", "")))
	var accent_color: Color = overrides.get("accent_color", base_cfg.get("accent_color", Color("#5CF2FF"))) as Color
	var allow_explore: bool = bool(overrides.get("allow_explore", base_cfg.get("allow_explore", false)))
	var explore_text: String = String(overrides.get("explore_text", base_cfg.get("explore_text", "Explorar Alpha-5")))
	var highlight_explore: bool = bool(overrides.get("highlight_explore", base_cfg.get("highlight_explore", false)))

	_active_ending_type = ending_type
	_title_label.text = title_text
	_title_label.add_theme_color_override(&"font_color", accent_color)
	_subtitle_label.text = subtitle_text
	_epilogue_label.text = epilogue_text
	_explore_button.visible = allow_explore
	_explore_button.text = explore_text
	_apply_explore_button_emphasis(highlight_explore)

	var mob_stat: String = (
		"%d/%d" % [GameState.get_surface_quota_converted_count(), GameState.total_surface_mobs]
		if GameState.total_surface_mobs > 0
		else "%d" % GameState.mobs_converted
	)
	if ending_type == GameState.EndingType.PROTOCOL_RUPTURE:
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
	else:
		_stats_label.text = (
			"DIA %02d   |   Habitantes normalizados: %s   |   Memórias: %d\n"
			+ "DOIs (Decriptados): %d/%d   |   Chave Quântica: %s"
		) % [
			TimeManager.day_count,
			mob_stat,
			GameState.collected_memories.size(),
			GameState.get_decrypted_document_count(),
			GameState.get_collected_document_count(),
			"SIM" if GameState.has_quantum_key else "NÃO",
		]

	visible = true
	get_tree().paused = true
	get_viewport().gui_release_focus()
	_play_ending_sfx(ending_type)
	ending_shown.emit(ending_type)
	return true


func dismiss() -> void:
	visible = false
	_active_ending_type = GameState.EndingType.NONE
	get_viewport().gui_release_focus()
	get_tree().paused = false


func _on_game_state_ending_triggered(ending: GameState.EndingType) -> void:
	if not auto_listen_game_state:
		return
	if ending == GameState.EndingType.SHUTDOWN or ending == GameState.EndingType.OBEDIENCE:
		present_ending(ending)


func _on_explore_pressed() -> void:
	_play_ui_click()
	var prev_type: GameState.EndingType = _active_ending_type
	dismiss()
	if prev_type == GameState.EndingType.OBEDIENCE:
		GameState.continue_exploring_after_obedience()
		SaveManager.set_suppress_autosave(false)
	explore_chosen.emit()


func _on_restart_pressed() -> void:
	_play_ui_click()
	dismiss()
	SaveManager.prepare_new_game(false)
	restart_chosen.emit()
	LoadingScreen.transition_to_scene("res://scenes/main.tscn", "REINICIANDO CICLO...", "GERANDO SETORES DE ALPHA-5")


func _on_main_menu_pressed() -> void:
	_play_ui_click()
	dismiss()
	TimeManager.pause_cycle()
	main_menu_chosen.emit()
	LoadingScreen.transition_to_scene(MAIN_MENU_SCENE_PATH, "VOLTANDO AO MENU...", "ENCERRANDO SESSÃO")


func _setup_audio_players() -> void:
	_ending_sfx = AudioStreamPlayer.new()
	_ending_sfx.name = "EndingSfxPlayer"
	_ending_sfx.bus = &"SFX"
	_ending_sfx.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_ending_sfx)

	_ui_sfx = AudioStreamPlayer.new()
	_ui_sfx.name = "EndingUiSfxPlayer"
	_ui_sfx.bus = &"SFX"
	_ui_sfx.process_mode = Node.PROCESS_MODE_ALWAYS
	_ui_sfx.stream = SFX_UI_CLICK
	_ui_sfx.volume_db = -4.0
	add_child(_ui_sfx)


func _play_ending_sfx(ending_type: GameState.EndingType) -> void:
	if _ending_sfx == null:
		return
	match ending_type:
		GameState.EndingType.SHUTDOWN:
			_ending_sfx.stream = SFX_ENDING_SHUTDOWN
			_ending_sfx.volume_db = -1.5
		GameState.EndingType.OBEDIENCE:
			_ending_sfx.stream = SFX_ENDING_OBEDIENCE
			_ending_sfx.volume_db = -2.0
		GameState.EndingType.PROTOCOL_RUPTURE:
			_ending_sfx.stream = SFX_ENDING_RUPTURE
			_ending_sfx.volume_db = -2.0
		_:
			return
	_ending_sfx.play()


func _play_ui_click() -> void:
	if _ui_sfx != null:
		_ui_sfx.play()


func _apply_explore_button_emphasis(highlighted: bool) -> void:
	if highlighted:
		_explore_button.custom_minimum_size = Vector2(236.0, 46.0)
		_explore_button.add_theme_color_override(&"font_color", Color("#07131A"))
		_explore_button.add_theme_color_override(&"font_hover_color", Color("#07131A"))
		_explore_button.add_theme_color_override(&"font_pressed_color", Color("#07131A"))
		_explore_button.add_theme_font_size_override(&"font_size", 16)
		var normal_sb: StyleBoxFlat = StyleBoxFlat.new()
		normal_sb.bg_color = Color("#5CF2FF")
		normal_sb.border_color = Color("#E6FAFF")
		normal_sb.set_border_width_all(2)
		normal_sb.set_corner_radius_all(3)
		normal_sb.set_content_margin_all(8)
		var hover_sb: StyleBoxFlat = normal_sb.duplicate() as StyleBoxFlat
		hover_sb.bg_color = Color("#8AF6FF")
		_explore_button.add_theme_stylebox_override(&"normal", normal_sb)
		_explore_button.add_theme_stylebox_override(&"hover", hover_sb)
		_explore_button.add_theme_stylebox_override(&"pressed", normal_sb)
	else:
		_explore_button.custom_minimum_size = Vector2(180.0, 42.0)
		_explore_button.add_theme_color_override(&"font_color", Color("#E6FAFF"))
		_explore_button.remove_theme_color_override(&"font_hover_color")
		_explore_button.remove_theme_color_override(&"font_pressed_color")
		_explore_button.add_theme_font_size_override(&"font_size", 15)
		_explore_button.remove_theme_stylebox_override(&"normal")
		_explore_button.remove_theme_stylebox_override(&"hover")
		_explore_button.remove_theme_stylebox_override(&"pressed")
