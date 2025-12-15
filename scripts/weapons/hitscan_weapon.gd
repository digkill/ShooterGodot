extends Node3D
class_name HitscanWeapon

@export var fire_rate := 10.0
@export var damage := 35.0
@export var range := 200.0
@export var spread_degrees := 1.2
@export var recoil := Vector2(0.8, 0.25)
@export var magazine_size := 30
@export var reload_time := 1.8

# Сигналы для анимаций
signal fired
signal reload_started
signal reload_finished

var ammo := magazine_size
var _cooldown := 0.0
var _reloading := false
var _reload_timer := 0.0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()

func tick(delta: float) -> void:
	if _cooldown > 0.0:
		_cooldown = max(0.0, _cooldown - delta)
	if _reloading:
		_reload_timer -= delta
		if _reload_timer <= 0.0:
			ammo = magazine_size
			_reloading = false
			reload_finished.emit()

func try_reload() -> bool:
	if _reloading or ammo == magazine_size:
		return false
	_reloading = true
	_reload_timer = reload_time
	reload_started.emit()
	return true

func can_fire() -> bool:
	return not _reloading and _cooldown <= 0.0 and ammo > 0

func fire(origin: Vector3, basis: Basis, exclude: Array[RID] = []) -> Dictionary:
	if not can_fire():
		return {}
	_cooldown = 1.0 / fire_rate
	ammo -= 1
	fired.emit()
	var direction: Vector3 = (-basis.z).normalized()
	if spread_degrees > 0.0:
		direction = _apply_spread(direction, deg_to_rad(spread_degrees))
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, origin + direction * range)
	query.exclude = exclude
	query.collide_with_bodies = true
	query.collide_with_areas = true
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return {
		"hit": hit,
		"direction": direction,
		"recoil": recoil,
		"damage": damage
	}

func _apply_spread(direction: Vector3, spread_radians: float) -> Vector3:
	var axis1 := direction.cross(Vector3.UP).normalized()
	if axis1.length_squared() == 0.0:
		axis1 = Vector3.RIGHT
	var axis2 := direction.cross(axis1).normalized()
	var yaw := _rng.randf_range(-spread_radians, spread_radians)
	var pitch := _rng.randf_range(-spread_radians, spread_radians)
	return (direction + axis1 * yaw + axis2 * pitch).normalized()
