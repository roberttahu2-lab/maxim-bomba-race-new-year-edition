extends Control

var _is_dragging := false
var _last_drag_position: Vector2 = Vector2.ZERO
var _min_swipe_distance := 50
var _current_index := 0

@onready var container: Control = $HBoxContainer

func _ready() -> void:
	enter_scene()
	# Ждём кадр, чтобы контейнеры получили актуальные размеры
	await get_tree().process_frame
	_update_carousel(false)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_is_dragging = true
			_last_drag_position = event.position
		else:
			_is_dragging = false
	elif event is InputEventScreenDrag and _is_dragging:
		var delta_x: float = event.position.x - _last_drag_position.x
		if delta_x < -_min_swipe_distance:
			_swipe_right()
			_last_drag_position = event.position
		elif delta_x > _min_swipe_distance:
			_swipe_left()
			_last_drag_position = event.position

func _swipe_left() -> void:
	var count := container.get_child_count()
	if count <= 1:
		return
	_current_index = (_current_index - 1 + count) % count
	_update_carousel(true)

func _swipe_right() -> void:
	var count := container.get_child_count()
	if count <= 1:
		return
	_current_index = (_current_index + 1) % count
	_update_carousel(true)

func _update_carousel(animate: bool) -> void:
	var count := container.get_child_count()
	if count == 0:
		Global.selected_map = ""
		return

	var center_x := container.size.x * 0.5
	var spacing := 420.0 # Расстояние от центра до соседней карточки

	for i in range(count):
		var map: Control = container.get_child(i)
		var offset := i - _current_index

		# Для 2 карт соседняя уходит вправо или влево в зависимости от выбора
		if count == 2 and offset != 0:
			offset = 1 if _current_index == 0 else -1

		var is_selected := (i == _current_index)
		map.disabled = not is_selected
		map.z_index = 1 if is_selected else 0

		var owned: bool = Global.owns_map(String(map.name))
		map.text = String(map.name) if owned else "🔒 " + String(map.name)

		var target_pos_x := center_x - (map.size.x * 0.5) + (offset * spacing)
		var target_scale := Vector2.ONE if is_selected else Vector2(0.85, 0.85)
		var base_color := Color.WHITE if owned else Color(0.45, 0.45, 0.45, 1.0)
		var target_color := base_color if is_selected else base_color * Color(0.7, 0.7, 0.7, 0.8)

		map.pivot_offset = map.size * 0.5

		if animate:
			var tween := create_tween().set_parallel(true)
			tween.tween_property(map, "position:x", target_pos_x, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tween.tween_property(map, "scale", target_scale, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tween.tween_property(map, "modulate", target_color, 0.25)
		else:
			map.position.x = target_pos_x
			map.scale = target_scale
			map.modulate = target_color

	var selected_name := String(container.get_child(_current_index).name)
	Global.selected_map = selected_name

	var race := get_node_or_null("race")
	if race:
		race.disabled = not Global.owns_map(selected_name)
		race.text = "start" if not race.disabled else "🔒 купи у географо"

func _on_race_pressed() -> void:
	if not Global.owns_map(Global.selected_map):
		return
	get_tree().change_scene_to_file("res://tracks/gamemap.tscn")

func _on_button_shop_pressed() -> void:
	$"../Button_shop".disabled = true

	var layer := CanvasLayer.new()
	layer.layer = 100
	get_tree().root.add_child(layer)

	var curtain := ColorRect.new()
	curtain.color = Color(0.08, 0.08, 0.1, 1.0)
	curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(curtain)

	var screen_height := get_viewport().get_visible_rect().size.y
	curtain.position.y = screen_height

	var tween := create_tween()
	tween.tween_property(curtain, "position:y", 0.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await tween.finished

	get_tree().change_scene_to_file("res://ui/shop/shop_map/shop_map.tscn")
	layer.queue_free()

func enter_scene() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	get_tree().root.add_child(layer)

	var curtain := ColorRect.new()
	curtain.color = Color(0.08, 0.08, 0.1, 1.0)
	curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(curtain)

	var screen_height := get_viewport().get_visible_rect().size.y
	curtain.position.y = 0.0

	var tween := create_tween()
	tween.tween_property(curtain, "position:y", -screen_height, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tween.finished
	layer.queue_free()
