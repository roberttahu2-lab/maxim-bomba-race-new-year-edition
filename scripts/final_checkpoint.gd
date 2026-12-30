extends Area3D

signal finished

var _triggered := false

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node3D) -> void:
	if _triggered:
		return
	if body.is_in_group("player_car"):
		_triggered = true

		var hud := get_tree().get_first_node_in_group("gui")
		if hud and hud.has_method("complete_race"):
			hud.complete_race()

		if has_node("/root/Badges"):
			Badges.unlock("да ну ты прошол")
			Badges.add_progress("Скорострел")

		finished.emit()
		var reward := randi_range(100, 500)
		Global.add_money(reward)
