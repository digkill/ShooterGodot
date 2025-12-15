extends Node3D
class_name WeaponAnimations

# Ссылка на AnimationPlayer из модели
@onready var _animation_player: AnimationPlayer = null

# Ссылка на модель оружия (должна быть соседним узлом)
@onready var _weapon_model: Node3D = null

# Названия анимаций (будут автоматически определены)
var _animations: Dictionary = {}

# Текущее состояние
var _current_state: String = "idle"
var _is_reloading: bool = false

func _ready() -> void:
	# Найти модель оружия (соседний узел WeaponModel)
	var parent = get_parent()
	if parent:
		_weapon_model = parent.get_node_or_null("WeaponModel")
		if _weapon_model:
			# Найти AnimationPlayer в модели
			_find_animation_player(_weapon_model)
	
	# Если не нашли в модели, попробуем найти в родительском узле
	if _animation_player == null:
		_find_animation_player(get_parent())
	
	if _animation_player == null:
		push_error("WeaponAnimations: AnimationPlayer not found in weapon model!")
		return
	
	# Сканировать все доступные анимации
	_scan_animations()

func _find_animation_player(node: Node) -> void:
	if node is AnimationPlayer:
		_animation_player = node
		return
	
	for child in node.get_children():
		_find_animation_player(child)

func _scan_animations() -> void:
	if _animation_player == null:
		return
	
	# Получить список всех анимаций
	var animation_list = _animation_player.get_animation_list()
	
	# Вывести ВСЕ доступные анимации
	print("WeaponAnimations: All available animations in model:")
	for anim_name in animation_list:
		print("  - ", anim_name)
	
	# Попытаться найти анимации по ключевым словам
	for anim_name in animation_list:
		var lower_name = anim_name.to_lower()
		
		# Определить тип анимации по названию (более расширенный поиск)
		if "fire" in lower_name or "shoot" in lower_name or "shot" in lower_name or "shooting" in lower_name:
			if not _animations.has("fire") or _animations["fire"] == "":
				_animations["fire"] = anim_name
		elif "reload" in lower_name or "reloading" in lower_name:
			if not _animations.has("reload") or _animations["reload"] == "":
				_animations["reload"] = anim_name
		elif "idle" in lower_name:
			if not _animations.has("idle") or _animations["idle"] == "":
				_animations["idle"] = anim_name
		elif "aim" in lower_name or "ads" in lower_name or "aiming" in lower_name:
			if not _animations.has("aim") or _animations["aim"] == "":
				_animations["aim"] = anim_name
		elif "draw" in lower_name or "equip" in lower_name or "deploy" in lower_name:
			if not _animations.has("draw") or _animations["draw"] == "":
				_animations["draw"] = anim_name
		elif "walk" in lower_name or "moving" in lower_name:
			if not _animations.has("walk") or _animations["walk"] == "":
				_animations["walk"] = anim_name
		elif "sprint" in lower_name or "run" in lower_name or "running" in lower_name:
			if not _animations.has("sprint") or _animations["sprint"] == "":
				_animations["sprint"] = anim_name
		elif "inspect" in lower_name:
			if not _animations.has("inspect"):
				_animations["inspect"] = anim_name
		elif "empty" in lower_name and "reload" in lower_name:
			if not _animations.has("reload_empty"):
				_animations["reload_empty"] = anim_name
		elif "tactical" in lower_name or "tac" in lower_name:
			if not _animations.has("tactical_reload"):
				_animations["tactical_reload"] = anim_name
	
	# Если не нашли стандартные анимации, используем первые доступные
	if _animations.is_empty() and animation_list.size() > 0:
		# Попробуем использовать первую анимацию как idle
		_animations["idle"] = animation_list[0]
		if animation_list.size() > 1:
			_animations["fire"] = animation_list[1]
		if animation_list.size() > 2:
			_animations["reload"] = animation_list[2]
	
	# Вывести информацию о сопоставленных анимациях
	print("WeaponAnimations: Mapped animations:")
	for key in _animations:
		print("  - ", key, ": ", _animations[key])
	
	# Воспроизвести idle анимацию по умолчанию
	play_idle()

func play_animation(anim_key: String, force: bool = false) -> void:
	if _animation_player == null:
		return
	
	if not _animations.has(anim_key):
		return
	
	var anim_name = _animations[anim_key]
	
	# Проверить, что анимация существует
	if not _animation_player.has_animation(anim_name):
		return
	
	# Если анимация уже играет и не force, не перезапускать
	if _animation_player.current_animation == anim_name and not force:
		return
	
	_animation_player.play(anim_name)
	_current_state = anim_key

func play_fire() -> void:
	if _is_reloading:
		return
	play_animation("fire", true)

func play_reload() -> void:
	_is_reloading = true
	play_animation("reload", true)
	
	# Получить длительность анимации перезарядки
	if _animation_player and _animations.has("reload"):
		var anim_name = _animations["reload"]
		if _animation_player.has_animation(anim_name):
			var anim = _animation_player.get_animation(anim_name)
			var duration = anim.length
			# Сбросить флаг перезарядки после завершения анимации
			get_tree().create_timer(duration).timeout.connect(_on_reload_finished)

func _on_reload_finished() -> void:
	_is_reloading = false
	play_idle()

func play_idle() -> void:
	if _is_reloading:
		return
	play_animation("idle")

func play_aim(aiming: bool) -> void:
	if _is_reloading:
		return
	
	if aiming and _animations.has("aim"):
		play_animation("aim")
	elif not aiming:
		play_idle()

func play_walk(walking: bool) -> void:
	if _is_reloading:
		return
	
	if walking and _animations.has("walk"):
		play_animation("walk")
	elif not walking:
		play_idle()

func play_sprint(sprinting: bool) -> void:
	if _is_reloading:
		return
	
	if sprinting and _animations.has("sprint"):
		play_animation("sprint")
	elif not sprinting:
		play_idle()

func play_draw() -> void:
	if _animations.has("draw"):
		play_animation("draw", true)
		# После draw перейти на idle
		if _animation_player and _animations.has("draw"):
			var anim_name = _animations["draw"]
			if _animation_player.has_animation(anim_name):
				var anim = _animation_player.get_animation(anim_name)
				var duration = anim.length
				get_tree().create_timer(duration).timeout.connect(play_idle)

func get_animation_player() -> AnimationPlayer:
	return _animation_player

# Получить список всех доступных анимаций
func get_all_animations() -> Array:
	if _animation_player == null:
		return []
	return _animation_player.get_animation_list()

# Получить словарь сопоставленных анимаций
func get_mapped_animations() -> Dictionary:
	return _animations.duplicate()

# Воспроизвести любую анимацию по имени
func play_animation_by_name(anim_name: String, force: bool = false) -> void:
	if _animation_player == null:
		return
	
	if not _animation_player.has_animation(anim_name):
		push_warning("Animation '", anim_name, "' not found!")
		return
	
	if _animation_player.current_animation == anim_name and not force:
		return
	
	_animation_player.play(anim_name)
	_current_state = anim_name

# Воспроизвести анимацию инспектирования оружия
func play_inspect() -> void:
	if _is_reloading:
		return
	if _animations.has("inspect"):
		play_animation("inspect", true)
		# После inspect перейти на idle
		if _animation_player and _animations.has("inspect"):
			var anim_name = _animations["inspect"]
			if _animation_player.has_animation(anim_name):
				var anim = _animation_player.get_animation(anim_name)
				var duration = anim.length
				get_tree().create_timer(duration).timeout.connect(play_idle)
