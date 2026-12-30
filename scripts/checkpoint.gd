extends Area3D

signal collected

var is_collected: bool = false

func _ready() -> void:
	add_to_group("checkpoint")
	body_entered.connect(_body_entered)

func _body_entered(body: Node3D) -> void:
	if _counts_for_local_driver(body):
		is_collected = true
		collected.emit()
		queue_free()

func _counts_for_local_driver(body: Node) -> bool:
	if not body.is_in_group("player_car"):
		return false
	if not Network.is_race:
		return true
	return body.is_in_group("local_player_car")
