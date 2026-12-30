extends CanvasLayer

const ITEMS := {
	"bmm":    {"price": 0,    "type": "car"},
	"bmw":    {"price": 1500, "type": "car"},
	"lada":   {"price": 300,  "type": "car"},
	"mango":  {"price": 2000, "type": "car"},
	"cretu":  {"price": 1000, "type": "car"},
	"zaz":    {"price": 300,  "type": "car"},
	"saurma": {"price": 50,   "type": "item"},
	"kvas":   {"price": 30,   "type": "item"},
}

@onready var _msg_label: Label = $Control/msg_label

var _entries: Dictionary = {}
var _msg_tween: Tween

func _ready() -> void:
	enter_scene()
	var panel := find_child("panel_menu", true, false)
	if panel == null:
		push_error("shop.gd: не найден узел panel_menu")
		return
	for node in panel.find_children("*", "Control", true, false):
		if not "text" in node:
			continue
		var id := String(node.text).strip_edges().to_lower()
		if ITEMS.has(id):
			_entries[id] = node
			_bind(node, id)
	Global.money_changed.connect(func(_m: int) -> void: _refresh())
	_refresh()

func _bind(node: Control, id: String) -> void:
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if node is BaseButton:
		node.pressed.connect(_on_item_pressed.bind(id))
	else: # обычный Label
		node.mouse_filter = Control.MOUSE_FILTER_STOP
		node.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				_on_item_pressed(id))

func _on_item_pressed(id: String) -> void:
	var item: Dictionary = ITEMS[id]
	var price: int = item.price

	if item.type == "car":
		if Global.owns(id):
			_say("%s 2 раза покупать?" % id)
			return
		if Global.spend(price):
			Global.unlock(id)
			# Выдаём «Первае ведро» при покупке машины (не бесплатной «bmm»)
			if price > 0 and has_node("/root/Badges"):
				Badges.unlock("Первае ведро")
			_say("Куплено: %s" % id)
		else:
			_say("Если нету в доме денег\n — привяжите к заду веник,\n привяжите и метите.\n Наметёте приходите!\n Нужно %d" % price)
	else:
		if Global.spend(price):
			Global.add_item(id)
			if id == "saurma" and has_node("/root/Badges"):
				Badges.add_progress("панос")
			_say("Куплено: %s (у тебя: %d)" % [id, Global.inventory[id]])
		else:
			_say("бомж Нужно %d" % price)
			if has_node("/root/Badges"):
				Badges.unlock("бомж")
	_refresh()

func _refresh() -> void:
	$Control/money_label.text = "Деньги: %d" % Global.money
	for id: String in _entries:
		var item: Dictionary = ITEMS[id]
		var node: Control = _entries[id]
		if item.type == "car":
			node.text = "%s  ✓" % id if Global.owns(id) else "%s  —  %d" % [id, item.price]
		else:
			var have := int(Global.inventory.get(id, 0))
			node.text = "%s  —  %d  (x%d)" % [id, item.price, have]

func _say(text: String) -> void:
	_msg_label.text = text
	if _msg_tween and _msg_tween.is_valid():
		_msg_tween.kill()
	_msg_tween = create_tween()
	_msg_tween.tween_interval(2.0)
	_msg_tween.tween_callback(func() -> void: _msg_label.text = "")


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

func _on_button_shop_pressed() -> void:
	$Control/Button_shop.disabled = true 
	
	var layer := CanvasLayer.new()
	layer.layer = 100
	get_tree().root.add_child(layer)
	
	var curtain := ColorRect.new()
	curtain.color = Color(0.08, 0.08, 0.1, 1.0)
	curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(curtain)
	
	var screen_height := get_viewport().get_visible_rect().size.y
	# Начинаем снизу за пределами экрана
	curtain.position.y = screen_height
	
	# Поднимаем шторку до полного закрытия
	var tween := create_tween()
	tween.tween_property(curtain, "position:y", 0.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await tween.finished
	
	get_tree().change_scene_to_file("res://ui/car_select/car_selection.tscn")
	layer.queue_free()
