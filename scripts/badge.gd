extends Control

@export var toast_scale: float = 0.6
@export var show_time: float = 3.0
@export var top_margin: float = 20.0

@onready var panel: Control = $ToastPanel
@onready var icon_rect: TextureRect = $ToastPanel/Icon
@onready var title_label: Label = $ToastPanel/VBoxContainer/TitleLabel
@onready var desc_label: Label = $ToastPanel/VBoxContainer/DescLabel

func setup(title: String, desc: String, icon: Texture2D = null) -> void:
	title_label.text = title
	desc_label.text = desc
	if icon:
		icon_rect.texture = icon

func play() -> void:
	$badge.play()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in find_children("*", "Control", true, false):
		(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE

	position = Vector2.ZERO
	await get_tree().process_frame

	var vp := get_viewport_rect().size
	var scaled_size := panel.size * toast_scale

	panel.scale = Vector2(toast_scale, toast_scale)
	# Точка опоры по центру сверху (удобно для позиционирования)
	panel.pivot_offset = Vector2(panel.size.x / 2.0, 0.0)
	panel.position.x = (vp.x - panel.size.x) / 2.0

	# Скрытая позиция за нижним краем экрана и целевая позиция с отступом снизу
	var hidden_y := vp.y + 30.0
	var target_y := vp.y - scaled_size.y - top_margin # top_margin теперь работает как отступ снизу
	panel.position.y = hidden_y

	var tw := create_tween()
	tw.tween_property(panel, "position:y", target_y, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(show_time)
	tw.tween_property(panel, "position:y", hidden_y, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	await tw.finished
	queue_free()
