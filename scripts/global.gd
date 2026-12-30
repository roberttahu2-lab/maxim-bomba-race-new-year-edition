extends Node

var selected_car = "bmm"
var selected_map = "clasic"

signal money_changed(new_amount: int)

const SAVE_PATH := "user://save.cfg"
const STARTER_CARS: Array[String] = ["lada"]

# Пороги для проверки баланса
const MAX_NORMAL_MONEY := 100000

var money: int = 1000000
var owned_cars: Array[String] = []
var inventory: Dictionary = {}   # например {"saurma": 2, "kvas": 1}
var _prev_money: int = 1000

const STARTER_MAPS: Array[String] = ["clasic"]
var owned_maps: Array[String] = []

func _ready() -> void:
	load_game()
	_prev_money = money
	_check_money_badges()
	print("USER DATA DIR: ", OS.get_user_data_dir())


# ---------- Проверка баланса ----------
func _check_money_badges() -> void:
	if not has_node("/root/Badges"):
		return
	if money < 0 or money >= MAX_NORMAL_MONEY:
		Badges.unlock("хукер")

# ---------- Деньги ----------
func add_money(amount: int) -> void:
	money += amount
	_check_money_badges()
	money_changed.emit(money)
	save_game()

func spend(amount: int) -> bool:
	if money < amount:
		return false
	money -= amount
	_check_money_badges()
	money_changed.emit(money)
	save_game()
	return true

# ---------- Машины ----------
func owns(car_name: String) -> bool:
	return car_name in STARTER_CARS or car_name in owned_cars

func unlock(car_name: String) -> void:
	if not owns(car_name):
		owned_cars.append(car_name)
		save_game()

# ---------- Расходники (шаурма, квас) ----------
func add_item(item_name: String, count: int = 1) -> void:
	inventory[item_name] = int(inventory.get(item_name, 0)) + count
	save_game()

func use_item(item_name: String) -> bool:
	if int(inventory.get(item_name, 0)) <= 0:
		return false
	inventory[item_name] -= 1
	save_game()
	return true

# ---------- Сохранение ----------
func save_game() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("player", "money", money)
	cfg.set_value("player", "owned_cars", owned_cars)
	cfg.set_value("player", "inventory", inventory)
	cfg.set_value("player", "owned_maps", owned_maps)
	cfg.save(SAVE_PATH)

func load_game() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	money = cfg.get_value("player", "money", money)
	owned_cars.assign(cfg.get_value("player", "owned_cars", []))
	inventory = cfg.get_value("player", "inventory", {})
	owned_maps.assign(cfg.get_value("player", "owned_maps", []))

func owns_map(map_name: String) -> bool:
	return map_name in STARTER_MAPS or map_name in owned_maps

func unlock_map(map_name: String) -> void:
	if not owns_map(map_name):
		owned_maps.append(map_name)
		save_game()

func _process(_delta: float) -> void:
	if money != _prev_money:
		_prev_money = money
		_check_money_badges()
