extends Camera3D

@export var max_tilt_angle : float = 5.0
@export var smooth_speed : float = 4.0

var target_rotation : Vector3

func _ready():
	target_rotation = rotation

func _process(delta):
	var viewport_size = get_viewport().size
	var mouse_pos = get_viewport().get_mouse_position()
	
	var center_offset_x = (mouse_pos.x / viewport_size.x) * 2.0 - 1.0
	var center_offset_y = (mouse_pos.y / viewport_size.y) * 2.0 - 1.0
	
	var target_x = target_rotation.x - (center_offset_y * deg_to_rad(max_tilt_angle))
	var target_y = target_rotation.y - (center_offset_x * deg_to_rad(max_tilt_angle))
	
	rotation.x = lerp_angle(rotation.x, target_x, smooth_speed * delta)
	rotation.y = lerp_angle(rotation.y, target_y, smooth_speed * delta)
