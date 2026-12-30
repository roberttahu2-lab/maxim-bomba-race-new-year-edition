extends Camera3D

@export_group("Target")
@export var target: VehicleBody3D

@export_group("Base Position")
@export var distance: float = 8.0
@export var height: float = 3.0

@export_group("Follow")
@export var position_smooth: float = 7.0
@export var rotation_smooth: float = 8.0
@export var yaw_follow_speed: float = 6.0

@export_group("Look Ahead")
@export var look_height: float = 1.2
@export var look_ahead: float = 7.0

@export_group("Speed FOV")
@export var min_fov: float = 70.0
@export var max_fov: float = 82.0
@export var max_speed_for_fov: float = 50.0

@export_group("Drift Camera")
@export var drift_start_speed: float = 2.0
@export var drift_full_speed: float = 10.0
@export var max_drift_offset: float = 2.5
@export var drift_smooth: float = 5.0

@export_group("Corner Camera")
@export var steering_side_offset: float = 0.8
@export var max_steering_offset: float = 0.8

@export_group("Camera Roll")
@export var camera_roll: float = 7.0
@export var drift_roll: float = 4.0
@export var roll_smooth: float = 7.0

var current_yaw: float = 0.0
var current_roll: float = 0.0
var current_drift_offset: float = 0.0


func _ready() -> void:
	if target == null:
		target = get_parent() as VehicleBody3D

	if target:
		var forward := target.global_transform.basis.z
		forward.y = 0.0

		if forward.length_squared() > 0.001:
			forward = forward.normalized()
			current_yaw = atan2(forward.x, forward.z)

	fov = min_fov


func _process(delta: float) -> void:
	if target == null:
		return

	update_camera(delta)


func update_camera(delta: float) -> void:

	# =========================================================
	# НАПРАВЛЕНИЕ МАШИНЫ
	# =========================================================

	var car_forward := target.global_transform.basis.z
	car_forward.y = 0.0

	if car_forward.length_squared() < 0.001:
		return

	car_forward = car_forward.normalized()

	var car_right := target.global_transform.basis.x
	car_right.y = 0.0

	if car_right.length_squared() < 0.001:
		return

	car_right = car_right.normalized()


	# =========================================================
	# ПОВОРОТ КАМЕРЫ
	# =========================================================

	var target_yaw := atan2(car_forward.x, car_forward.z)

	current_yaw = lerp_angle(
		current_yaw,
		target_yaw,
		1.0 - exp(-yaw_follow_speed * delta)
	)

	var smooth_forward := Vector3(
		sin(current_yaw),
		0.0,
		cos(current_yaw)
	).normalized()

	var smooth_right := Vector3.UP.cross(smooth_forward).normalized()


	# =========================================================
	# СКОРОСТЬ
	# =========================================================

	var speed := target.linear_velocity.length()

	var speed_ratio := clampf(
		speed / max_speed_for_fov,
		0.0,
		1.0
	)


	# =========================================================
	# ОПРЕДЕЛЯЕМ ДРИФТ
	# =========================================================
	# Берём реальную скорость машины и смотрим,
	# насколько сильно она движется вбок.

	var lateral_speed := target.linear_velocity.dot(car_right)

	var abs_lateral_speed := absf(lateral_speed)

	var drift_amount := remap(
		abs_lateral_speed,
		drift_start_speed,
		drift_full_speed,
		0.0,
		1.0
	)

	drift_amount = clampf(drift_amount, 0.0, 1.0)


	# =========================================================
	# БОКОВОЙ УХОД КАМЕРЫ ПРИ ДРИФТЕ
	# =========================================================
	#
	# Машина скользит вправо -> камера уходит вправо.
	# Машина скользит влево -> камера уходит влево.

	var target_drift_offset := 0.0

	if abs_lateral_speed > drift_start_speed:
		target_drift_offset = signf(lateral_speed) * max_drift_offset * drift_amount

	current_drift_offset = lerpf(
		current_drift_offset,
		target_drift_offset,
		1.0 - exp(-drift_smooth * delta)
	)


	# =========================================================
	# НЕБОЛЬШОЙ СДВИГ ПРИ РУЛЕНИИ
	# =========================================================

	var steering_offset := target.steering * steering_side_offset

	steering_offset = clampf(
		steering_offset,
		-max_steering_offset,
		max_steering_offset
	)


	# =========================================================
	# ИТОГОВЫЙ БОКОВОЙ СДВИГ
	# =========================================================

	var side_offset := current_drift_offset + steering_offset


	# =========================================================
	# ПОЗИЦИЯ КАМЕРЫ
	# =========================================================

	var desired_position := (
		target.global_position
		- smooth_forward * distance
		+ Vector3.UP * height
		+ smooth_right * side_offset
	)


	global_position = global_position.lerp(
		desired_position,
		1.0 - exp(-position_smooth * delta)
	)


	# =========================================================
	# LOOK AHEAD
	# =========================================================
	#
	# На скорости камера смотрит сильнее вперёд.

	var dynamic_look_ahead := lerpf(
		look_ahead * 0.65,
		look_ahead,
		speed_ratio
	)


	var look_target := (
		target.global_position
		+ Vector3.UP * look_height
		+ smooth_forward * dynamic_look_ahead
	)


	# =========================================================
	# ПОВОРОТ КАМЕРЫ
	# =========================================================

	var direction := (
		look_target - global_position
	).normalized()

	var target_rotation := Transform3D.IDENTITY.looking_at(
		direction,
		Vector3.UP
	).basis.get_euler()

	var current_rotation := global_rotation


	current_rotation.x = lerp_angle(
		current_rotation.x,
		target_rotation.x,
		1.0 - exp(-rotation_smooth * delta)
	)

	current_rotation.y = lerp_angle(
		current_rotation.y,
		target_rotation.y,
		1.0 - exp(-rotation_smooth * delta)
	)


	# =========================================================
	# НАКЛОН В ПОВОРОТЕ
	# =========================================================

	var steering_roll := -target.steering * camera_roll

	# Дополнительный наклон во время дрифта
	var drift_roll_value := -signf(lateral_speed) * drift_roll * drift_amount

	var target_roll := steering_roll + drift_roll_value

	current_roll = lerpf(
		current_roll,
		target_roll,
		1.0 - exp(-roll_smooth * delta)
	)

	current_rotation.z = deg_to_rad(current_roll)

	global_rotation = current_rotation


	# =========================================================
	# DYNAMIC FOV
	# =========================================================

	var target_fov := lerpf(
		min_fov,
		max_fov,
		speed_ratio
	)

	# Во время дрифта немного расширяем обзор
	target_fov += 4.0 * drift_amount

	fov = lerpf(
		fov,
		target_fov,
		1.0 - exp(-6.0 * delta)
	)
