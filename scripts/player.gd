extends CharacterBody3D

@export var move_speed := 6.0
@export var sprint_speed := 8.5
@export var acceleration := 12.0
@export var air_acceleration := 4.0
@export var jump_velocity := 5.5
# CS:GO-like sensitivity: 0.0022 is equivalent to sensitivity 2.5 in CS:GO
# Adjust this value to match your preferred CS:GO sensitivity
@export var mouse_sensitivity := 0.0022
@export var camera_pitch_limits := Vector2(-89.0, 89.0)
# CS:GO default FOV is 90 (4:3) or 106.26 (16:9), using 90 as standard
@export var fov_idle := 52.0  # Чуть больше зум к оружию
@export var fov_aim := 36.0   # Сильнее приближение при прицеливании
@export var aim_lerp_speed := 6.0
@export var crouch_speed := 3.5
@export var crouch_height_offset := -0.6
@export var crouch_lerp_speed := 10.0

# Параметры модели оружия (настраиваются через инспектор)
@export_group("Weapon Model")
@export var weapon_socket_position := Vector3(0.35, -0.4, -0.2)  # Позиция WeaponSocket (CS:GO стиль: право, вниз, вперед)
@export var weapon_model_scale := Vector3(1.0, 1.0, 1.0)  # Масштаб модели оружия (X, Y, Z)
@export var weapon_model_position := Vector3(0.0, 0.0, 0.0)  # Позиция модели относительно WeaponSocket
@export var weapon_model_rotation := Vector3(0.0, 180.0, 0.0)  # Поворот модели (в градусах)

# Визуальные пули/трейсеры
@export_group("Bullet Visual")
@export var bullet_visual_scene: PackedScene  # По умолчанию загрузится ak-47_bullet.glb
@export var bullet_visual_speed := 120.0
@export var bullet_visual_lifetime := 1.2
@export var bullet_visual_scale := 0.1  # Уменьшаем модель пули в 10 раз

@onready var _pivot: Node3D = $Pivot
@onready var _camera: Camera3D = $Pivot/Camera3D
@onready var _weapon_socket: Node3D = $Pivot/WeaponSocket
@onready var _weapon: HitscanWeapon = $Pivot/WeaponSocket/HitscanWeapon
@onready var _muzzle: Marker3D = $Pivot/WeaponSocket/Muzzle
@onready var _weapon_model: Node3D = $Pivot/WeaponSocket/WeaponModel
@onready var _weapon_animations: WeaponAnimations = $Pivot/WeaponSocket/WeaponAnimations
@onready var _health: Health = $Health

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

var _aiming := false
var _mouse_captured := true
var _recoil_offset := Vector2.ZERO
var _is_crouching := false
var _is_moving := false
var _is_sprinting := false
var _base_pivot_height := 0.0
var _spawn_origin := Vector3.ZERO
var _yaw := 0.0
var _pitch := 0.0
const BULLET_TRACER_SCRIPT := preload("res://scripts/weapons/bullet_tracer.gd")

func _ready() -> void:
	# CS:GO uses raw mouse input - capture mouse immediately
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	# Базовая высота камеры (уровень глаз) - должна соответствовать высоте Pivot в сцене
	_base_pivot_height = _pivot.position.y
	_spawn_origin = global_transform.origin
	_health.died.connect(_on_died)
	_yaw = rotation.y
	_pitch = _pivot.rotation.x
	_apply_view_rotation()
	
	# Применить позицию WeaponSocket (CS:GO стиль)
	if _weapon_socket:
		_weapon_socket.position = weapon_socket_position
	
	# Подключить сигналы оружия к анимациям
	if _weapon:
		_weapon.fired.connect(_on_weapon_fired)
		_weapon.reload_started.connect(_on_weapon_reload_started)
		_weapon.reload_finished.connect(_on_weapon_reload_finished)
	
	# Применить настройки к модели оружия
	if _weapon_model:
		# Убедиться, что модель видима
		_weapon_model.visible = true
		
		# Применить позицию
		_weapon_model.position = weapon_model_position
		
		# Применить поворот (конвертируем градусы в радианы)
		_weapon_model.rotation_degrees = weapon_model_rotation
		
		# Применить масштаб
		_weapon_model.scale = weapon_model_scale
		
		print("WeaponModel settings applied:")
		print("  Position: ", weapon_model_position)
		print("  Rotation: ", weapon_model_rotation, " degrees")
		print("  Scale: ", weapon_model_scale)
		
		# Убедиться, что все дочерние узлы видимы
		await get_tree().process_frame
		_make_weapon_visible(_weapon_model)
	else:
		push_error("WeaponModel not found! Check Player.tscn structure.")
	
	# Воспроизвести анимацию появления оружия (с небольшой задержкой для загрузки модели)
	if _weapon_animations:
		await get_tree().process_frame
		_weapon_animations.play_draw()
	
	# Если сцена пули не задана в инспекторе, используем ak-47_bullet.glb
	if bullet_visual_scene == null:
		var default_scene = load("res://assets/models/guns/ak-47_bullet.glb")
		if default_scene is PackedScene:
			bullet_visual_scene = default_scene

func _input(event: InputEvent) -> void:
	# Process mouse input in _input() for maximum responsiveness (CS:GO style)
	# This ensures mouse movement is processed as early as possible in the input chain
	if event is InputEventMouseMotion and _mouse_captured:
		_look(event.relative)
	if event.is_action_pressed("pause"):
		_toggle_mouse_capture()

func _physics_process(delta: float) -> void:
	_weapon.tick(delta)
	_handle_input(delta)
	_handle_movement(delta)
	apply_gravity(delta)
	move_and_slide()
	_apply_recoil_decay(delta)
	_update_camera_fov(delta)
	_update_crouch(delta)
	_update_weapon_animations()

func apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta

func _handle_input(delta: float) -> void:
	_aiming = Input.is_action_pressed("aim")
	_is_crouching = Input.is_action_pressed("crouch")
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity
	if Input.is_action_just_pressed("reload"):
		_weapon.try_reload()
	if Input.is_action_pressed("fire"):
		_fire_weapon()

func _handle_movement(delta: float) -> void:
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	var target_speed := crouch_speed if _is_crouching else move_speed
	var is_sprinting := Input.is_action_pressed("sprint") and input_dir.y > 0.1 and not _is_crouching
	if is_sprinting:
		target_speed = sprint_speed
	var target_velocity := direction * target_speed
	var accel := acceleration if is_on_floor() else air_acceleration
	velocity.x = lerp(velocity.x, target_velocity.x, accel * delta)
	velocity.z = lerp(velocity.z, target_velocity.z, accel * delta)
	
	# Сохранить состояние движения для анимаций
	_is_moving = input_dir.length() > 0.1
	_is_sprinting = is_sprinting

func _fire_weapon() -> void:
	var shot: Dictionary = _weapon.fire(_camera.global_transform.origin, _camera.global_transform.basis, [get_rid()])
	if shot.is_empty():
		return
	_recoil_offset += shot.get("recoil", Vector2.ZERO)
	_spawn_bullet_tracer(shot.get("direction", (-_camera.global_transform.basis.z)))
	var hit: Dictionary = shot.get("hit", {}) as Dictionary
	if hit.has("collider") and hit.collider and hit.collider.has_method("apply_damage"):
		hit.collider.apply_damage(shot.get("damage", 0.0))
	if hit.has("position"):
		_debug_hit_marker(hit.position)

func _look(relative: Vector2) -> void:
	# CS:GO-style direct mouse input - no smoothing, instant response
	# Invert Y axis to match CS:GO (negative for up, positive for down)
	_yaw += -relative.x * mouse_sensitivity
	_pitch = clamp(_pitch - relative.y * mouse_sensitivity, deg_to_rad(camera_pitch_limits.x), deg_to_rad(camera_pitch_limits.y))
	_recoil_offset.y = clamp(_recoil_offset.y, -5.0, 5.0)
	# Apply rotation immediately - no interpolation for camera (CS:GO style)
	_apply_view_rotation()

func _apply_recoil_decay(delta: float) -> void:
	if _recoil_offset == Vector2.ZERO:
		return
	var decay := 6.0 * delta
	var offset_to_apply := _recoil_offset * decay
	_recoil_offset -= offset_to_apply
	_pitch = clamp(_pitch + deg_to_rad(offset_to_apply.x), deg_to_rad(camera_pitch_limits.x), deg_to_rad(camera_pitch_limits.y))
	_yaw += deg_to_rad(offset_to_apply.y)
	_apply_view_rotation()

func _update_camera_fov(delta: float) -> void:
	var desired_fov := fov_aim if _aiming else fov_idle
	_camera.fov = lerp(_camera.fov, desired_fov, aim_lerp_speed * delta)

func _update_crouch(delta: float) -> void:
	var desired_height := _base_pivot_height + (crouch_height_offset if _is_crouching else 0.0)
	_pivot.position.y = lerp(_pivot.position.y, desired_height, crouch_lerp_speed * delta)

func _toggle_mouse_capture() -> void:
	_mouse_captured = not _mouse_captured
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED if _mouse_captured else Input.MOUSE_MODE_VISIBLE)

func _debug_hit_marker(position: Vector3) -> void:
	var indicator := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.05
	indicator.mesh = mesh
	indicator.global_transform.origin = position
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1, 0, 0, 0.8)
	indicator.material_override = mat
	get_tree().current_scene.add_child(indicator)
	get_tree().create_timer(1.0).timeout.connect(indicator.queue_free)

func apply_damage(amount: float) -> void:
	_health.apply_damage(amount)

func _on_died() -> void:
	global_transform.origin = _spawn_origin
	velocity = Vector3.ZERO
	_health.reset()

func _apply_view_rotation() -> void:
	rotation.y = _yaw
	_pivot.rotation.x = _pitch

# Убедиться, что все узлы модели видимы
func _make_weapon_visible(node: Node) -> void:
	if node.has_method("set") and "visible" in node:
		node.visible = true
	if node is MeshInstance3D:
		node.visible = true
		node.cast_shadow = MeshInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_make_weapon_visible(child)

# Отладочная функция для проверки структуры модели оружия
func _check_weapon_model_children(node: Node, depth: int = 0) -> void:
	var indent = ""
	for i in range(depth):
		indent += "  "
	print(indent, node.name, " (", node.get_class(), ")")
	if "visible" in node:
		print(indent, "  visible: ", node.visible)
	if node is MeshInstance3D:
		print(indent, "  mesh: ", node.mesh != null)
		if node.mesh:
			print(indent, "  mesh name: ", node.mesh.resource_name if node.mesh.resource_name else "unnamed")
		print(indent, "  position: ", node.position)
	for child in node.get_children():
		_check_weapon_model_children(child, depth + 1)

# Создать визуальный маркер для отладки позиции оружия
func _create_debug_marker() -> void:
	var marker = MeshInstance3D.new()
	var sphere = SphereMesh.new()
	sphere.radius = 0.1
	sphere.height = 0.2
	marker.mesh = sphere
	marker.position = Vector3.ZERO
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(1, 0, 0, 1)  # Красный цвет
	mat.unshaded = true
	marker.material_override = mat
	_weapon_model.add_child(marker)
	print("Debug marker created at weapon model position")

# Обработчики сигналов оружия для анимаций
func _on_weapon_fired() -> void:
	if _weapon_animations:
		_weapon_animations.play_fire()

func _on_weapon_reload_started() -> void:
	if _weapon_animations:
		_weapon_animations.play_reload()

func _on_weapon_reload_finished() -> void:
	# Анимация перезарядки уже обрабатывается в WeaponAnimations
	pass

# Обновление анимаций оружия на основе состояния игрока
func _update_weapon_animations() -> void:
	if not _weapon_animations:
		return
	
	# Обновить анимацию прицеливания
	_weapon_animations.play_aim(_aiming)
	
	# Обновить анимацию движения
	if _is_sprinting:
		_weapon_animations.play_sprint(true)
	elif _is_moving:
		_weapon_animations.play_walk(true)
	else:
		_weapon_animations.play_sprint(false)
		_weapon_animations.play_walk(false)

# Визуальный вылет пули из дульного среза
func _spawn_bullet_tracer(direction: Vector3) -> void:
	if bullet_visual_scene == null or _muzzle == null:
		return
	var bullet_instance := bullet_visual_scene.instantiate()
	if bullet_instance == null or not (bullet_instance is Node3D):
		return
	if bullet_instance.get_script() == null:
		bullet_instance.set_script(BULLET_TRACER_SCRIPT)
	var tracer := bullet_instance as BulletTracer
	if tracer:
		tracer.speed = bullet_visual_speed
		tracer.lifetime = bullet_visual_lifetime
		tracer.scale_factor = bullet_visual_scale
		tracer.setup(_muzzle.global_transform.origin, direction, bullet_visual_scale)
	else:
		# Без скрипта просто ориентируем и ставим позицию
		bullet_instance.global_transform = Transform3D(Basis().looking_at(direction, Vector3.UP), _muzzle.global_transform.origin)
		bullet_instance.scale = bullet_instance.scale * bullet_visual_scale
	
	var scene_root := get_tree().current_scene
	if scene_root:
		scene_root.add_child(bullet_instance)
