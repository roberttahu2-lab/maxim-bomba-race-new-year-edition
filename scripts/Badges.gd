extends Node
# Автозагрузка (Project > Project Settings > Globals) с именем "Badges"
#
# Использование из любого скрипта:
#   Badges.unlock("first_try")          # выдать бейдж (если уже есть — ничего не будет)
#   Badges.add_progress("races_10")     # +1 к прогрессу; при достижении цели бейдж выдастся сам
#   Badges.has("first_try")             # проверить, есть ли бейдж

signal badge_unlocked(id: String)

# ПУТЬ К СЦЕНЕ ПЛАШКИ — поправь под свой, если отличается
const BADGE_SCENE_PATH := "res://ui/badges/badge.tscn"
const SAVE_PATH := "user://badges.cfg"

# Все бейджи игры. Добавляй новые просто новой строкой.
#   title  — заголовок, desc — описание
#   icon   — путь к картинке (пусто = оставить иконку из badge.tscn)
#   reward — деньги за бейдж (0 = без награды)
#   goal   — сколько раз надо вызвать add_progress (1 = обычный бейдж)
const BADGES := {
	"да ну ты прошол": {
		"title": "да ну ты прошол",
		"desc": "пройти в первый раз",
		"icon": "res://ui/badges/icons/SjD63rGaMrdo8nc68IwJI79BFEq3w14Uvh_8ZS8PiaIlwoQ7MJr6lnBolZucB7_Ogt8ELidNvcHxnKqOfO3VoAdZx_fV7Q.jpg", "reward": 100, "goal": 1
	},
	"Скорострел": {
		"title": "Скорострел",
		"desc": "проехать 10 заездов",
		"icon": "res://ui/badges/icons/images (3).jpg", "reward": 300, "goal": 10
	},
	"Первае ведро": {
		"title": "Первае ведро",
		"desc": "купить подобие машину в магазине",
		"icon": "res://ui/badges/icons/images (4).jpg", "reward": 0, "goal": 1
	},
	"панос": {
		"title": "панос",
		"desc": "купить 5 шаурм, и не встать с тулаета",
		"icon": "res://ui/badges/icons/istockphoto-2163150012-612x612.jpg", "reward": 50, "goal": 5
	},
	"бомж": {
		"title": "бомж",
		"desc": "быть настолько лохом что не купить шаурмы",
		"icon": "res://ui/badges/icons/foni-papik-pro-or12-p-kartinki-bomzh-na-prozrachnom-fone-2.png", "reward": 1, "goal": 1
	},
	"ммммммм бомба вкус": {
		"title": "ммммммм бомба вкус",
		"desc": "взорватся от бомбы",
		"icon": "", "reward": 100, "goal": 1
	},
	"не из рупкого десятка": {
		"title": "не из рупкого десятка",
		"desc": "получить все бэйджы",
		"icon": "res://ui/badges/icons/Discord_EjwCZ1zgcX.png", "reward": 0, "goal": 1
	},
	"хукер": {
		"title": "хукер",
		"desc": "ах ты читер",
		"icon": "res://ui/badges/icons/jbcj0uqbihg41.jpg", "reward": -999999, "goal": 1
	},
	"ГЛИЧЧЧ": {
		"title": "ГЛИЧЧЧ",
		"desc": "ГЛИЧЧЧ",
		"icon": "", "reward": 228, "goal": 1
	},
	"не нашел путь": {
		"title": "не нашел путь",
		"desc": "переплыл море утанул в луже",
		"icon": "res://ui/shop/shop_map/icons/Gemini_Generated_Image_8ny4908ny4908ny4.jpeg", "reward": 300, "goal": 1
	},
	"в последнии миг": {
		"title": "в последнии миг",
		"desc": "успеть в последнию секунду",
		"icon": "res://ui/badges/icons/300px-Officer_Earl_Running.jpg", "reward": 600, "goal": 1
	},
	"апаздун": {
		"title": "апаздун",
		"desc": "успеть 5 раз в последнии миг",
		"icon": "res://ui/badges/icons/e269a2dc08311cab3ac6e258b84f259b.jpg", "reward": 900, "goal": 5
	},
}

var unlocked: Dictionary = {}   # id -> true
var progress: Dictionary = {}   # id -> число

var _layer: CanvasLayer
var _queue: Array[String] = []
var _showing := false

const ALL_BADGES_ID := "не из рупкого десятка"
const EXCLUDED_FROM_PROGRESS: Array[String] = ["хукер", "ГЛИЧЧЧ"]
const MASTER_BADGE_ID := "не из рупкого десятка"

func _ready() -> void:
	
	#reset_all()
	process_mode = Node.PROCESS_MODE_ALWAYS   # плашки работают и на паузе
	_layer = CanvasLayer.new()
	_layer.layer = 100                         # поверх всего интерфейса
	add_child(_layer)
	_load()
	_check_all_badges_unlocked()
	
# ---------- Публичный API ----------
func has(id: String) -> bool:
	return unlocked.has(id)

func get_progress(id: String) -> int:
	return int(progress.get(id, 0))

func unlock(id: String) -> bool:
	if not BADGES.has(id):
		push_warning("Badges: нет бейджа '%s'" % id)
		return false
	if has(id):
		return false

	unlocked[id] = true
	progress[id] = int(BADGES[id].goal)

	var reward: int = int(BADGES[id].reward)
	if reward != 0 and has_node("/root/Global"):
		Global.add_money(reward)

	_save()
	badge_unlocked.emit(id)
	_queue.append(id)
	_process_queue()

	if id != ALL_BADGES_ID:
		_check_all_badges_unlocked()

	return true

func _check_all_badges_unlocked() -> void:
	for id: String in BADGES.keys():
		if _is_progress_badge(id) and not has(id):
			return
	unlock(MASTER_BADGE_ID)

func add_progress(id: String, amount: int = 1) -> void:
	if not BADGES.has(id) or has(id):
		return
	progress[id] = get_progress(id) + amount
	if get_progress(id) >= int(BADGES[id].goal):
		unlock(id)
	else:
		_save()

func reset_all() -> void:
	unlocked.clear()
	progress.clear()
	_save()

# ---------- Показ плашек по очереди ----------
func _process_queue() -> void:
	if _showing or _queue.is_empty():
		return
	_showing = true
	var id: String = _queue.pop_front()
	var data: Dictionary = BADGES[id]

	var toast: Control = (load(BADGE_SCENE_PATH) as PackedScene).instantiate()
	_layer.add_child(toast)
	var icon: Texture2D = null
	if data.icon != "" and ResourceLoader.exists(data.icon):
		icon = load(data.icon)
	toast.setup(data.title, data.desc, icon)
	await toast.play()
	toast.queue_free()

	_showing = false
	_process_queue()

# ---------- Сохранение ----------
func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("badges", "unlocked", unlocked)
	cfg.set_value("badges", "progress", progress)
	cfg.save(SAVE_PATH)

func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	unlocked = cfg.get_value("badges", "unlocked", {})
	progress = cfg.get_value("badges", "progress", {})

func _is_progress_badge(id: String) -> bool:
	return id != MASTER_BADGE_ID and id not in EXCLUDED_FROM_PROGRESS

func get_progress_counts() -> Dictionary:
	var total := 0
	var unlocked_count := 0
	for id: String in BADGES.keys():
		if not _is_progress_badge(id):
			continue
		total += 1
		if has(id):
			unlocked_count += 1
	return {"unlocked": unlocked_count, "total": total}
