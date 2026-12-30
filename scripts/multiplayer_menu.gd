extends Control

const MAIN_MENU := "res://ui/main_menu/main_menu.tscn"
const CARS: Array[String] = ["lada", "zaz", "bmw", "v1"]

var _status: Label
var _ips: Label
var _rosters: Array[Label] = []
var _name_edit: LineEdit
var _ip_edit: LineEdit
var _port_edit: LineEdit
var _car_option: OptionButton

var _home: VBoxContainer
var _host_setup: VBoxContainer
var _host_lobby: VBoxContainer
var _join_setup: VBoxContainer
var _client_lobby: VBoxContainer


func _ready() -> void:
	_build()
	Network.roster_changed.connect(_refresh_players)
	Network.status_changed.connect(_set_status)
	_set_status(Network.status_text)
	_refresh_players()
	_show_only(_home)


func _exit_tree() -> void:
	if Network.roster_changed.is_connected(_refresh_players):
		Network.roster_changed.disconnect(_refresh_players)
	if Network.status_changed.is_connected(_set_status):
		Network.status_changed.disconnect(_set_status)


func _build() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var backdrop := ColorRect.new()
	backdrop.color = Color(0.07, 0.08, 0.1)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(860, 0)
	panel.add_theme_stylebox_override("panel", _panel_style())
	center.add_child(panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	panel.add_child(root)

	var title := _label("мультиплеер", 64)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(title)

	var subtitle := _label("карта classic · до 8 игроков по IP", 28)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.modulate = Color(0.75, 0.75, 0.78)
	root.add_child(subtitle)

	_status = _label("", 24)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_status)

	_name_edit = _field("имя", "бомба")
	_port_edit = _field("порт", "7777")
	_ip_edit = _field("IP хоста, например 192.168.0.10", "")
	_car_option = OptionButton.new()
	_car_option.custom_minimum_size = Vector2(0, 58)
	_car_option.add_theme_font_size_override("font_size", 28)
	_fill_cars(_car_option)

	_home = _column()
	_home.add_child(_button("создать игру", _show_host_setup))
	_home.add_child(_button("войти по IP", _show_join_setup))
	_home.add_child(_button("в меню", _leave_to_main))
	root.add_child(_home)

	_host_setup = _column()
	_host_setup.add_child(_label("имя", 22))
	_host_setup.add_child(_name_edit)
	_host_setup.add_child(_label("машина", 22))
	_host_setup.add_child(_car_option)
	_host_setup.add_child(_label("порт", 22))
	_host_setup.add_child(_port_edit)
	_host_setup.add_child(_button("открыть лобби", _on_host))
	_host_setup.add_child(_button("назад", _back_home))
	root.add_child(_host_setup)

	_ips = _label("", 28)
	_ips.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_host_lobby = _column()
	_host_lobby.add_child(_ips)
	_host_lobby.add_child(_label("в лобби", 22))
	_host_lobby.add_child(_make_roster())
	_host_lobby.add_child(_hint("Друг в той же сети вводит этот IP. Если сети разные — пробрось UDP-порт на роутере и разреши игру в брандмауэре."))
	_host_lobby.add_child(_button("поехали", _on_start))
	_host_lobby.add_child(_button("отмена", _on_cancel))
	root.add_child(_host_lobby)

	_join_setup = _column()
	_join_setup.add_child(_label("IP хоста", 22))
	_join_setup.add_child(_ip_edit)
	_join_setup.add_child(_label("порт", 22))
	var join_port := _field("порт", "7777")
	_join_setup.add_child(join_port)
	_join_setup.set_meta("port", join_port)
	_join_setup.add_child(_label("имя", 22))
	var join_name := _field("имя", "бомба")
	_join_setup.add_child(join_name)
	_join_setup.set_meta("name", join_name)
	_join_setup.add_child(_label("машина", 22))
	var join_car := OptionButton.new()
	join_car.custom_minimum_size = Vector2(0, 58)
	join_car.add_theme_font_size_override("font_size", 28)
	_fill_cars(join_car)
	_join_setup.add_child(join_car)
	_join_setup.set_meta("car", join_car)
	_join_setup.add_child(_button("подключиться", _on_join))
	_join_setup.add_child(_button("назад", _back_home))
	root.add_child(_join_setup)

	_client_lobby = _column()
	_client_lobby.add_child(_label("ждём старт хоста", 32))
	_client_lobby.add_child(_make_roster())
	_client_lobby.add_child(_button("отключиться", _on_cancel))
	root.add_child(_client_lobby)

	_show_only(_home)


func _column() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.visible = false
	return box


func _label(text: String, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color.WHITE)
	return label


func _hint(text: String) -> Label:
	var label := _label(text, 20)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.modulate = Color(0.7, 0.72, 0.76)
	return label


func _field(placeholder: String, value: String) -> LineEdit:
	var edit := LineEdit.new()
	edit.placeholder_text = placeholder
	edit.text = value
	edit.custom_minimum_size = Vector2(0, 58)
	edit.add_theme_font_size_override("font_size", 28)
	return edit


func _button(text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 72)
	button.add_theme_font_size_override("font_size", 34)
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(color_name, Color.BLACK)
	var normal := _button_style(Color(0.86, 0.86, 0.86))
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", _button_style(Color(0.95, 0.95, 0.95)))
	button.add_theme_stylebox_override("pressed", _button_style(Color(0.68, 0.68, 0.68)))
	button.add_theme_stylebox_override("focus", normal)
	button.pressed.connect(callback)
	return button


func _button_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.corner_radius_top_left = 14
	style.corner_radius_top_right = 14
	style.corner_radius_bottom_right = 14
	style.corner_radius_bottom_left = 14
	return style


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.13, 0.14, 0.17)
	style.corner_radius_top_left = 22
	style.corner_radius_top_right = 22
	style.corner_radius_bottom_right = 22
	style.corner_radius_bottom_left = 22
	style.content_margin_left = 36
	style.content_margin_right = 36
	style.content_margin_top = 28
	style.content_margin_bottom = 28
	return style


func _fill_cars(option: OptionButton) -> void:
	option.clear()
	var pick := 0
	var wanted := str(Global.selected_car)
	for car_name in CARS:
		if car_name != "lada" and not Global.owns(car_name):
			continue
		option.add_item(car_name)
		if car_name == wanted:
			pick = option.item_count - 1
	if option.item_count == 0:
		option.add_item("lada")
	option.select(pick)


func _show_only(panel: VBoxContainer) -> void:
	for box in [_home, _host_setup, _host_lobby, _join_setup, _client_lobby]:
		if box:
			box.visible = box == panel


func _show_host_setup() -> void:
	_show_only(_host_setup)


func _show_join_setup() -> void:
	_show_only(_join_setup)


func _back_home() -> void:
	Network.close_session()
	_show_only(_home)


func _port_from(edit: LineEdit) -> int:
	var value := int(edit.text.strip_edges())
	if value < 1 or value > 65535:
		return Network.DEFAULT_PORT
	return value


func _apply_host_profile() -> void:
	Network.nickname = _name_edit.text
	Network.local_car = _car_option.get_item_text(_car_option.selected)
	Global.selected_car = Network.local_car


func _apply_join_profile() -> void:
	var join_name := _join_setup.get_meta("name") as LineEdit
	var join_car := _join_setup.get_meta("car") as OptionButton
	Network.nickname = join_name.text
	Network.local_car = join_car.get_item_text(join_car.selected)
	Global.selected_car = Network.local_car


func _on_host() -> void:
	_apply_host_profile()
	if not Network.host(_port_from(_port_edit)):
		return
	var addresses := Network.lan_addresses()
	if addresses.is_empty():
		_ips.text = "локальный IP не найден\nпорт %d" % Network.listen_port
	else:
		_ips.text = "IP для друга:\n%s\nэтот же компьютер: 127.0.0.1\nпорт %d" % ["\n".join(addresses), Network.listen_port]
	_show_only(_host_lobby)
	_refresh_players()


func _on_join() -> void:
	var address := _ip_edit.text.strip_edges()
	if address.is_empty():
		_set_status("впиши IP хоста")
		return
	_apply_join_profile()
	var join_port := _join_setup.get_meta("port") as LineEdit
	if Network.join(address, _port_from(join_port)):
		_show_only(_client_lobby)
		_refresh_players()


func _on_start() -> void:
	Network.request_start()


func _on_cancel() -> void:
	Network.close_session()
	_show_only(_home)


func _leave_to_main() -> void:
	Network.close_session()
	get_tree().change_scene_to_file(MAIN_MENU)


func _set_status(text: String) -> void:
	if _status:
		_status.text = text
	var failed := text.begins_with("не удалось") or text.begins_with("хост") or text.begins_with("гонка уже")
	if failed and _client_lobby and _client_lobby.visible:
		_show_only(_join_setup)


func _make_roster() -> Label:
	var label := _label("", 26)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rosters.append(label)
	return label


func _refresh_players() -> void:
	var lines: PackedStringArray = []
	var keys: Array = Network.players.keys()
	keys.sort_custom(func(a: Variant, b: Variant) -> bool: return int(str(a)) < int(str(b)))
	
	var me: int = multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 0
	
	for key in keys:
		var info: Dictionary = Network.players[key]
		var suffix := ""
		if me != 0 and int(str(key)) == me:
			suffix = " · ты"
		elif int(str(key)) == 1:
			suffix = " · хост"
		lines.append("%s  [%s]%s" % [str(info.get("name", "игрок")), str(info.get("car", "lada")), suffix])
	var text := "\n".join(lines) if not lines.is_empty() else "пока пусто"
	for roster in _rosters:
		roster.text = text
