extends Node3D

const CAR_SCENES := {
	"zaz": "res://cars/zaz/car/zaz.tscn",
	"lada": "res://cars/lada/car/lada.tscn",
	"bmm": "res://cars/bmm/car/bmm.tscn",
	"bmw": "res://cars/bmw/car/bmw.tscn",
	"v1": "res://cars/v1/car/v1.tscn",
	"cretu": "res://cars/cretu/car/cretu.tscn",
	"mango": "res://cars/mango/mango.tscn",
}

var _roster_label: Label

func _ready() -> void:
	if Network.is_race and not Network.players.is_empty():
		_spawn_online()
		return

	var car_path: String = CAR_SCENES.get(str(Global.selected_car), "")
	if car_path == "" or not ResourceLoader.exists(car_path):
		push_warning("Не найдена сцена машины: %s" % str(Global.selected_car))
		return

	var car_scene := load(car_path) as PackedScene
	if car_scene == null:
		return

	var instance_car := car_scene.instantiate() as Node3D
	add_child(instance_car)

	var spawn_points := get_tree().get_nodes_in_group("spawn_point")
	var spawn_point := spawn_points[0] as Node3D if not spawn_points.is_empty() else null
	if spawn_point != null:
		instance_car.global_transform = spawn_point.global_transform
	else:
		push_warning("Не найден узел spawn_point в сцене %s" % name)


func _exit_tree() -> void:
	if Network.roster_changed.is_connected(_refresh_roster):
		Network.roster_changed.disconnect(_refresh_roster)


func _spawn_online() -> void:
	var spawn_points := get_tree().get_nodes_in_group("spawn_point")
	var spawn_point := spawn_points[0] as Node3D if not spawn_points.is_empty() else null
	var keys: Array = Network.players.keys()
	keys.sort_custom(func(a: Variant, b: Variant) -> bool: return int(str(a)) < int(str(b)))
	var slot := 0
	for key in keys:
		var peer_id := int(str(key))
		var info: Dictionary = Network.players[key]
		var packed := load(Network.scene_for_car(str(info.get("car", "lada")))) as PackedScene
		if packed == null:
			continue
		var car := packed.instantiate() as Node3D
		car.name = "car_%d" % peer_id
		car.set_multiplayer_authority(peer_id)
		add_child(car)
		var xf := spawn_point.global_transform if spawn_point != null else Transform3D(Basis.IDENTITY, Vector3(0, 1, 0))
		xf.origin += xf.basis.x * float(slot) * 3.5
		xf.origin.y += 0.4
		car.global_transform = xf
		slot += 1
	if spawn_point == null:
		push_warning("Не найден узел spawn_point в сцене %s" % name)
	_build_roster()
	Network.roster_changed.connect(_refresh_roster)


func _build_roster() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 30
	add_child(layer)
	_roster_label = Label.new()
	_roster_label.position = Vector2(28, 24)
	_roster_label.add_theme_font_size_override("font_size", 28)
	_roster_label.add_theme_color_override("font_color", Color.WHITE)
	_roster_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_roster_label.add_theme_constant_override("outline_size", 8)
	layer.add_child(_roster_label)
	_refresh_roster()


func _refresh_roster() -> void:
	if _roster_label == null:
		return
	var lines: PackedStringArray = []
	var alive := {}
	var keys: Array = Network.players.keys()
	keys.sort_custom(func(a: Variant, b: Variant) -> bool: return int(str(a)) < int(str(b)))
	var me := multiplayer.get_unique_id()
	for key in keys:
		var info: Dictionary = Network.players[key]
		var mark := "  ← ты" if int(str(key)) == me else ""
		lines.append(str(info.get("name", "игрок")) + mark)
		alive["car_%s" % str(key)] = true
	for child in get_children():
		if str(child.name).begins_with("car_") and not alive.has(str(child.name)):
			child.queue_free()
	_roster_label.text = "\n".join(lines)
