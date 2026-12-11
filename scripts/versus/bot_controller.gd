class_name BotController
extends Node
## ボットの体 (親の Player) を動かす。見る、狙う、撃つ、歩くを、入力 (PlayerInput) に変えて渡す。
## 体は人と同じ規則で動き、特別な能力は持たない。

const WORLD_MASK: int = 0b1
## 経路を計算し直す間隔 (秒)
const PATH_INTERVAL: float = 0.3
## 経路の点にこの距離 (m) まで近づいたら、次の点へ向かう
const WAYPOINT_REACHED: float = 0.6
## 目的地にこの距離 (m) まで近づいたら、着いたとみなす
const GOAL_REACHED: float = 1.2
## 進もうとしているのに、この時間 (秒) ほとんど動けなければ、行き先を変える
const STUCK_TIME: float = 1.0
## 弾倉と予備の合計がこの数より少なければ、落ちている弾を拾いに行く
const LOW_AMMO: int = 8

@export var settings: BotSettings

var brain: BotBrain
## 狙っている相手
var target: Player = null
var random: RandomNumberGenerator = RandomNumberGenerator.new()

var _player: Player
var _goal: Vector3 = Vector3.ZERO
var _has_goal: bool = false
var _last_known: Vector3 = Vector3.ZERO
var _path: PackedVector3Array = PackedVector3Array()
var _path_goal: Vector3 = Vector3.INF
var _path_wait: float = 0.0
var _roam_left: float = 0.0
var _stuck_time: float = 0.0


func _ready() -> void:
	_player = get_parent() as Player
	brain = BotBrain.new(settings, random)
	_player.damaged.connect(_on_damaged)


func _physics_process(delta: float) -> void:
	var input: PlayerInput = _player.input
	# 体と銃は、この前に今回の入力を使い終わっている。次の回の入力を作る。
	input.clear()
	if _player.health <= 0:
		target = null
		brain.state = BotBrain.State.ROAM
		_has_goal = false
		return
	var seen: Player = _find_target()
	if seen:
		target = seen
		_last_known = seen.global_position
	brain.advance(delta, seen != null)
	match brain.state:
		BotBrain.State.FIGHT:
			_fight(seen, delta)
		BotBrain.State.SEARCH:
			var direction: Vector3 = _follow_path(_last_known, delta)
			_walk(direction, false)
			_look_along(direction, delta)
			if direction.is_zero_approx():
				brain.finish_search()
		BotBrain.State.ROAM:
			_roam(delta)
	_check_stuck(delta)
	_reload_when_calm()


func _fight(seen: Player, delta: float) -> void:
	var input: PlayerInput = _player.input
	if seen == null:
		# 見失った直後は、最後に見た場所へ向かいながら、そちらを向く。
		_walk(_follow_path(_last_known, delta), false)
		_turn_to(_angles_to(_last_known + Vector3.UP * 1.2), delta)
		return
	var wanted: Vector2 = _angles_to(seen.body_center()) + brain.aim_offset
	_turn_to(wanted, delta)
	var distance: float = _player.global_position.distance_to(seen.global_position)
	# 届く距離の短い銃 (回転する刃) では、届く所まで近づく。
	var reach: float = _player.weapon.settings.max_range
	var keep: float = minf(settings.fight_distance, reach * settings.short_reach_share)
	var band: float = minf(settings.fight_band, keep * 0.5)
	var forward: float = 0.0
	if distance > keep + band:
		forward = 1.0
	elif distance < keep - band:
		forward = -1.0
	input.move = Vector2(brain.strafe, -forward).limit_length(1.0)
	var tolerance: float = deg_to_rad(settings.fire_tolerance)
	var off_yaw: float = absf(wrapf(wanted.x - _player.yaw, -PI, PI))
	var off_pitch: float = absf(wanted.y - _player.pitch)
	if brain.can_fire() and off_yaw <= tolerance and off_pitch <= tolerance and distance <= reach:
		input.shoot_pressed = true
		# 連射の銃は、狙えている間は押し続ける。
		input.shoot_held = _player.weapon.settings.automatic


func _roam(delta: float) -> void:
	_roam_left -= delta
	if not _has_goal or _roam_left <= 0.0:
		_pick_goal()
	var direction: Vector3 = _follow_path(_goal, delta)
	if direction.is_zero_approx():
		_pick_goal()
		return
	_walk(direction, true)
	_look_along(direction, delta)


func _pick_goal() -> void:
	_has_goal = true
	_roam_left = settings.roam_time
	var state: WeaponState = _player.weapon.state
	if not _player.weapon.settings.uses_heat() and state.ammo + state.reserve < LOW_AMMO:
		var nearest: Node3D = null
		for node: Node in get_tree().get_nodes_in_group("pickups"):
			var pickup: Node3D = node as Node3D
			if pickup.get_world_3d() != _player.get_world_3d() or pickup.is_queued_for_deletion():
				continue
			if nearest == null or _distance(pickup) < _distance(nearest):
				nearest = pickup
		if nearest:
			_goal = nearest.global_position
			return
	var map: RID = _player.get_world_3d().navigation_map
	_goal = NavigationServer3D.map_get_random_point(map, 1, false)


func _distance(node: Node3D) -> float:
	return _player.global_position.distance_to(node.global_position)


## 経路に沿って、次に進む水平の向きを返す。着いていればゼロを返す。
func _follow_path(goal: Vector3, delta: float) -> Vector3:
	var position: Vector3 = _player.global_position
	if Vector2(goal.x - position.x, goal.z - position.z).length() < GOAL_REACHED:
		return Vector3.ZERO
	_path_wait -= delta
	if _path_wait <= 0.0 or goal.distance_to(_path_goal) > 0.5:
		_path_wait = PATH_INTERVAL
		_path_goal = goal
		var map: RID = _player.get_world_3d().navigation_map
		_path = NavigationServer3D.map_get_path(map, position, goal, true)
	var next: Vector3 = goal
	for point: Vector3 in _path:
		if Vector2(point.x - position.x, point.z - position.z).length() > WAYPOINT_REACHED:
			next = point
			break
	var direction: Vector3 = Vector3(next.x - position.x, 0.0, next.z - position.z)
	return direction.normalized() if direction.length() > 0.01 else Vector3.ZERO


## 水平の向き direction へ歩く。向いている方角に合わせて、入力の向きに直す。
func _walk(direction: Vector3, sprint: bool) -> void:
	var input: PlayerInput = _player.input
	var forward: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, _player.yaw)
	var right: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, _player.yaw)
	input.move = Vector2(direction.dot(right), -direction.dot(forward))
	input.sprint = sprint and not direction.is_zero_approx()


func _look_along(direction: Vector3, delta: float) -> void:
	if direction.is_zero_approx():
		return
	_turn_to(Vector2(atan2(-direction.x, -direction.z), 0.0), delta)


## 目の位置から point を向く角度 (x: 左右、y: 上下)。
func _angles_to(point: Vector3) -> Vector2:
	var offset: Vector3 = point - _player.eye_position()
	var flat: float = Vector2(offset.x, offset.z).length()
	return Vector2(atan2(-offset.x, -offset.z), atan2(offset.y, flat))


func _turn_to(angles: Vector2, delta: float) -> void:
	var step: float = deg_to_rad(settings.turn_speed) * delta
	_player.yaw = BotBrain.turn_toward(_player.yaw, angles.x, step)
	var limit: float = deg_to_rad(_player.settings.max_pitch)
	_player.pitch = clampf(move_toward(_player.pitch, angles.y, step), -limit, limit)


## 見えている相手のうち、いちばん近い人を返す。狙っている相手が見えていれば、その人を続けて狙う。
func _find_target() -> Player:
	var best: Player = null
	var best_distance: float = INF
	for node: Node in get_tree().get_nodes_in_group("versus_players"):
		var other: Player = node as Player
		# 生き返った直後で守られている相手は狙わない (撃っても効かない)。
		if other == _player or other.health <= 0 or other.is_protected() or other.get_world_3d() != _player.get_world_3d():
			continue
		if not _can_see(other, other == target):
			continue
		if other == target:
			return other
		var distance: float = _distance(other)
		if distance < best_distance:
			best_distance = distance
			best = other
	return best


## other が見えるか。狙っている最中の相手 (tracking) は、見える範囲の角度を問わない。
func _can_see(other: Player, tracking: bool) -> bool:
	var eye: Vector3 = _player.eye_position()
	if eye.distance_to(other.global_position) > settings.sight_range:
		return false
	if not tracking:
		var forward: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, _player.yaw)
		var offset: Vector3 = other.global_position - _player.global_position
		var flat: Vector3 = Vector3(offset.x, 0.0, offset.z).normalized()
		if forward.dot(flat) < cos(deg_to_rad(settings.field_of_view) * 0.5):
			return false
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	for point: Vector3 in other.aim_points():
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eye, point, WORLD_MASK)
		if space.intersect_ray(query).is_empty():
			return true
	return false


## 進もうとしているのに動けていなければ、跳んでみて、行き先を変える。
func _check_stuck(delta: float) -> void:
	var input: PlayerInput = _player.input
	var speed: float = Vector2(_player.velocity.x, _player.velocity.z).length()
	if input.move.length() < 0.5 or speed > 0.5:
		_stuck_time = 0.0
		return
	_stuck_time += delta
	if _stuck_time >= STUCK_TIME:
		_stuck_time = 0.0
		input.jump_pressed = true
		input.jump_held = true
		_has_goal = false
		_path_wait = 0.0
		brain.finish_search()


## 撃ち合っていない間に、弾倉が減っていればリロードする。
func _reload_when_calm() -> void:
	if brain.state == BotBrain.State.FIGHT:
		return
	var state: WeaponState = _player.weapon.state
	if state.ammo < _player.weapon.settings.magazine_size and state.reserve > 0 and not state.is_reloading():
		_player.input.reload_pressed = true


func _on_damaged() -> void:
	var attacker: Player = _player.last_attacker as Player
	if attacker and brain.state != BotBrain.State.FIGHT:
		_last_known = attacker.global_position
		brain.alert()
