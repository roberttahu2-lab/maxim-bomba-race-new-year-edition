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

var _net_tick := 0
var _has_net_state := false
var _net_transform := Transform3D.IDENTITY
var _net_velocity := Vector3.ZERO
var _net_steering := 0.0

func _ready() -> void:
	add_to_group("player_car")
	if engine_sound:
		engine_sound.play()
	if not Network.is_race:
		return
	var local := _controls_locally()
	if local:
		add_to_group("local_player_car")
	else:
		freeze = true
		var hud := get_node_or_null("ui")
		if hud:
			hud.remove_from_group("gui")
			hud.set_process(false)
			hud.hide()
			hud.queue_free()
		if engine_sound:
			engine_sound.volume_db = -14.0
	var cam := get_node_or_null("Camera3D") as Camera3D
	if cam:
		cam.current = local
		cam.set_process(local)
	_add_nameplate()
		

func _input(_event: InputEvent) -> void:
	pass

func _physics_process(delta: float) -> void:
	if Network.is_race and not _controls_locally():
		_apply_remote_state(delta)
		return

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

	if Network.is_race:
		_net_tick += 1
		if _net_tick % 2 == 0:
			net_state.rpc(global_transform, linear_velocity, steering)
		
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


func _controls_locally() -> bool:
	var peer := multiplayer.multiplayer_peer
	if peer == null:
		return true
	if peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return true
	return is_multiplayer_authority()


func _add_nameplate() -> void:
	var info: Dictionary = Network.players.get(str(get_multiplayer_authority()), {})
	var label := Label3D.new()
	label.text = str(info.get("name", "игрок"))
	label.position = Vector3(0, 2.6, 0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 64
	label.pixel_size = 0.006
	label.outline_size = 12
	label.modulate = Color(1, 0.95, 0.8)
	label.outline_modulate = Color(0, 0, 0)
	add_child(label)


@rpc("any_peer", "unreliable_ordered")
func net_state(xf: Transform3D, lin_vel: Vector3, steer: float) -> void:
	if multiplayer.get_remote_sender_id() != get_multiplayer_authority():
		return
	_net_transform = xf
	_net_velocity = lin_vel
	_net_steering = steer
	_has_net_state = true


func _apply_remote_state(delta: float) -> void:
	if not _has_net_state:
		return
	var weight := clampf(delta * 14.0, 0.0, 1.0)
	if global_position.distance_to(_net_transform.origin) > 20.0:
		global_transform = _net_transform
	else:
		global_position = global_position.lerp(_net_transform.origin, weight)
		var from_q := global_basis.get_rotation_quaternion()
		var to_q := _net_transform.basis.get_rotation_quaternion()
		global_basis = Basis(from_q.slerp(to_q, weight))
	steering = lerpf(steering, _net_steering, weight)
	vehicle_linear_velocity = _net_velocity.length()
	handle_engine_rev_sound(delta)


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
		
	if Network.is_race:
		return
	# 3. Замедляем время для эпичности
	Engine.time_scale = 0.35
	await get_tree().create_timer(0.35, true, false, true).timeout
	Engine.time_scale = 1.0
