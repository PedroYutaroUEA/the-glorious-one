class_name TransitionCurtain
extends CanvasLayer

signal transition_midpoint()
signal transition_finished()

@export var fade_in_sec: float = 0.12
@export var fade_out_sec: float = 0.12
@export var curtain_color: Color = Color("#080C12")

@onready var curtain_rect: ColorRect = $CurtainRect

var _active: bool = false
var _tween: Tween = null


func _ready() -> void:
	curtain_rect.color = curtain_color
	curtain_rect.modulate.a = 0.0
	curtain_rect.visible = false
	_active = false


func is_active() -> bool:
	return _active


func play_transition(on_midpoint: Callable, on_complete: Callable = Callable()) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()

	_active = true
	curtain_rect.color = curtain_color
	curtain_rect.visible = true

	_tween = create_tween()
	if fade_in_sec > 0.0:
		_tween.tween_property(curtain_rect, "modulate:a", 1.0, fade_in_sec)\
			.set_trans(Tween.TRANS_SINE)\
			.set_ease(Tween.EASE_OUT)
	else:
		curtain_rect.modulate.a = 1.0

	_tween.tween_callback(_handle_midpoint.bind(on_midpoint))

	if fade_out_sec > 0.0:
		_tween.tween_property(curtain_rect, "modulate:a", 0.0, fade_out_sec)\
			.set_trans(Tween.TRANS_SINE)\
			.set_ease(Tween.EASE_IN)
	else:
		curtain_rect.modulate.a = 0.0

	_tween.tween_callback(_handle_complete.bind(on_complete))


func _handle_midpoint(on_midpoint: Callable) -> void:
	if on_midpoint.is_valid():
		on_midpoint.call()
	transition_midpoint.emit()


func _handle_complete(on_complete: Callable) -> void:
	_active = false
	curtain_rect.modulate.a = 0.0
	curtain_rect.visible = false
	if on_complete.is_valid():
		on_complete.call()
	transition_finished.emit()
