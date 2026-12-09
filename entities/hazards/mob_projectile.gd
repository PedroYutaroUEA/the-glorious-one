class_name MobProjectile
extends Area2D

signal dissipated(origin: Vector2, by_pulse: bool)

@export var speed: float = 165.0
@export var damage: float = 15.0
@export var lifetime: float = 3.5

var direction: Vector2 = Vector2.RIGHT
var _age: float = 0.0
var _dissipated: bool = false

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	collision_layer = 8
	collision_mask = 3
	body_entered.connect(_on_body_entered)
	_sprite.play(&"fly")
	_sync_rotation()


func launch(spawn_pos: Vector2, dir: Vector2, projectile_speed: float = 165.0) -> void:
	global_position = spawn_pos
	direction = dir.normalized() if not dir.is_zero_approx() else Vector2.RIGHT
	speed = projectile_speed
	_sync_rotation()


func _physics_process(delta: float) -> void:
	if _dissipated:
		return
	global_position += direction * speed * delta
	_age += delta
	if _age >= lifetime:
		_dissipate(false)


func receive_correction_pulse(_origin: Vector2) -> void:
	_dissipate(true)


func _on_body_entered(body: Node2D) -> void:
	if _dissipated:
		return
	if body.has_method(&"apply_instant_damage"):
		body.call(&"apply_instant_damage", damage, &"projectile")
	_dissipate(false)


func _sync_rotation() -> void:
	if _sprite != null:
		_sprite.rotation = direction.angle()


func _dissipate(by_pulse: bool) -> void:
	if _dissipated:
		return
	_dissipated = true
	dissipated.emit(global_position, by_pulse)
	queue_free()
