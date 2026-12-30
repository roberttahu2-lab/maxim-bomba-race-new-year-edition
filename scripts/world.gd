extends Node3D

func _ready() -> void:
	var map = null
	
	match Global.selected_map:
		"clasic":
			map = load("res://tracks/clasic/map/clasic.tscn")
		"saratov":
			map = load("res://tracks/saratov/map/saratov.tscn")
			
	if map:
		var instance_map = map.instantiate()
		add_child(instance_map)
