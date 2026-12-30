extends Area3D

signal finished

var _triggered: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if _triggered:
		return
	if not body.is_in_group("player_car"):
		return
	if Network.is_race and not body.is_in_group("local_player_car"):
		return

	_triggered = true

	var hud := get_tree().get_first_node_in_group("gui")
	if hud and hud.has_method("complete_race"):
		hud.complete_race()

	if has_node("/root/Badges"):
		Badges.unlock("да ну ты прошол")
		Badges.add_progress("Скорострел")

	finished.emit()

	var reward: int = randi_range(100, 500)
	Global.add_money(reward)
