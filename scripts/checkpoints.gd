extends Node3D

@export var total_labs: int = 10

var labs: int = 0
var final_unlocked := false

@onready var final_checkpoint: Area3D = $final_checkpoint
@onready var audio_stream_player: AudioStreamPlayer = get_node_or_null("AudioStreamPlayer")

func _ready() -> void:
	final_checkpoint.hide()
	final_checkpoint.set_deferred("monitoring", false)
	
	# Сразу выставляем в интерфейсе 0 / 10 при старте карты
	_update_ui()
	
	if final_checkpoint.has_signal("finished"):
		final_checkpoint.finished.connect(_on_final_checkpoint_finished)
	
	if audio_stream_player:
		audio_stream_player.stream = load("res://music/zvuk-udara-po-metalu.mp3")
	
	for child in get_children():
		if child != final_checkpoint and child.has_signal("collected"):
			child.collected.connect(_on_checkpoint_collected)

func _on_checkpoint_collected() -> void:
	if audio_stream_player:
		audio_stream_player.play()
		
	labs += 1
	_update_ui() # Обновляем счетчик на экране
	
	if labs >= total_labs:
		final_unlocked = true
		final_checkpoint.show()
		final_checkpoint.set_deferred("monitoring", true)

func _update_ui() -> void:
	var gui = get_tree().get_first_node_in_group("gui")
	if gui and gui.has_method("update_checkpoints"):
		gui.update_checkpoints(labs, total_labs)

func _on_final_checkpoint_finished() -> void:
	
	final_checkpoint.set_deferred("monitoring", false)
	#ShopManager.add_money(DifficultyManager.get_reward())
	var gui = get_tree().get_first_node_in_group("gui")
	if gui:
		gui.is_race_finished = true # Останавливаем таймер, чтобы не взорваться после победы!
		gui.mango.hide() # Прячем бомбу-манго
		gui.win_panel.show()
