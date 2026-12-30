extends Area3D

signal collected

var is_collected: bool = false

func _ready() -> void:
	add_to_group("checkpoint")
	body_entered.connect(_body_entered)

func _body_entered(body: Node3D) -> void:
	if body.is_in_group("player_car"):
		is_collected = true
		collected.emit()
		queue_free()
