extends StaticBody3D

@onready var _health: Health = $Health

func _ready() -> void:
	_health.died.connect(_on_died)

func apply_damage(amount: float) -> void:
	_health.apply_damage(amount)

func _on_died() -> void:
	queue_free()
