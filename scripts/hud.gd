extends CanvasLayer

@onready var _ammo_label: Label = $MarginContainer/HBoxContainer/AmmoLabel

var _weapon: HitscanWeapon

func bind_weapon(weapon: HitscanWeapon) -> void:
	_weapon = weapon

func _process(_delta: float) -> void:
	if _weapon:
		_ammo_label.text = "%d / %d" % [_weapon.ammo, _weapon.magazine_size]
