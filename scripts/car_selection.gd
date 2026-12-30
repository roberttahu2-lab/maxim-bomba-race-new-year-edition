extends Node3D

const SECRET_CAR := "v1"
const ALL_BADGES_ID := "не из рупкого десятка"

var car_tween: Tween
var ui_tween: Tween

func _ready() -> void:
	enter_scene()
	show_first_three(false) # При запуске ставим без анимации

func _has_all_badges() -> bool:
	return has_node("/root/Badges") and Badges.has(ALL_BADGES_ID)

func _is_car_available(car_name: String) -> bool:
	if car_name == SECRET_CAR:
		return _has_all_badges() or Global.owns(car_name)
	return Global.owns(car_name)

func show_first_three(animate: bool = true) -> void:
	var selected_name := str(%HBoxContainer.get_child(1).name)
	
	# Останавливаем старые анимации, если игрок быстро кликает
	if ui_tween and ui_tween.is_running():
		ui_tween.kill()
	if car_tween and car_tween.is_running():
		car_tween.kill()
		
	ui_tween = create_tween().set_parallel(true)
	
	for i in range(%HBoxContainer.get_child_count()):
		var btn: Control = %HBoxContainer.get_child(i)
		btn.visible = i < 3
		btn.disabled = i != 1
		btn.text = btn.name
		
		# Ставим центр масштабирования в середину кнопки
		btn.pivot_offset = btn.size / 2.0
		
		# Центральная карточка (i == 1) чуть крупнее и ярче остальных
		var target_scale := Vector2(1.1, 1.1) if i == 1 else Vector2(0.9, 0.9)
		var target_modulate := Color.WHITE if i == 1 else Color(0.6, 0.6, 0.6, 1.0)
		
		if animate:
			ui_tween.tween_property(btn, "scale", target_scale, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			ui_tween.tween_property(btn, "modulate", target_modulate, 0.2)
		else:
			btn.scale = target_scale
			btn.modulate = target_modulate
	
	%Button_select.text = selected_name
	
	# Анимация 3D-машины в гараже
	for car: Node3D in %garage_marker.get_children():
		if car.name == selected_name:
			car.visible = true
			if animate:
				car.scale = Vector3.ZERO
				car_tween = create_tween()
				car_tween.tween_property(car, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			else:
				car.scale = Vector3.ONE
		else:
			car.visible = false
	
	var owned: bool = _is_car_available(selected_name)
	%Button_select.disabled = not owned
	if not owned:
		%Button_select.text = "🔒 " + selected_name + " (Лох)"
		%Button_race.disabled = true
	else:
		Global.selected_car = selected_name
		%Button_race.disabled = false

func _on_button_left_pressed() -> void:
	var last_car = %HBoxContainer.get_child(-1)
	%HBoxContainer.move_child(last_car, 0)
	show_first_three(true)

func _on_button_right_pressed() -> void:
	var first_car = %HBoxContainer.get_child(0)
	%HBoxContainer.move_child(first_car, -1)
	show_first_three(true)

func _on_button_race_pressed() -> void:
	if not _is_car_available(Global.selected_car) and Global.selected_car != "default_car":
		return
	get_tree().change_scene_to_file("res://ui/map_select/select_map.tscn")

func _on_button_shop_pressed() -> void:
	# Блокируем кнопку, чтобы игрок не нажал дважды во время анимации
	$Control/Control_ui/Button_shop.disabled = true 
	
	# Создаём слой поверх всего интерфейса
	var layer := CanvasLayer.new()
	layer.layer = 100
	get_tree().root.add_child(layer)
	
	# Создаём тёмную шторку на весь экран
	var curtain := ColorRect.new()
	curtain.color = Color(0.08, 0.08, 0.1, 1.0) # Тёмно-графитовый цвет (можно поставить Color.BLACK)
	curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(curtain)
	
	# Ставим шторку строго под нижний край экрана
	var screen_height := get_viewport().get_visible_rect().size.y
	curtain.position.y = screen_height
	
	# Плавно поднимаем её вверх
	var tween := create_tween()
	tween.tween_property(curtain, "position:y", 0.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	await tween.finished
	
	# Меняем сцену и удаляем временный слой
	get_tree().change_scene_to_file("res://ui/shop/shop_car/shop.tscn")
	layer.queue_free()

func enter_scene() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	get_tree().root.add_child(layer)
	
	var curtain := ColorRect.new()
	curtain.color = Color(0.08, 0.08, 0.1, 1.0)
	curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE # Не блокируем клики по магазину во время открытия
	layer.add_child(curtain)
	
	var screen_height := get_viewport().get_visible_rect().size.y
	# Начинаем с полностью закрытого экрана
	curtain.position.y = 0.0 
	
	# Плавно уводим шторку за верхний край экрана
	var tween := create_tween()
	tween.tween_property(curtain, "position:y", -screen_height, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tween.finished
	
	layer.queue_free()
