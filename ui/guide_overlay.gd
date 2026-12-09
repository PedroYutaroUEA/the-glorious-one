class_name GuideOverlay
extends CanvasLayer

const DAY_BRACKET_COLOR: Color = Color(0.30, 0.88, 0.96, 0.28)
const NIGHT_BRACKET_COLOR: Color = Color(1.0, 0.60, 0.20, 0.36)

@onready var overlay_rect: ColorRect = $OverlayRect

var _shader_mat: ShaderMaterial = null
var _ending_three_active: bool = false


func _ready() -> void:
	_shader_mat = overlay_rect.material as ShaderMaterial
	GuideManager.signal_integrity_changed.connect(_on_signal_integrity_changed)
	GuideManager.guide_mode_changed.connect(_on_guide_mode_changed)
	GuideManager.guide_os_terminated.connect(_on_guide_os_terminated)
	GameState.ending_triggered.connect(_on_ending_triggered)
	TimeManager.phase_changed.connect(_on_phase_changed)

	_ending_three_active = (
		GameState.active_ending == GameState.EndingType.PROTOCOL_RUPTURE
		or GuideManager.is_terminated
	)
	_sync_overlay()


func set_preview_climate(mode: int) -> void:
	match mode:
		1:
			_ending_three_active = false
			visible = true
			overlay_rect.visible = true
			_apply_shader_params(0.04, 0.0, 100.0, DAY_BRACKET_COLOR)
		2:
			_ending_three_active = false
			visible = true
			overlay_rect.visible = true
			_apply_shader_params(0.08, 0.65, 55.0, NIGHT_BRACKET_COLOR)
		3:
			_ending_three_active = true
			visible = false
			overlay_rect.visible = false


func _on_signal_integrity_changed(integrity: float) -> void:
	if _ending_three_active:
		return
	if _shader_mat != null:
		_shader_mat.set_shader_parameter(&"signal_integrity", integrity)


func _on_guide_mode_changed(_new_mode: GuideManager.GuideMode) -> void:
	_sync_overlay()


func _on_phase_changed(_phase: TimeManager.Phase) -> void:
	_sync_overlay()


func _on_guide_os_terminated() -> void:
	_ending_three_active = true
	_sync_overlay()


func _on_ending_triggered(ending: GameState.EndingType) -> void:
	if ending == GameState.EndingType.PROTOCOL_RUPTURE:
		_ending_three_active = true
		_sync_overlay()


func _sync_overlay() -> void:
	if _ending_three_active:
		visible = false
		overlay_rect.visible = false
		return

	if GuideManager.is_offline:
		visible = true
		overlay_rect.visible = true
		_apply_shader_params(0.025, 0.08, 0.0, Color(0.5, 0.6, 0.65, 0.14))
		return

	visible = true
	overlay_rect.visible = true
	if TimeManager.is_night() or GuideManager.current_mode == GuideManager.GuideMode.INTERFERENCE:
		_apply_shader_params(0.08, 0.65, GuideManager.signal_integrity, NIGHT_BRACKET_COLOR)
	else:
		_apply_shader_params(0.04, 0.0, GuideManager.signal_integrity, DAY_BRACKET_COLOR)


func _apply_shader_params(
	scanline: float,
	glitch: float,
	integrity: float,
	bracket: Color
) -> void:
	if _shader_mat == null:
		return
	_shader_mat.set_shader_parameter(&"scanline_intensity", scanline)
	_shader_mat.set_shader_parameter(&"glitch_strength", glitch)
	_shader_mat.set_shader_parameter(&"signal_integrity", integrity)
	_shader_mat.set_shader_parameter(&"bracket_color", bracket)
