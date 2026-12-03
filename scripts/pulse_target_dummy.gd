class_name PulseTargetDummy
extends Area2D

@export var original_color: Color = Color(0.92, 0.48, 0.34, 1.0)
@export var converted_color: Color = Color(0.72, 0.76, 0.80, 1.0)

var is_converted: bool = false
var _visual: Polygon2D = null
var _hit_tween: Tween = null


func _ready() -> void:
	collision_layer = 4
	collision_mask = 0
	_build_geometry()


func receive_correction_pulse(_origin: Vector2) -> void:
	if not is_converted:
		is_converted = true
		GameState.register_mob_converted()
	_play_hit_feedback()


func _build_geometry() -> void:
	var shape_node: CollisionShape2D = CollisionShape2D.new()
	var rect_shape: RectangleShape2D = RectangleShape2D.new()
	rect_shape.size = Vector2(18.0, 18.0)
	shape_node.shape = rect_shape
	add_child(shape_node)

	_visual = Polygon2D.new()
	_visual.polygon = PackedVector2Array([
		Vector2(-9.0, -9.0),
		Vector2(9.0, -9.0),
		Vector2(9.0, 9.0),
		Vector2(-9.0, 9.0),
	])
	_visual.color = original_color
	add_child(_visual)


func _play_hit_feedback() -> void:
	if _visual == null:
		return
	if _hit_tween != null and _hit_tween.is_valid():
		_hit_tween.kill()

	_visual.color = Color(0.55, 0.98, 1.0, 1.0)
	_visual.scale = Vector2(1.25, 1.25)
	_hit_tween = create_tween()
	_hit_tween.set_parallel(true)
	_hit_tween.tween_property(_visual, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_hit_tween.tween_property(_visual, "color", converted_color, 0.22)
