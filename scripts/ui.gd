extends Control

@export var km_label: Label 
@export var speed_multiplier: float = 3.6 
@export var car_group: String = "player_car" 
@export var last_second_threshold: float = 3.0
@onready var check_label_2: Label = $Panel/checkpoints/check_label
@onready var time_label_2: Label = $Panel/time/time_label
@onready var mango: Control = $"Pause Menu/mango"
@onready var lose_panel: Panel = $lose_panel
@onready var win_panel: Panel = $win_panel

var max_time: float = 120.0 
var time_left: float = 120.0
var is_race_finished: bool = false

func _process(_delta: float) -> void:
	if Network.is_race:
		var owner := get_parent()
		if owner and not owner.is_in_group("local_player_car"):
			return
	var car := get_tree().get_first_node_in_group("local_player_car") as VehicleBody3D
	if car == null:
		car = get_tree().get_first_node_in_group(car_group) as VehicleBody3D
	if car and km_label:
		var kmh := int(round(car.linear_velocity.length() * speed_multiplier))
		km_label.text = str(kmh)
		
	if is_race_finished:
		return
		
	time_left -= _delta
	
	if time_left <= 0.0:
		time_left = 0.0
		is_race_finished = true
		_update_timer_text()
		_on_time_up()
		return
		
	_update_timer_text()

func update_checkpoints(current: int, total: int) -> void:
	if check_label_2:
		check_label_2.text = str(current) + "/" + str(total)

func complete_race() -> void:
	if is_race_finished:
		return
	is_race_finished = true
	if mango:
		mango.rotation = 0.0
	if time_left > 0.0 and time_left <= last_second_threshold and has_node("/root/Badges"):
		Badges.unlock("в последнии миг")
		Badges.add_progress("апаздун")
	if win_panel:
		win_panel.show()

func _update_timer_text() -> void:
	if time_label_2:
		var minutes: int = int(time_left / 60.0)
		var seconds: int = int(time_left) % 60
		time_label_2.text = "%d:%02d" % [minutes, seconds]
		if time_left <= 15.0:
			time_label_2.modulate = Color("#E24B4A")
	if mango:
		var progress: float = 1.0 - (time_left / max_time)
		progress = clamp(progress, 0.0, 1.0)
		mango.modulate = Color.WHITE.lerp(Color(1.0, 0.15, 0.15), progress)
		
	if mango and time_left <= 15.0 and time_left > 0.0:
		mango.rotation = randf_range(-0.15, 0.15)
	elif mango:
		mango.rotation = 0.0

func _on_time_up() -> void:
	if has_node("/root/Badges"):
		Badges.unlock("ммммммм бомба вкус")
		if check_label_2:
			var parts := check_label_2.text.split("/")
			if parts.size() == 2 and int(parts[0]) >= int(parts[1]):
				Badges.unlock("не нашел путь")
	if mango:
		mango.hide()
	var car := get_tree().get_first_node_in_group("local_player_car")
	if car == null:
		car = get_tree().get_first_node_in_group(car_group)
	if car and car.has_method("explode"):
		car.explode()
	await get_tree().create_timer(2.2).timeout
	if lose_panel:
		lose_panel.show()
