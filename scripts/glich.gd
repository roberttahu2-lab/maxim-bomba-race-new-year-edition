extends Area3D


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	connect("body_entered", _area_entered)
	
func _area_entered(_Body: Node3D):
	Badges.unlock("ГЛИЧЧЧ")
	get_tree().reload_current_scene()
