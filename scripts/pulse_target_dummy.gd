class_name PulseTargetDummy
extends Area2D

const CLONE_FRAMES: SpriteFrames = preload("res://assets/sprites/player/meowl_clone_frames.tres")

@export var original_color: Color = Color("#58C472")
@export var accent_color: Color = Color("#D4F285")
@export var face_left: bool = true

var is_converted: bool = false
var _native_visual: Node2D = null
var _clone_sprite: AnimatedSprite2D = null
var _hit_tween: Tween = null


func _ready() -> void:
	collision_layer = 4
	collision_mask = 0
	_build_geometry()


func receive_correction_pulse(_origin: Vector2) -> void:
	if not is_converted:
		is_converted = true
		GameState.register_mob_converted()
		if _native_visual != null:
			_native_visual.visible = false
		if _clone_sprite != null:
			_clone_sprite.visible = true
			_clone_sprite.play(&"clone_side")
	_play_hit_feedback()


func _build_geometry() -> void:
	var shape_node: CollisionShape2D = CollisionShape2D.new()
	var rect_shape: RectangleShape2D = RectangleShape2D.new()
	rect_shape.size = Vector2(14.0, 20.0)
	shape_node.position = Vector2(0.0, -10.0)
	shape_node.shape = rect_shape
	add_child(shape_node)

	# Colorful native Alpha-5 inhabitant silhouette (bottom-anchored at y = 0)
	_native_visual = Node2D.new()
	add_child(_native_visual)

	var body: Polygon2D = Polygon2D.new()
	body.polygon = PackedVector2Array([
		Vector2(-7.0, 0.0),
		Vector2(-7.0, -14.0),
		Vector2(-4.0, -18.0),
		Vector2(4.0, -18.0),
		Vector2(7.0, -14.0),
		Vector2(7.0, 0.0),
	])
	body.color = original_color
	_native_visual.add_child(body)

	var crest: Polygon2D = Polygon2D.new()
	crest.polygon = PackedVector2Array([
		Vector2(-3.0, -18.0),
		Vector2(0.0, -23.0),
		Vector2(3.0, -18.0),
	])
	crest.color = accent_color
	_native_visual.add_child(crest)

	# Static desaturated Meowl clone revealed after Correction Pulse
	_clone_sprite = AnimatedSprite2D.new()
	_clone_sprite.sprite_frames = CLONE_FRAMES
	_clone_sprite.animation = &"clone_side"
	_clone_sprite.offset = Vector2(0.0, -16.0)
	_clone_sprite.flip_h = face_left
	_clone_sprite.visible = false
	add_child(_clone_sprite)


func _play_hit_feedback() -> void:
	if _clone_sprite == null:
		return
	if _hit_tween != null and _hit_tween.is_valid():
		_hit_tween.kill()

	_clone_sprite.modulate = Color(0.45, 0.98, 1.0, 1.0)
	_clone_sprite.scale = Vector2(1.2, 1.2)
	_hit_tween = create_tween()
	_hit_tween.set_parallel(true)
	_hit_tween.tween_property(_clone_sprite, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_hit_tween.tween_property(_clone_sprite, "modulate", Color.WHITE, 0.22)
