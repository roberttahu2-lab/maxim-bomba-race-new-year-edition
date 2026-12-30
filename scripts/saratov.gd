extends Node3D
## Бесконечная процедурная дорога (Path3D + CSGPolygon3D) с пропсами по обочинам.

@export_group("Nodes")
@export var path_node_path: NodePath
@export var csg_polygon_path: NodePath
@export var props_parent_path: NodePath
## CSGPolygon3D земли (Floor): высота поверхности и ширина берутся из его полигона.
@export var floor_polygon_path: NodePath

@export_group("Road Generation")
@export var segment_length: float = 50.0
## Максимальный поворот за один сегмент (градусы).
@export_range(0.0, 45.0, 0.5) var max_turn_angle: float = 17.0
## 0 = резкие повороты, 1 = очень плавные (дорога «помнит» предыдущий поворот).
@export_range(0.0, 0.95, 0.05) var turn_smoothing: float = 0.5
## Насколько дорога может отклониться от начального курса (защита от петель и разворотов).
@export_range(10.0, 180.0, 1.0) var max_heading_deviation: float = 75.0
@export var desired_ahead_distance: float = 520.0
## Сколько сегментов добавляется за один раз (меньше пересборок CSG).
@export_range(1, 12) var segments_per_batch: int = 4
## Сколько сегментов создать на старте, если в кривой меньше 2 точек.
@export_range(2, 40) var initial_segments: int = 12
@export var max_curve_points: int = 42
## Сколько точек за игроком оставлять при обрезке старой дороги.
@export_range(2, 30) var keep_points_behind: int = 8
@export_range(0.05, 0.5, 0.01) var curve_in_out_ratio: float = 0.30
## Шаг запекания кривой. Маленький шаг (по умолчанию 0.2) очень дорог при каждом изменении.
@export var curve_bake_interval: float = 2.0
## Шаг CSG-полигона по пути (0 = не трогать значение из инспектора).
@export var csg_path_interval: float = 2.5
@export var force_csg_update_shape: bool = true

@export_group("Props")
@export var prop_scenes: Array[PackedScene] = []
@export var props_per_segment: int = 14
@export var road_half_width: float = 6.5
@export var side_margin_min: float = 2.8
@export var side_margin_max: float = 70.0
## >1 = гуще у дороги и реже вдали, 1 = равномерно.
@export_range(1.0, 4.0, 0.1) var density_falloff: float = 1.6
## Запасное значение, если Floor не назначен: высота земли относительно оси дороги.
@export var floor_surface_y: float = 1.0
## Сколько сегментов засаживать пропсами за кадр (чтобы не было подвисаний).
@export_range(1, 6) var prop_segments_per_frame: int = 1
@export var prop_scale_min: float = 0.85
@export var prop_scale_max: float = 1.2
@export var prop_y_offset: float = 0.0
@export var randomize_prop_rotation: bool = true
@export var prop_keep_ahead_distance: float = 580.0
@export var prop_cleanup_behind_distance: float = 240.0

@export_group("Performance")
## Минимальный интервал между добавлениями дороги (мс).
@export var rebuild_interval_msec: int = 500
@export var cleanup_interval_msec: int = 380
@export var max_props_pool_size: int = 400

var path_node: Path3D
var csg_polygon: CSGPolygon3D
var props_parent: Node3D
var floor_polygon: CSGPolygon3D
var _surface_y: float = 1.0
var _side_margin_max_eff: float = 70.0
var player: Node3D

var _yaw: float = 0.0
var _base_yaw: float = 0.0
var _turn_rate: float = 0.0
var _last_pos: Vector3 = Vector3.ZERO
var _last_forward: Vector3 = Vector3.BACK

var _last_extend_msec: int = 0
var _last_cleanup_msec: int = 0
var _last_player_search_msec: int = 0
var _next_prop_segment: int = 0

var _active_props: Array[Node3D] = []
var _prop_pool: Dictionary = {}  # PackedScene -> Array[Node3D]
var _pool_count: int = 0


func _ready() -> void:
	path_node = get_node_or_null(path_node_path) as Path3D
	csg_polygon = get_node_or_null(csg_polygon_path) as CSGPolygon3D
	props_parent = get_node_or_null(props_parent_path) as Node3D
	floor_polygon = get_node_or_null(floor_polygon_path) as CSGPolygon3D

	if props_parent == null:
		props_parent = Node3D.new()
		props_parent.name = "RoadProps"
		add_child(props_parent)

	if path_node == null or path_node.curve == null:
		push_error("Path3D или Curve3D не назначены!")
		set_process(false)
		return

	var curve := path_node.curve
	curve.bake_interval = maxf(curve_bake_interval, 0.1)

	if curve.point_count == 0:
		curve.add_point(Vector3.ZERO)

	_last_pos = curve.get_point_position(curve.point_count - 1)

	if curve.point_count >= 2:
		var dir := _last_pos - curve.get_point_position(curve.point_count - 2)
		dir.y = 0.0
		if dir.length_squared() > 0.0001:
			_yaw = atan2(dir.x, dir.z)
	_base_yaw = _yaw
	_last_forward = Vector3(sin(_yaw), 0.0, cos(_yaw))

	if csg_polygon:
		csg_polygon.use_collision = true
		if csg_path_interval > 0.0:
			csg_polygon.path_interval = csg_path_interval
		if csg_polygon.mode != CSGPolygon3D.MODE_PATH:
			push_warning("CSGPolygon3D не в режиме Path — дорога не будет следовать за кривой.")
		elif csg_polygon.get_node_or_null(csg_polygon.path_node) != path_node:
			push_warning("CSGPolygon3D.path_node указывает не на Path3D этого генератора.")

	# Высота поверхности и ширина земли берутся из полигона Floor
	_surface_y = floor_surface_y
	_side_margin_max_eff = side_margin_max
	if floor_polygon:
		if csg_path_interval > 0.0:
			floor_polygon.path_interval = csg_path_interval
		var top := -INF
		var half := 0.0
		for pt in floor_polygon.polygon:
			top = maxf(top, pt.y)
			half = maxf(half, absf(pt.x))
		if top > -INF:
			_surface_y = top
			_side_margin_max_eff = minf(side_margin_max, half - road_half_width - 3.0)
	else:
		push_warning("floor_polygon_path не назначен — пропсы ставятся на высоту floor_surface_y.")

	# Стартовая дорога, если кривая пустая
	if curve.point_count < 2:
		for i in initial_segments:
			_append_segment(curve)
	_spawn_pending_props(curve, 100000)


func _exit_tree() -> void:
	# Пропсы в пуле не находятся в дереве сцены — освобождаем вручную, чтобы не было утечек.
	for pool: Array in _prop_pool.values():
		for p in pool:
			if is_instance_valid(p):
				p.free()
	_prop_pool.clear()
	_pool_count = 0


func _process(_delta: float) -> void:
	if path_node == null or path_node.curve == null:
		return

	var now := Time.get_ticks_msec()

	if not is_instance_valid(player):
		if now - _last_player_search_msec < 500:
			return
		_last_player_search_msec = now
		player = get_tree().get_first_node_in_group("player_car") as Node3D
		if not is_instance_valid(player):
			return

	var curve := path_node.curve
	if curve.point_count < 2:
		return

	# 1. Достраиваем дорогу вперёд (пачками, чтобы CSG пересобирался редко)
	var ahead_sq := desired_ahead_distance * desired_ahead_distance
	var dist_sq := _dist_sq_to_end(curve)
	if dist_sq < ahead_sq:
		var urgent := dist_sq < ahead_sq * 0.25
		if urgent or now - _last_extend_msec >= rebuild_interval_msec:
			_last_extend_msec = now
			_extend_road(curve)

	# 2. Пропсы на новых сегментах (по несколько сегментов за кадр)
	_spawn_pending_props(path_node.curve, prop_segments_per_frame)

	# 3. Очистка пропсов
	if now - _last_cleanup_msec >= cleanup_interval_msec:
		_last_cleanup_msec = now
		_cleanup_far_props(path_node.curve)


# ---------------------------------------------------------------- дорога

func _dist_sq_to_end(curve: Curve3D) -> float:
	var end_world := path_node.to_global(curve.get_point_position(curve.point_count - 1))
	return player.global_position.distance_squared_to(end_world)


func _extend_road(curve: Curve3D) -> void:
	var ahead_sq := desired_ahead_distance * desired_ahead_distance
	for _batch in 3:
		for _i in segments_per_batch:
			_append_segment(curve)
		if _dist_sq_to_end(curve) >= ahead_sq:
			break

	_refresh_csg()

	if curve.point_count > max_curve_points:
		_trim_curve(curve)


func _advance_heading() -> void:
	var dev := wrapf(_yaw - _base_yaw, -PI, PI)
	var target := randf_range(-max_turn_angle, max_turn_angle)
	# мягко тянем дорогу обратно к основному курсу
	target -= rad_to_deg(dev) * 0.12
	_turn_rate = lerpf(target, _turn_rate, turn_smoothing)

	var new_yaw := _yaw + deg_to_rad(_turn_rate)
	var limit := deg_to_rad(max_heading_deviation)
	var new_dev := clampf(wrapf(new_yaw - _base_yaw, -PI, PI), -limit, limit)
	_yaw = _base_yaw + new_dev


func _append_segment(curve: Curve3D) -> void:
	_advance_heading()

	var new_forward := Vector3(sin(_yaw), 0.0, cos(_yaw))
	var handle_len := segment_length * curve_in_out_ratio

	# Общая касательная в стыке -> кривая гладкая, без изломов
	var tangent := _last_forward + new_forward
	tangent = new_forward if tangent.length_squared() < 0.0001 else tangent.normalized()

	var prev_idx := curve.point_count - 1
	if prev_idx > 0:
		curve.set_point_in(prev_idx, -tangent * handle_len)
	curve.set_point_out(prev_idx, tangent * handle_len)

	var next_pos := _last_pos + new_forward * segment_length
	curve.add_point(next_pos, -new_forward * handle_len, new_forward * handle_len)

	_last_pos = next_pos
	_last_forward = new_forward


func _nearest_point_index(curve: Curve3D, local_pos: Vector3) -> int:
	var best := 0
	var best_d := INF
	for i in curve.point_count:
		var d := curve.get_point_position(i).distance_squared_to(local_pos)
		if d < best_d:
			best_d = d
			best = i
	return best


func _trim_curve(curve: Curve3D) -> void:
	var nearest := _nearest_point_index(curve, path_node.to_local(player.global_position))
	var start_idx := nearest - keep_points_behind
	if start_idx < 2:
		return

	var new_curve := Curve3D.new()
	new_curve.bake_interval = curve.bake_interval
	new_curve.up_vector_enabled = curve.up_vector_enabled
	for i in range(start_idx, curve.point_count):
		new_curve.add_point(
			curve.get_point_position(i),
			curve.get_point_in(i),
			curve.get_point_out(i))

	_next_prop_segment = maxi(_next_prop_segment - start_idx, 0)
	path_node.curve = new_curve # одна пересборка CSG вместо многих


func _refresh_csg() -> void:
	# CSGPolygon3D сам слушает curve_changed у Path3D; это лишь страховка.
	if not force_csg_update_shape:
		return
	if csg_polygon:
		csg_polygon.path_node = csg_polygon.path_node
	if floor_polygon:
		floor_polygon.path_node = floor_polygon.path_node


# ---------------------------------------------------------------- пропсы

func _spawn_pending_props(curve: Curve3D, max_segments: int) -> void:
	# Последние два сегмента ещё могут изменить форму при следующем добавлении,
	# поэтому пропсы ставим только на «устоявшиеся» сегменты.
	var last_final := curve.point_count - 3
	var done := 0
	while _next_prop_segment <= last_final and done < max_segments:
		_spawn_props_on_segment(curve, _next_prop_segment)
		_next_prop_segment += 1
		done += 1


func _spawn_props_on_segment(curve: Curve3D, seg: int) -> void:
	if prop_scenes.is_empty() or props_parent == null or props_per_segment <= 0:
		return

	for i in props_per_segment:
		var scene: PackedScene = prop_scenes.pick_random()
		if scene == null:
			continue

		var t := (float(i) + randf_range(0.15, 0.85)) / float(props_per_segment)
		var pos := curve.sample(seg, t)
		var tangent := curve.sample(seg, minf(t + 0.02, 1.0)) - curve.sample(seg, maxf(t - 0.02, 0.0))
		tangent.y = 0.0
		if tangent.length_squared() < 0.0001:
			tangent = curve.get_point_position(seg + 1) - curve.get_point_position(seg)
			tangent.y = 0.0
		var right := tangent.normalized().cross(Vector3.UP)

		var side := -1.0 if randf() < 0.5 else 1.0
		var span := maxf(_side_margin_max_eff - side_margin_min, 0.0)
		var offset := road_half_width + side_margin_min + span * pow(randf(), density_falloff)
		var local_pos := pos + right * side * offset
		local_pos.y = pos.y + _surface_y + prop_y_offset # ровно на поверхности Floor

		var inst := _get_prop_instance(scene)
		if inst == null:
			continue

		props_parent.add_child(inst)

		var s := randf_range(prop_scale_min, prop_scale_max)
		var yaw := randf() * TAU if randomize_prop_rotation else 0.0
		var basis := Basis(Vector3.UP, yaw).scaled(Vector3(s, s, s))
		inst.global_transform = Transform3D(basis, path_node.to_global(local_pos))

		_active_props.append(inst)


func _get_prop_instance(scene: PackedScene) -> Node3D:
	var pool: Array = _prop_pool.get(scene, [])
	while not pool.is_empty():
		var p = pool.pop_back()
		_pool_count -= 1
		if is_instance_valid(p):
			p.visible = true
			p.process_mode = Node.PROCESS_MODE_INHERIT
			return p

	var inst := scene.instantiate() as Node3D
	if inst:
		inst.set_meta("source_scene", scene)
	return inst


func _recycle_prop(prop: Node3D) -> void:
	if not is_instance_valid(prop):
		return

	if prop.get_parent():
		prop.get_parent().remove_child(prop)

	var scene = prop.get_meta("source_scene", null)
	if scene == null or _pool_count >= max_props_pool_size:
		prop.free() # уже вне дерева — можно освобождать сразу
		return

	prop.visible = false
	prop.process_mode = Node.PROCESS_MODE_DISABLED
	if not _prop_pool.has(scene):
		_prop_pool[scene] = []
	_prop_pool[scene].append(prop)
	_pool_count += 1


## Направление дороги (в мире, плоское) рядом с точкой — "вперёд" = в сторону роста дороги.
func _road_forward_at(curve: Curve3D, world_pos: Vector3) -> Vector3:
	var idx := _nearest_point_index(curve, path_node.to_local(world_pos))
	var a := maxi(idx - 1, 0)
	var b := mini(idx + 1, curve.point_count - 1)
	var dir := path_node.global_transform.basis * (curve.get_point_position(b) - curve.get_point_position(a))
	dir.y = 0.0
	return dir.normalized() if dir.length_squared() > 0.0001 else Vector3.ZERO


func _cleanup_far_props(curve: Curve3D) -> void:
	if curve == null or curve.point_count < 2:
		return

	var player_pos := player.global_position
	var fwd := _road_forward_at(curve, player_pos)
	var kept: Array[Node3D] = []

	for prop in _active_props:
		if not is_instance_valid(prop):
			continue

		var to_prop := prop.global_position - player_pos
		var along := to_prop.dot(fwd)
		var limit := prop_keep_ahead_distance if along >= 0.0 else prop_cleanup_behind_distance

		if to_prop.length_squared() > limit * limit:
			_recycle_prop(prop)
		else:
			kept.append(prop)

	_active_props = kept
