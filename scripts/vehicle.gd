extends VehicleBody3D

var throttle = 0.0
var steering_input = 0.0

@export_group("audio")
@export var engine_sound: AudioStreamPlayer3D
var engine_rev: float = 0.0

@export_group("stability control")
@export var roll_influence: float = 0.5
var anti_roll_torque: Vector3
var downforce: Vector3
@export var anti_roll_force: float = 20.0
@export var downface_factor: float = 50.0

@export_group("speed")
@export var max_speed: float = 50
@export var acceleration: float = 120
var vehicle_linear_velocity: float = 0.0

@export_group("stering & bracke")
@export var sterling_speed = 1.5
@export var max_sterling_angle = 0.65
@export var handbracke_force = 5.0
var handbracke: bool = false

@export_group("wheel")
@export var front_left_wheel: VehicleWheel3D
@export var front_right_wheel: VehicleWheel3D
@export var rear_left_wheel: VehicleWheel3D
@export var rear_right_wheel: VehicleWheel3D

@export_group("suspention setings")
@export var wheel_friction: float = 10.5
@export var suspension_stiff_value: float = 80.0

@export_group("explosion")
const EXPLOSION_SCENE = preload("res://assets/explosion/explosion.tscn") # Проверь точный путь в FileSystem!
var is_exploded: bool = false

func _ready() -> void:
	add_to_group("player_car")
	if engine_sound:
		engine_sound.play()
		

func _input(_event: InputEvent) -> void:
	pass

func _physics_process(delta: float) -> void:
	handle_vehicle_control(delta)
	handle_engine_velocity()
	handle_anti_roll()
	handle_brake()
	handle_engine_rev_sound(delta)
	handle_wheel_properties()
	
	if is_exploded:
		engine_force = 0.0
		steering = 0.0
		brake = 10.0 # Зажимаем тормоза, чтобы колеса не крутились
		return
		
func handle_wheel_properties() -> void:
	for wheel in [front_left_wheel, front_right_wheel, rear_left_wheel, rear_right_wheel]:
		if wheel:
			wheel.wheel_friction_slip = wheel_friction
			wheel.suspension_stiffness = suspension_stiff_value
			wheel.wheel_roll_influence = roll_influence

func handle_vehicle_control(delta: float) -> void:
	throttle = Input.get_action_strength("accelerate") - Input.get_action_strength("brake")
	steering_input = Input.get_action_strength("right") - Input.get_action_strength("left")
	handbracke = Input.is_action_pressed("handbracke")
	steering = move_toward(steering, -steering_input * max_sterling_angle, delta * sterling_speed)

func handle_engine_velocity() -> void:
	vehicle_linear_velocity = linear_velocity.length()
	var speed_factor = 1.0 - minf(vehicle_linear_velocity / max_speed, 1.0)
	engine_force = throttle * acceleration * speed_factor

func handle_anti_roll() -> void:
	anti_roll_torque = -global_transform.basis.z * global_rotation.z * anti_roll_force * max_speed
	apply_torque(anti_roll_torque)
	downforce = -global_transform.basis.y * vehicle_linear_velocity * downface_factor
	apply_central_force(downforce)

func handle_brake() -> void:
	if handbracke:
		rear_left_wheel.brake = handbracke_force
		rear_right_wheel.brake = handbracke_force
		front_left_wheel.brake = 0.0
		front_right_wheel.brake = 0.0
		engine_force = 0.0
	else:
		for wheel in [front_left_wheel, front_right_wheel, rear_left_wheel, rear_right_wheel]:
			if wheel:
				wheel.brake = 0.0

func handle_engine_rev_sound(delta: float) -> void:

	const IDLE_REV: float = 0.9
	const MAX_REV: float = 1.5
	const REV_UP: float = 3.0
	const REV_DOWN: float = 5.0

	var speed_ratio = minf(vehicle_linear_velocity / max_speed, 1.0)
	var target_rev = IDLE_REV + (MAX_REV - IDLE_REV) * maxf(absf(throttle), speed_ratio)

	engine_rev = move_toward(engine_rev, target_rev, (REV_UP if engine_rev < target_rev else REV_DOWN) * delta)
	#engine_sound.pitch_scale = engine_rev


func explode() -> void:
	if is_exploded:
		return
	is_exploded = true
	
	# 1. Спавним эпичный взрыв на месте машины
	var boom = EXPLOSION_SCENE.instantiate()
	get_parent().add_child(boom)
	boom.global_position = global_position
	
	# 2. Подбрасываем кузов в воздух
	if self is RigidBody3D:
		apply_central_impulse(Vector3(0, 800, 0))
		apply_torque_impulse(Vector3(randf_range(-500, 500), 200, randf_range(-500, 500)))
		
	# 3. Замедляем время для эпичности
	Engine.time_scale = 0.35
	await get_tree().create_timer(0.35, true, false, true).timeout
	Engine.time_scale = 1.0
