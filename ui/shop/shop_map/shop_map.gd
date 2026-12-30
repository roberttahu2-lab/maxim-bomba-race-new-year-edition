extends CanvasLayer

# "bought" убран — теперь покупки хранит Global (owned_maps) и они сохраняются.
const MAPS_DATA := {
	"clasic": {"title": "Классика (Лох)", "desc": "Родные просторы и зимняя трасса", "price": 0},
	"mango les": {"title": "Манговый лес", "desc": "Заснеженная чаща с крутыми поворотами", "price": 500},
	"saratov": {"title": "Саратов", "desc": "Суровые дороги, из которых не выбраться", "price": 1200},
	"molocinoe": {"title": "Молочное", "desc": "Скоростной участок с гололёдом", "price": 2500}
}

var card_panel: PanelContainer
var title_label: Label
var desc_label: Label
var price_label: Label
var msg_label: Label
var money_label: Label
var action_btn: Button
var selected_map_key: String = ""
var selected_btn: BaseButton = null
var tween: Tween

func _ready() -> void:
	enter_scene()
	_create_mobile_card()
	_create_money_label()
	Global.money_changed.connect(func(_m: int) -> void: _refresh_money())
	for btn in $Control/buttons.get_children():
		if btn is BaseButton and MAPS_DATA.has(btn.name):
			btn.pivot_offset = btn.size / 2.0
			btn.pressed.connect(_on_map_tapped.bind(btn))

func _create_money_label() -> void:
	money_label = Label.new()
	money_label.position = Vector2(20, 20)
	money_label.add_theme_font_size_override("font_size", 28)
	money_label.add_theme_color_override("font_outline_color", Color.BLACK)
	money_label.add_theme_constant_override("outline_size", 8)
	$Control.add_child(money_label)
	_refresh_money()

func _refresh_money() -> void:
	money_label.text = "Деньги: %d ₽" % Global.money

func _create_mobile_card() -> void:
	card_panel = PanelContainer.new()
	card_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	card_panel.modulate.a = 0.0
	card_panel.visible = false

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.12, 0.16, 0.95)
	style.border_color = Color(1.0, 0.75, 0.2, 1.0)
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(14)
	card_panel.add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	card_panel.add_child(vbox)

	title_label = Label.new()
	title_label.add_theme_font_size_override("font_size", 20)
	title_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	vbox.add_child(title_label)

	desc_label = Label.new()
	desc_label.add_theme_font_size_override("font_size", 14)
	desc_label.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85))
	vbox.add_child(desc_label)

	vbox.add_child(HSeparator.new())

	price_label = Label.new()
	price_label.add_theme_font_size_override("font_size", 16)
	vbox.add_child(price_label)

	msg_label = Label.new()
	msg_label.add_theme_font_size_override("font_size", 14)
	msg_label.add_theme_color_override("font_color", Color(1.0, 0.4, 0.4))
	msg_label.visible = false
	vbox.add_child(msg_label)

	action_btn = Button.new()
	action_btn.custom_minimum_size = Vector2(0, 42)
	action_btn.add_theme_font_size_override("font_size", 16)
	action_btn.pressed.connect(_on_action_pressed)
	vbox.add_child(action_btn)

	$Control.add_child(card_panel)

func _on_map_tapped(btn: BaseButton) -> void:
	if selected_btn == btn and card_panel.visible:
		_close_card()
		return

	if selected_btn:
		create_tween().tween_property(selected_btn, "scale", Vector2(1.0, 1.0), 0.1)

	selected_btn = btn
	selected_map_key = btn.name
	_update_card_ui()

	await get_tree().process_frame

	var target_pos = btn.global_position + Vector2(btn.size.x / 2.0 - card_panel.size.x / 2.0, -card_panel.size.y - 14)
	var screen_size = get_viewport().get_visible_rect().size
	target_pos.x = clamp(target_pos.x, 12.0, screen_size.x - card_panel.size.x - 12.0)
	if target_pos.y < 12.0:
		target_pos.y = btn.global_position.y + btn.size.y + 14

	card_panel.global_position = target_pos + Vector2(0, 10)
	card_panel.visible = true

	if tween: tween.kill()
	tween = create_tween().set_parallel(true)
	tween.tween_property(card_panel, "modulate:a", 1.0, 0.15)
	tween.tween_property(card_panel, "global_position", target_pos, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(btn, "scale", Vector2(1.2, 1.2), 0.15)

func _update_card_ui() -> void:
	var data: Dictionary = MAPS_DATA[selected_map_key]
	title_label.text = data["title"]
	desc_label.text = data["desc"]
	msg_label.visible = false

	if Global.owns_map(selected_map_key):
		price_label.text = "✔ Куплено"
		price_label.add_theme_color_override("font_color", Color(0.3, 0.95, 0.4))
		action_btn.text = "Выбрать карту"
	elif data["price"] == 0:
		price_label.text = "Бесплатно"
		price_label.add_theme_color_override("font_color", Color(0.3, 0.95, 0.4))
		action_btn.text = "Получить"
	else:
		price_label.text = "Цена: %d ₽" % data["price"]
		price_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.2))
		action_btn.text = "Купить"

func _on_action_pressed() -> void:
	var data: Dictionary = MAPS_DATA[selected_map_key]
	if not Global.owns_map(selected_map_key):
		if Global.spend(data["price"]):
			Global.unlock_map(selected_map_key)
			_update_card_ui()
		else:
			msg_label.text = "Не хватает %d ₽" % (data["price"] - Global.money)
			msg_label.visible = true
	else:
		Global.selected_map = selected_map_key
		msg_label.text = "Карта выбрана!"
		msg_label.add_theme_color_override("font_color", Color(0.3, 0.95, 0.4))
		msg_label.visible = true

func _close_card() -> void:
	if selected_btn:
		create_tween().tween_property(selected_btn, "scale", Vector2(1.0, 1.0), 0.1)
		selected_btn = null
	if tween: tween.kill()
	tween = create_tween()
	tween.tween_property(card_panel, "modulate:a", 0.0, 0.1)
	tween.tween_callback(card_panel.hide)

# Тап в пустое место — закрыть карточку (+ клик мышью для теста на ПК)
func _unhandled_input(event: InputEvent) -> void:
	if not card_panel.visible:
		return
	var pos := Vector2.ZERO
	if event is InputEventScreenTouch and event.pressed:
		pos = event.position
	elif event is InputEventMouseButton and event.pressed:
		pos = event.position
	else:
		return
	if not card_panel.get_global_rect().has_point(pos):
		_close_card()


func _on_button_shop_pressed() -> void:
	# Блокируем кнопку, чтобы игрок не нажал дважды во время анимации
	$Button_shop.disabled = true 
	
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
	get_tree().change_scene_to_file("res://ui/map_select/select_map.tscn")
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
