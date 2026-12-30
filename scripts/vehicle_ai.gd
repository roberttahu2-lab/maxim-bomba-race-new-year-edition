extends VehicleBody3D

# === Input ===
var throttle: float = 0.0
var steering_input: float = 0.0
var handbrake: bool = false

# === AI Settings ===
@export_group("AI Settings")
@export var reach_distance: float = 7.0
@export var look_ahead_turn_threshold: float = 0.45
@export var max_turn_speed: float = 22.0          # Скорость, выше которой начинаем сбрасывать газ
@export var sharp_turn_threshold: float = 0.85    # Острый угол для ручника

# === Stability ===
@export_group("Stability Control")
@export var roll_influence: float = 0.5
@export var anti_roll_force: float = 20.0
@export var downforce_factor: float = 50.0

# === Speed ===
@export_group("Speed")
@export var max_speed: float = 45.0
@export var acceleration: float = 115.0
var vehicle_speed: float = 0.0

# === Steering & Braking ===
@export_group("Steering & Braking")
@export var steering_speed: float = 2.2
@export var max_steering_angle: float = 0.65
@export var handbrake_force: float = 5.0

# === Wheels ===
@export_group("Wheels")
@export var front_left_wheel: VehicleWheel3D
@export var front_right_wheel: VehicleWheel3D
@export var rear_left_wheel: VehicleWheel3D
@export var rear_right_wheel: VehicleWheel3D

@export_group("Suspension")
@export var wheel_friction: float = 10.5
@export var suspension_stiffness: float = 80.0

# === Explosion ===
@export_group("Explosion")
const EXPLOSION_SCENE = preload("res://assets/explosion/explosion.tscn")
var is_exploded: bool = false

# === Navigation ===
@onready var nav_agent: NavigationAgent3D = $NavigationAgent3D
var waypoints: Array[Vector3] = []
var current_index: int = 0

# === Anti-stuck ===
var stuck_timer: float = 0.0
var reverse_timer: float = 0.0
var reverse_steer_input: float = 0.0

# === Sensors ===
var ray_left: RayCast3D
var ray_right: RayCast3D
var ray_center: RayCast3D


func _ready() -> void:
	_setup_sensors()
	await get_tree().process_frame
	_collect_waypoints()


func _setup_sensors() -> void:
	# Машина едет вперёд по +Z
	ray_center = _create_ray(Vector3(0, 0.5, 1.5), Vector3(0, 0, 8.0))
	ray_left   = _create_ray(Vector3(0.7, 0.5, 1.5), Vector3(3.8, 0, 7.0))
	ray_right  = _create_ray(Vector3(-0.7, 0.5, 1.5), Vector3(-3.8, 0, 7.0))


func _create_ray(pos: Vector3, target: Vector3) -> RayCast3D:
	var ray := RayCast3D.new()
	ray.position = pos
	ray.target_position = target
	ray.enabled = true
	ray.add_exception(self)
	ray.collision_mask = 1  # Можно настроить под свои слои
	add_child(ray)
	return ray


func _collect_waypoints() -> void:
	waypoints.clear()
	var checkpoints_node = get_tree().current_scene.find_child("checkpoints", true, false)
	if not checkpoints_node:
		push_warning("Checkpoints node not found!")
		return

	var final_cp = checkpoints_node.get_node_or_null("final_checkpoint")

	for child in checkpoints_node.get_children():
		if child is Area3D and child != final_cp:
			waypoints.append(child.global_position)

	if final_cp:
		waypoints.append(final_cp.global_position)

	if waypoints.size() > 0:
		nav_agent.target_position = waypoints[0]
		print("AI: Loaded ", waypoints.size(), " waypoints")


func _physics_process(delta: float) -> void:
	if is_exploded:
		engine_force = 0.0
		steering = 0.0
		brake = 10.0
		return

	handle_ai_control(delta)
	handle_engine()
	handle_anti_roll()
	handle_brake()
	handle_wheel_properties()


func handle_wheel_properties() -> void:
	for wheel in [front_left_wheel, front_right_wheel, rear_left_wheel, rear_right_wheel]:
		if wheel:
			wheel.wheel_friction_slip = wheel_friction
			wheel.suspension_stiffness = suspension_stiffness
			wheel.wheel_roll_influence = roll_influence


func handle_ai_control(delta: float) -> void:
	# Финиш или нет точек
	if waypoints.is_empty() or current_index >= waypoints.size():
		throttle = 0.0
		steering_input = 0.0
		handbrake = true
		steering = move_toward(steering, 0.0, delta * steering_speed)
		return

	# === 1. Режим заднего хода при застревании ===
	if reverse_timer > 0.0:
		reverse_timer -= delta
		throttle = -0.9
		handbrake = false
		steering = move_toward(steering, -reverse_steer_input * max_steering_angle, delta * steering_speed)
		return

	# Обнаружение застревания
	if vehicle_speed < 1.5:
		stuck_timer += delta
		if stuck_timer > 1.6:
			stuck_timer = 0.0
			reverse_timer = 1.5

			# Выбираем направление отката в противоположную сторону от препятствия
			if ray_left.is_colliding() and not ray_right.is_colliding():
				reverse_steer_input = -1.0
			elif ray_right.is_colliding() and not ray_left.is_colliding():
				reverse_steer_input = 1.0
			else:
				reverse_steer_input = [-1.0, 1.0].pick_random()
			return
	else:
		stuck_timer = 0.0

	# === 2. Проверка достижения чекпоинта ===
	var target_pos: Vector3 = waypoints[current_index]
	if global_position.distance_to(target_pos) <= reach_distance:
		current_index += 1
		if current_index < waypoints.size():
			nav_agent.target_position = waypoints[current_index]
		return

	# === 3. Расчёт угла поворота ===
	var next_pos: Vector3 = nav_agent.get_next_path_position()
	var local_target: Vector3 = to_local(next_pos)

	# atan2(x, z) — положительный угол = цель слева
	var target_angle: float = atan2(local_target.x, local_target.z)
	var desired_input: float = clamp(-target_angle / max_steering_angle, -1.0, 1.0)

	# === 4. Объезд препятствий ===
	var avoid_force: float = 0.0

	if ray_left.is_colliding():
		var dist = ray_left.get_collision_point().distance_to(ray_left.global_position)
		avoid_force += remap(dist, 0.0, 8.0, 1.2, 0.3)  # Чем ближе — тем сильнее

	if ray_right.is_colliding():
		var dist = ray_right.get_collision_point().distance_to(ray_right.global_position)
		avoid_force -= remap(dist, 0.0, 8.0, 1.2, 0.3)

	# Центральный луч — экстренный манёвр
	if ray_center.is_colliding() and abs(desired_input) < 0.25:
		desired_input = 1.0 if randf() > 0.5 else -1.0

	desired_input = clamp(desired_input + avoid_force, -1.0, 1.0)
	steering_input = desired_input

	# Плавное применение руля
	steering = move_toward(steering, -steering_input * max_steering_angle, delta * steering_speed)

	# === 5. Управление газом и тормозом ===
	var turn_sharpness: float = abs(target_angle)

	if turn_sharpness > sharp_turn_threshold and vehicle_speed > 14.0:
		# Острый поворот — ручник + сброс газа
		throttle = 0.0
		handbrake = true
	elif turn_sharpness > look_ahead_turn_threshold and vehicle_speed > max_turn_speed:
		# Средний поворот — притормаживаем
		throttle = 0.25
		handbrake = false
	else:
		# Прямая / лёгкий поворот
		throttle = 1.0
		handbrake = false


func handle_engine() -> void:
	vehicle_speed = linear_velocity.length()
	var speed_factor := 1.0 - minf(vehicle_speed / max_speed, 1.0)
	engine_force = throttle * acceleration * speed_factor


func handle_anti_roll() -> void:
	# Анти-крен
	var anti_roll_torque := -global_transform.basis.z * global_rotation.z * anti_roll_force * max_speed
	apply_torque(anti_roll_torque)

	# Прижимная сила
	var downforce := -global_transform.basis.y * vehicle_speed * downforce_factor
	apply_central_force(downforce)


func handle_brake() -> void:
	if handbrake:
		if rear_left_wheel:  rear_left_wheel.brake = handbrake_force
		if rear_right_wheel: rear_right_wheel.brake = handbrake_force
		if front_left_wheel: front_left_wheel.brake = 0.0
		if front_right_wheel: front_right_wheel.brake = 0.0
		engine_force = 0.0
	else:
		for wheel in [front_left_wheel, front_right_wheel, rear_left_wheel, rear_right_wheel]:
			if wheel:
				wheel.brake = 0.0


func explode() -> void:
	if is_exploded:
		return
	is_exploded = true

	var boom = EXPLOSION_SCENE.instantiate()
	get_parent().add_child(boom)
	boom.global_position = global_position

	apply_central_impulse(Vector3(0, 220, 0))
	apply_torque_impulse(Vector3(
		randf_range(-120, 120),
		60,
		randf_range(-120, 120)
	))
