extends CanvasLayer

@onready var count_label: Label = $badges_panel/count_label
@onready var close_button: Button = $badges_panel/close_button
@onready var list_container: VBoxContainer = $badges_panel/ScrollContainer/VBoxContainer

# Правая панель (details_panel)
@onready var detail_title: Label = $details_panel/TitleLabel
@onready var detail_icon: TextureRect = $details_panel/Panel/TextureRect
@onready var detail_desc: Label = $details_panel/DescLabel

# Заготовка карточки, которую вы уже сделали внутри VBoxContainer
@onready var item_template: Control = $badges_panel/ScrollContainer/VBoxContainer/badge

var _default_icon: Texture2D

func _ready() -> void:
	close_button.pressed.connect(_on_close_pressed)
	Badges.badge_unlocked.connect(func(_id): refresh())
	
	# Запоминаем стандартную иконку бомбочки из шаблона
	_default_icon = item_template.get_node("Icon").texture
	
	refresh()

func refresh() -> void:
	# 1. Обновляем счетчик сверху
	var total := Badges.BADGES.size()
	var got := Badges.unlocked.size()
	count_label.text = "%d/%d есть" % [got, total]

	# 2. Очищаем старый список (кроме самого шаблона)
	for child in list_container.get_children():
		if child != item_template:
			child.queue_free()

	item_template.visible = false
	var first_id := ""

	# 3. Создаем карточки для каждого бейджа
	for id: String in Badges.BADGES:
		if first_id == "":
			first_id = id
			
		var data: Dictionary = Badges.BADGES[id]
		var is_unlocked := Badges.has(id)
		var card := item_template.duplicate()
		card.visible = true
		list_container.add_child(card)

		# Заполняем текст и иконку карточки
		var title_lbl: Label = card.get_node("VBoxContainer/TitleLabel")
		var desc_lbl: Label = card.get_node("VBoxContainer/DescLabel")
		var icon_rect: TextureRect = card.get_node("Icon")

		title_lbl.text = data.title
		
		# Если у бейджа есть прогресс (например, 3/10), дописываем его в скобках
		if not is_unlocked and int(data.goal) > 1:
			desc_lbl.text = "%s (%d/%d)" % [data.desc, Badges.get_progress(id), int(data.goal)]
		else:
			desc_lbl.text = data.desc

		# Подставляем иконку, если указана, иначе оставляем бомбочку
		if data.icon != "" and ResourceLoader.exists(data.icon):
			icon_rect.texture = load(data.icon)
		else:
			icon_rect.texture = _default_icon

		# Если достижение еще не получено — делаем карточку полупрозрачной
		card.modulate = Color.WHITE if is_unlocked else Color(1, 1, 1, 0.45)

		# Обработка клика по карточке (если корневой узел badge — Button или TextureButton)
		if card is BaseButton:
			card.pressed.connect(func(): _select_badge(id))
		else:
			card.gui_input.connect(func(event: InputEvent):
				if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
					_select_badge(id)
			)

	# Сразу показываем первый бейдж в правой панели
	if first_id != "":
		_select_badge(first_id)

func _select_badge(id: String) -> void:
	var data: Dictionary = Badges.BADGES[id]
	var is_unlocked := Badges.has(id)

	detail_title.text = data.title
	
	# Формируем текст описания + статус + награду
	var status := "✅ Получено" if is_unlocked else "🔒 Не получено (%d/%d)" % [Badges.get_progress(id), int(data.goal)]
	var reward_text := "\nНаграда: %d$" % int(data.reward) if int(data.reward) > 0 else ""
	detail_desc.text = "%s\n\n%s%s" % [data.desc, status, reward_text]

	if data.icon != "" and ResourceLoader.exists(data.icon):
		detail_icon.texture = load(data.icon)
	else:
		detail_icon.texture = _default_icon
		
	detail_icon.modulate = Color.WHITE if is_unlocked else Color(0.3, 0.3, 0.3, 1.0)

func _on_close_pressed() -> void:
	queue_free() # или hide(), если вы скрываете окно вместо удаления
