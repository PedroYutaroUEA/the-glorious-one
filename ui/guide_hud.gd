class_name GuideHUD
extends CanvasLayer

const TEX_BOX_NORMAL: Texture2D = preload("res://assets/sprites/ui/box_normal.png")
const TEX_BOX_WARNING: Texture2D = preload("res://assets/sprites/ui/box_warning.png")
const TEX_BOX_GLITCH: Texture2D = preload("res://assets/sprites/ui/box_glitch.png")

const SFX_GUIDE_BEEP: AudioStream = preload("res://assets/audio/sfx/sfx_guide_beep.wav")
const SFX_GUIDE_ALERT: AudioStream = preload("res://assets/audio/sfx/sfx_guide_alert.wav")
const SFX_GUIDE_GLITCH: AudioStream = preload("res://assets/audio/sfx/sfx_guide_glitch.wav")

const COL_TEXT_NORMAL: Color = Color("#E6FAFF")
const COL_TEXT_WARNING: Color = Color("#FFE5D9")
const COL_HEADER_NORMAL: Color = Color("#4CE0F5")
const COL_HEADER_WARNING: Color = Color("#FF9933")
const COL_HEADER_GLITCH: Color = Color("#FF2A85")
const COL_QUESTION: Color = Color("#FFD166")

const QUESTION_LABELS: Dictionary = {
	&"no_hunger": "Por que não sinto fome?",
	&"water_shock": "Por que a água me dá choque?",
	&"why_flee": "Por que os habitantes fogem de mim?",
	&"capsule_origin": "O que é esta cápsula onde acordei?",
}

@onready var _root: Control = $Root
@onready var _dialog_root: Control = $Root/DialogRoot
@onready var _box_bg: NinePatchRect = $Root/DialogRoot/BoxNinePatch
@onready var _header_label: Label = $Root/DialogRoot/HeaderLabel
@onready var _mode_badge: Label = $Root/DialogRoot/ModeBadge
@onready var _question_label: Label = $Root/DialogRoot/QuestionLabel
@onready var _body_label: Label = $Root/DialogRoot/BodyLabel

@onready var _hint_root: Control = $Root/DirectionalHintRoot
@onready var _hint_arrow: TextureRect = $Root/DirectionalHintRoot/HintArrow
@onready var _hint_label: Label = $Root/DirectionalHintRoot/HintLabel
@onready var _query_prompt: Label = $Root/QueryHintLabel

var _base_dialog_pos: Vector2 = Vector2.ZERO
var _active_msg_type: GuideManager.MessageType = GuideManager.MessageType.DIALOG
var _hide_timer: float = 0.0
var _evasion_glitch_timer: float = 0.0
var _fx_clock: float = 0.0
var _pending_question_text: String = ""
var _terminated: bool = false
var _guide_sfx: AudioStreamPlayer = null


func _ready() -> void:
	_enforce_passthrough_controls(_root)
	_base_dialog_pos = _dialog_root.position
	_dialog_root.visible = false
	_hint_root.visible = false

	GuideManager.message_requested.connect(_on_message_requested)
	GuideManager.message_dismissed.connect(_on_message_dismissed)
	GuideManager.directional_hint_updated.connect(_on_directional_hint_updated)
	GuideManager.guide_mode_changed.connect(_on_guide_mode_changed)
	GuideManager.evasion_triggered.connect(_on_evasion_triggered)
	GuideManager.guide_os_terminated.connect(_on_guide_os_terminated)
	GameState.ending_triggered.connect(_on_ending_triggered)
	GameState.warning_sign_triggered.connect(_on_warning_sign_triggered)

	_terminated = (
		GuideManager.is_terminated
		or GameState.active_ending == GameState.EndingType.PROTOCOL_RUPTURE
	)
	visible = not _terminated
	_setup_audio_player()
	_sync_query_prompt()


func _process(delta: float) -> void:
	if _terminated:
		return

	if not _dialog_root.visible:
		return

	_fx_clock += delta

	if _hide_timer > 0.0:
		_hide_timer -= delta
		if _hide_timer <= 0.0:
			_dialog_root.visible = false
			_dialog_root.position = _base_dialog_pos
			return

	if _evasion_glitch_timer > 0.0:
		_evasion_glitch_timer -= delta
		if _evasion_glitch_timer <= 0.0 and _active_msg_type == GuideManager.MessageType.EVASION:
			_apply_box_style(GuideManager.MessageType.DIALOG)

	var interference_on: bool = (GuideManager.current_mode == GuideManager.GuideMode.INTERFERENCE)
	if _active_msg_type == GuideManager.MessageType.SYSTEM_GLITCH or _evasion_glitch_timer > 0.0:
		var jitter_x: float = float(int(sin(_fx_clock * 48.0) * 1.5)) * 3.0
		_dialog_root.position = _base_dialog_pos + Vector2(jitter_x, 0.0)
	elif _active_msg_type == GuideManager.MessageType.WARNING:
		var shake_x: float = (3.0 if int(_fx_clock * 22.0) % 2 == 0 else -3.0) if _fx_clock < 0.45 else 0.0
		_dialog_root.position = _base_dialog_pos + Vector2(shake_x, 0.0)
	elif interference_on:
		# Night interference intermittently flips frame to box_glitch with crisp 3px step jitter
		var glitch_pulse: bool = sin(_fx_clock * 11.0) > 0.72
		_box_bg.texture = TEX_BOX_GLITCH if glitch_pulse else TEX_BOX_NORMAL
		_dialog_root.position = _base_dialog_pos + Vector2(3.0 if glitch_pulse else 0.0, 0.0)
	else:
		_dialog_root.position = _base_dialog_pos


func get_active_box_texture() -> Texture2D:
	return _box_bg.texture


func is_dialog_visible() -> bool:
	return _dialog_root.visible


func get_displayed_body_text() -> String:
	return _body_label.text


func get_displayed_question_text() -> String:
	return _question_label.text if _question_label.visible else ""


func _on_evasion_triggered(question_id: StringName, _evasive_response: String) -> void:
	if _terminated:
		return
	var q_text: String = String(QUESTION_LABELS.get(question_id, String(question_id)))
	_pending_question_text = "MEOWL > \"%s\"" % q_text


func _on_message_requested(text: String, msg_type: GuideManager.MessageType, duration: float) -> void:
	if _terminated:
		return
	_active_msg_type = msg_type
	_fx_clock = 0.0
	_hide_timer = maxf(duration, 0.5)
	_dialog_root.visible = true
	_dialog_root.position = _base_dialog_pos

	if msg_type == GuideManager.MessageType.EVASION:
		_evasion_glitch_timer = 0.28
		_question_label.visible = not _pending_question_text.is_empty()
		_question_label.text = _pending_question_text
		_body_label.position.y = 70.0
		_body_label.size.y = 66.0
		_apply_box_style(GuideManager.MessageType.SYSTEM_GLITCH)
		_header_label.text = "GUIA_OS // REDIRECIONAMENTO DE ASSUNTO"
		_mode_badge.text = "EVASÃO"
	else:
		_evasion_glitch_timer = 0.0
		_pending_question_text = ""
		_question_label.visible = false
		_body_label.position.y = 46.0
		_body_label.size.y = 90.0
		_apply_box_style(msg_type)

	_body_label.text = text
	_play_message_sfx(msg_type)


func _apply_box_style(msg_type: GuideManager.MessageType) -> void:
	match msg_type:
		GuideManager.MessageType.WARNING:
			_box_bg.texture = TEX_BOX_WARNING
			_header_label.text = "GUIA_OS // ALERTA DE DESOBEDIÊNCIA"
			_header_label.add_theme_color_override(&"font_color", COL_HEADER_WARNING)
			_mode_badge.text = "ALERTA"
			_mode_badge.add_theme_color_override(&"font_color", COL_HEADER_WARNING)
			_body_label.add_theme_color_override(&"font_color", COL_TEXT_WARNING)
		GuideManager.MessageType.SYSTEM_GLITCH:
			_box_bg.texture = TEX_BOX_GLITCH
			_header_label.text = "GUIA_OS // INTERFERÊNCIA DE SINAL"
			_header_label.add_theme_color_override(&"font_color", COL_HEADER_GLITCH)
			_mode_badge.text = "GLITCH"
			_mode_badge.add_theme_color_override(&"font_color", COL_HEADER_NORMAL)
			_body_label.add_theme_color_override(&"font_color", COL_TEXT_NORMAL)
		GuideManager.MessageType.HINT:
			_box_bg.texture = TEX_BOX_GLITCH if GuideManager.current_mode == GuideManager.GuideMode.INTERFERENCE else TEX_BOX_NORMAL
			_header_label.text = "GUIA_OS // DICA OPERACIONAL"
			_header_label.add_theme_color_override(&"font_color", COL_HEADER_NORMAL)
			_mode_badge.text = "DICA"
			_mode_badge.add_theme_color_override(&"font_color", COL_HEADER_NORMAL)
			_body_label.add_theme_color_override(&"font_color", COL_TEXT_NORMAL)
		_:
			_box_bg.texture = TEX_BOX_GLITCH if GuideManager.current_mode == GuideManager.GuideMode.INTERFERENCE else TEX_BOX_NORMAL
			_header_label.text = "GUIA_OS // DIRETRIZ"
			_header_label.add_theme_color_override(&"font_color", COL_HEADER_NORMAL)
			_mode_badge.text = "ONLINE"
			_mode_badge.add_theme_color_override(&"font_color", COL_HEADER_NORMAL)
			_body_label.add_theme_color_override(&"font_color", COL_TEXT_NORMAL)


func _on_warning_sign_triggered(_sign_id: StringName, text: String, via_interact: bool) -> void:
	if not via_interact or text.is_empty():
		return
	# Physical signs remain readable even in offline sectors (e.g., Sector 3 Bunker)
	if _terminated:
		return
	_active_msg_type = GuideManager.MessageType.WARNING
	_fx_clock = 0.0
	_evasion_glitch_timer = 0.0
	_pending_question_text = ""
	_hide_timer = 4.5
	_dialog_root.visible = true
	_dialog_root.position = _base_dialog_pos
	_question_label.visible = false
	_body_label.position.y = 46.0
	_body_label.size.y = 90.0
	_apply_box_style(GuideManager.MessageType.WARNING)
	_header_label.text = "PLACA DE ALERTA // REGISTRO FÍSICO"
	_mode_badge.text = "AVISO"
	_body_label.text = text
	_play_guide_sfx(SFX_GUIDE_ALERT, -3.5)


func _on_message_dismissed() -> void:
	_dialog_root.visible = false
	_dialog_root.position = _base_dialog_pos
	_hide_timer = 0.0


func _on_directional_hint_updated(active: bool, target_direction: Vector2, label: String) -> void:
	if _terminated or not active:
		_hint_root.visible = false
		return
	_hint_root.visible = true
	_hint_label.text = label
	_hint_arrow.visible = absf(target_direction.x) >= 0.1
	_hint_arrow.flip_h = (target_direction.x < -0.1)


func _on_guide_mode_changed(_new_mode: GuideManager.GuideMode) -> void:
	_sync_query_prompt()
	if _dialog_root.visible and _active_msg_type in [GuideManager.MessageType.DIALOG, GuideManager.MessageType.HINT]:
		_apply_box_style(_active_msg_type)


func _on_guide_os_terminated() -> void:
	_terminated = true
	visible = false
	_dialog_root.visible = false
	_hint_root.visible = false
	_query_prompt.visible = false


func _on_ending_triggered(ending: GameState.EndingType) -> void:
	if ending == GameState.EndingType.PROTOCOL_RUPTURE:
		_on_guide_os_terminated()


func _sync_query_prompt() -> void:
	var can_query: bool = (
		not _terminated
		and not GuideManager.is_terminated
		and not GuideManager.is_offline
		and GuideManager.current_mode != GuideManager.GuideMode.HOSTILE
	)
	_query_prompt.visible = can_query


func _enforce_passthrough_controls(node: Node) -> void:
	var ctrl: Control = node as Control
	if ctrl != null:
		ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ctrl.focus_mode = Control.FOCUS_NONE
	for child: Node in node.get_children():
		_enforce_passthrough_controls(child)


func _setup_audio_player() -> void:
	_guide_sfx = AudioStreamPlayer.new()
	_guide_sfx.name = "GuideSfxPlayer"
	_guide_sfx.bus = &"SFX"
	add_child(_guide_sfx)


func _play_message_sfx(msg_type: GuideManager.MessageType) -> void:
	match msg_type:
		GuideManager.MessageType.WARNING:
			_play_guide_sfx(SFX_GUIDE_ALERT, -3.0)
		GuideManager.MessageType.SYSTEM_GLITCH, GuideManager.MessageType.EVASION:
			_play_guide_sfx(SFX_GUIDE_GLITCH, -3.0)
		_:
			if GuideManager.current_mode == GuideManager.GuideMode.INTERFERENCE:
				_play_guide_sfx(SFX_GUIDE_GLITCH, -5.0)
			else:
				_play_guide_sfx(SFX_GUIDE_BEEP, -4.5)


func _play_guide_sfx(stream: AudioStream, vol_db: float) -> void:
	if _guide_sfx == null or stream == null:
		return
	_guide_sfx.stream = stream
	_guide_sfx.volume_db = vol_db
	_guide_sfx.play()
