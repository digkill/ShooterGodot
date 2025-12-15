extends Node3D

@export var player_scene: PackedScene
@export var map_scene: PackedScene
@export var hud_scene: PackedScene

@onready var _spawn_point: Marker3D = $SpawnPoint

var _player: Node3D
var _hud: CanvasLayer

func _ready() -> void:
	_spawn_map()
	_spawn_player()

func _spawn_map() -> void:
	if not map_scene:
		push_warning("Map scene is missing on Main.")
		return
	var map_instance: Node = map_scene.instantiate()
	add_child(map_instance)

func _spawn_player() -> void:
	if not player_scene:
		push_warning("Player scene is missing on Main.")
		return
	_player = player_scene.instantiate()
	_player.global_transform.origin = _spawn_point.global_transform.origin
	add_child(_player)
	_attach_hud()

func _attach_hud() -> void:
	if not hud_scene:
		return
	_hud = hud_scene.instantiate()
	add_child(_hud)
	var weapon: HitscanWeapon = _player.get_node_or_null("Pivot/WeaponSocket/HitscanWeapon") as HitscanWeapon
	if _hud.has_method("bind_weapon") and weapon:
		_hud.bind_weapon(weapon)
