extends Node3D
class_name BulletTracer

@export var speed := 120.0
@export var lifetime := 1.2
@export var scale_factor := 1.0

var _direction: Vector3 = Vector3.FORWARD

func setup(origin: Vector3, direction: Vector3, scale_value: float = 1.0) -> void:
	_direction = direction.normalized()
	if scale_value <= 0.0:
		scale_value = scale_factor
	global_transform.origin = origin
	look_at(origin + _direction, Vector3.UP)
	scale = Vector3.ONE * scale_value

func _ready() -> void:
	set_as_top_level(true)

func _process(delta: float) -> void:
	global_transform.origin += _direction * speed * delta
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
