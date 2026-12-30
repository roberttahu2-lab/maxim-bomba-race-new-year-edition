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

func _ready() -> void:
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
