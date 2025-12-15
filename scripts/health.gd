extends Node
class_name Health

signal health_changed(current: float, maximum: float)
signal died

@export var max_health := 100.0

var current_health := 0.0
var _dead := false

func _ready() -> void:
	reset()

func apply_damage(amount: float) -> void:
	if _dead:
		return
	current_health = max(0.0, current_health - amount)
	health_changed.emit(current_health, max_health)
	if current_health <= 0.0:
		_dead = true
		died.emit()

func heal(amount: float) -> void:
	if _dead:
		return
	current_health = clamp(current_health + amount, 0.0, max_health)
	health_changed.emit(current_health, max_health)

func reset() -> void:
	_dead = false
	current_health = max_health
	health_changed.emit(current_health, max_health)

func is_dead() -> bool:
	return _dead
