extends Control

# Вместо жестко заданного числа используем динамический расчет
const SLIDE_TIME := 0.4
const STAGGER := 0.05

@onready var panel: Panel = $Panel
@onready var v_box_container: VBoxContainer = $Panel/VBoxContainer

var _buttons: Array[AnimatedButton] = []
var _tween: Tween = null
var _open := false

var _open_position_x: float
var _closed_position_x: float # Координата панели, когда она спрятана справа

func _ready() -> void:
	for child in v_box_container.get_children():
		if child is AnimatedButton:
			_buttons.append(child)
	
	# Запоминаем стартовую (открытую) позицию панели
	_open_position_x = panel.position.x
	
	# Рассчитываем закрытую позицию: ширина экрана + запас, чтобы панель полностью скрылась
	_closed_position_x = get_viewport_rect().size.x + 100.0
	
	_reset()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("quit"):
		_toggle(not _open)

func _toggle(should_open: bool) -> void:
	_open = should_open
	
	if _tween and _tween.is_valid():
		_tween.kill()
		
	_tween = create_tween().set_parallel()
	
	if should_open:
		panel.visible = true
		
	var count := _buttons.size()
	
	var target_panel_x = _open_position_x if should_open else _closed_position_x
	var ease_type := Tween.EASE_OUT if should_open else Tween.EASE_IN
	
	_tween.tween_property(panel, "position:x", target_panel_x, SLIDE_TIME)\
		.set_trans(Tween.TRANS_BACK).set_ease(ease_type)
		
	# Поочередный фейд кнопок
	for i in count:
		var step := i if should_open else count - 1 - i
		var target_modulate := Color.WHITE if should_open else Color.TRANSPARENT
		
		_tween.tween_property(_buttons[i], "modulate", target_modulate, SLIDE_TIME * 0.5)\
			.set_delay(step * STAGGER)
		
	_tween.tween_property(panel, "modulate", Color.WHITE if should_open else Color.TRANSPARENT, SLIDE_TIME)
	
	if not should_open:
		_tween.chain().tween_callback(func() -> void: panel.visible = false)

func _reset() -> void:
	panel.visible = false
	panel.modulate = Color.TRANSPARENT
	panel.position.x = _closed_position_x # Изначально прячем панель справа
	_open = false
	for button in _buttons:
		button.modulate = Color.TRANSPARENT

func _on_mango_pressed() -> void:
	_toggle(not _open)

func _on_настройки_pressed() -> void:
	$settings.visible = !$settings.visible

func _on_back_button_pressed() -> void:
	$settings.visible = false

func _on_старт_pressed() -> void:
	_toggle(not _open)
