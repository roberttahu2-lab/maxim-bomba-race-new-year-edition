extends Button
class_name AnimatedButton

const REST_SCALE := Vector2.ONE
const HOVER_SCALE := Vector2(1.1, 1.1)
const SQUASH_SCALE := Vector2(1.15, 0.9)

const HOVER_TIME := 0.2
const SQUASH_TIME := 0.1

var _tween: Tween = null

@export_file("*.tscn") var scene: String
@export var is_quit_button: bool = false
@export var button_hover: AudioStreamPlayer

func _ready() -> void:
	_update_pivot()
	resized.connect(_update_pivot)
	
	# Mouse support
	mouse_entered.connect(_on_hover)
	mouse_exited.connect(_on_exit)
	
	# Controller / Keyboard support
	focus_entered.connect(_on_hover)
	focus_exited.connect(_on_exit)
	
	# Click events
	button_down.connect(_on_button_down)
	if not scene.is_empty():
		pressed.connect(_on_pressed)

func _update_pivot() -> void:
	pivot_offset = size / 2.0

func _restart_tween() -> Tween:
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	return _tween

func _on_hover() -> void:
	_restart_tween().tween_property(self, "scale", HOVER_SCALE, HOVER_TIME)\
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	#button_hover.play()

func _on_exit() -> void:
	_restart_tween().tween_property(self, "scale", REST_SCALE, HOVER_TIME)\
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)

func _on_button_down() -> void:
	var tween: Tween = _restart_tween()
	tween.tween_property(self, "scale", SQUASH_SCALE, SQUASH_TIME)\
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(self, "scale", HOVER_SCALE, HOVER_TIME)\
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

func _on_pressed() -> void:
	if not is_inside_tree():
		return
	if is_quit_button:
		if has_node("/root/Network"):
			Network.close_session()
		get_tree().quit()
	elif not scene.is_empty():
		if has_node("/root/Network") and Network.is_race:
			Network.close_session()
		get_tree().change_scene_to_file(scene)
