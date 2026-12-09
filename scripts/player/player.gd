class_name Player
extends CharacterBody3D

signal damaged
signal died

## 段の角にわずかしか重ならないと床の判定が不安定になるため、この距離 (m) だけ余分に踏み込む。
const STEP_FORWARD: float = 0.05
## 移動の終点が段のすぐ手前になる場合も検出するための余裕 (m)。
const STEP_DETECT_MARGIN: float = 0.01

## 倒れたときの目の高さ (m)、傾き (ラジアン)、倒れる時間 (秒)。
const DOWN_EYE_HEIGHT: float = 0.3
const DOWN_ROLL: float = 0.6
const DOWN_TIME: float = 0.35

## 前の壁を探す距離 (m)。壁登りとよじ登りは、壁がこの距離まで近づくと始まる。
const WALL_PROBE: float = 0.3
## 壁の正面を向いているとみなす、向きの一致度 (cos)。0.7 は約 45 度以内。
const WALL_FACING: float = 0.7
## よじ登るとき、縁の上にこの奥行き (m) の空きが要る。
const MANTLE_DEPTH: float = 0.3
## よじ登りのうち、真上へ上がる時間の割合。残りで前へ進む。
const MANTLE_RISE_SHARE: float = 0.6
## リーンで目を横へずらすとき、壁との間に残す半径 (m)。
const LEAN_CLEARANCE: float = 0.15
## 壁ジャンプで、直前に蹴った壁と同じ壁とみなす向きの一致度 (cos)。
const WALL_SAME: float = 0.9
const WORLD_MASK: int = 0b1

@export var settings: PlayerSettings
@export var skill_settings: SkillSettings

## 持っているスキル。部屋5の台で1つ選ぶ。
var skill: Skill.Id = Skill.Id.NONE

var yaw: float = 0.0
var pitch: float = 0.0
var health: int
var is_crouching: bool = false
var is_sliding: bool = false
## 壁を駆け上がっている間 true。
var is_climbing: bool = false
## 右クリックでのぞき込んでいる間 true。
var is_aiming: bool = false
## のぞき込みの度合い (0〜1)。画面の拡大や銃の位置に使い、なめらかに変わる。
var aim_amount: float = 0.0

var _slide_boost_wait: float = 0.0

## 段差を越えた直後の視点のずれ。0 に戻っていく。
var _step_offset: float = 0.0
var _eye_height: float
var _previous_eye_height: float
## 反動で視点が跳ね上がっている角度 (ラジアン)。0 に戻っていく。
var _recoil: float = 0.0
var _roll: float = 0.0
var _recoil_recovery_time: float = 0.1

## よじ登りの残り時間 (秒)、始めた位置、上がる量、進む量。
var _mantle_left: float = 0.0
var _mantle_from: Vector3
var _mantle_rise: Vector3
var _mantle_ahead: Vector3
## 地面に着くまでに、壁登りをもう一度できるか。
var _climb_available: bool = true
var _climb_left: float = 0.0
## 最後に蹴った壁の向き。同じ壁は、地面に着くまで続けて蹴れない。
var _kicked_wall: Vector3 = Vector3.ZERO
## リーンで目が横へずれている量 (m)。右が正。
var _lean: float = 0.0
var _previous_lean: float = 0.0
var _lean_query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()

@onready var weapon: Weapon = $Camera/Weapon
@onready var _camera: Camera3D = $Camera
@onready var _hurt_sound: AudioStreamPlayer = $HurtSound
@onready var _collision: CollisionShape3D = $Collision
@onready var _shape: CylinderShape3D = _collision.shape as CylinderShape3D
@onready var _stand_height: float = _shape.height
@onready var _stand_eye_height: float = _camera.position.y
@onready var _base_fov: float = _camera.fov


func _ready() -> void:
	health = settings.max_health
	yaw = rotation.y
	rotation = Vector3.ZERO
	_eye_height = _stand_eye_height
	_previous_eye_height = _eye_height
	# 位置は描画時に補間し、向きはマウス入力を即座に反映するため、カメラを体から切り離す。
	_camera.top_level = true
	var sphere: SphereShape3D = SphereShape3D.new()
	sphere.radius = LEAN_CLEARANCE
	_lean_query.shape = sphere
	_lean_query.collision_mask = WORLD_MASK
	_update_camera()


func _unhandled_input(event: InputEvent) -> void:
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion and health > 0 and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		# relative は画面の拡大率で変わるため、screen_relative を使う。
		look(motion.screen_relative)


func _process(delta: float) -> void:
	_recoil *= exp(-delta / _recoil_recovery_time)
	aim_amount = move_toward(aim_amount, 1.0 if is_aiming else 0.0, delta / weapon.settings.ads_time)
	if health <= 0:
		_roll = move_toward(_roll, DOWN_ROLL, DOWN_ROLL / DOWN_TIME * delta)
	_update_camera()


func _physics_process(delta: float) -> void:
	if health <= 0:
		_process_down(delta)
		return
	_update_crouch(delta)
	is_aiming = Input.is_action_pressed("aim") and weapon.equipped and _mantle_left <= 0.0
	_update_lean(delta)
	if _mantle_left > 0.0:
		_process_mantle(delta)
		return
	var input: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var on_floor: bool = is_on_floor()
	if on_floor:
		_climb_available = true
		is_climbing = false
		_kicked_wall = Vector3.ZERO
	var jumping: bool = on_floor and Input.is_action_just_pressed("jump")
	var direction: Vector3 = PlayerMotion.wish_direction(input, yaw)
	var horizontal: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	# 跳ぶ瞬間は空中として扱い、地面の減速で勢いを失わないようにする。
	var grounded: bool = on_floor and not jumping
	horizontal = _update_slide(horizontal, grounded, delta)
	if is_sliding:
		horizontal = PlayerMotion.slide_velocity(horizontal, direction, settings, delta)
	elif grounded:
		horizontal = PlayerMotion.ground_velocity(horizontal, direction, _target_speed(), settings, delta)
	else:
		horizontal = PlayerMotion.air_velocity(horizontal, direction, settings, delta)
	var wall_jumping: bool = false
	if not on_floor and Input.is_action_just_pressed("jump") and skill == Skill.Id.WALL_JUMP:
		var wall: Vector3 = _kickable_wall()
		if not wall.is_zero_approx():
			wall_jumping = true
			_kicked_wall = wall
			horizontal = Skill.wall_jump_velocity(horizontal, wall, skill_settings)
	# 空中で前へ進もうとしているときだけ、よじ登りと壁登りを試す。
	if wall_jumping:
		is_climbing = false
	elif not on_floor and input.y < -0.5:
		if _try_start_mantle():
			_process_mantle(delta)
			return
		horizontal = _update_wall_climb(horizontal, delta)
	else:
		is_climbing = false
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	# 重力を移動の前後に半分ずつ加え、ジャンプの高さが更新頻度で変わらないようにする。
	var half_gravity: float = settings.gravity * delta * 0.5
	if jumping:
		velocity.y = PlayerMotion.jump_velocity(settings.jump_height, settings.gravity) - half_gravity
	elif wall_jumping:
		velocity.y = PlayerMotion.jump_velocity(skill_settings.wall_jump_height, settings.gravity) - half_gravity
	elif is_climbing:
		velocity.y = settings.wall_climb_speed
	elif not on_floor:
		velocity.y -= half_gravity

	var start: Vector3 = global_position
	var step_up: Vector3 = Vector3.ZERO
	if grounded:
		step_up = _find_step_up(horizontal * delta)
		global_position += step_up
	# 下りの段差では、この長さまで床に吸い付く。
	floor_snap_length = maxf(settings.max_step_height, 0.1)
	move_and_slide()
	if grounded and not is_on_floor():
		_try_step_down(horizontal)
	if not is_on_floor() and not is_climbing:
		velocity.y -= half_gravity
	_update_eye(start, step_up.y > 0.0, on_floor and is_on_floor(), delta)


## マウスの移動量だけ視点を回す。感度は、基本値にプレイヤーが設定した倍率を掛けたもの。
func look(mouse_delta: Vector2) -> void:
	# のぞき込んで拡大している間は、拡大した分だけ回りを遅くし、狙いやすさを保つ。
	var zoom: float = lerpf(1.0, weapon.settings.ads_zoom, aim_amount)
	var radians_per_count: float = deg_to_rad(settings.mouse_sensitivity * UserSettings.mouse_scale) / zoom
	var limit: float = deg_to_rad(settings.max_pitch)
	yaw = wrapf(yaw - mouse_delta.x * radians_per_count, -PI, PI)
	pitch = clampf(pitch - mouse_delta.y * radians_per_count, -limit, limit)


## 視点を上へ跳ね上げる。recovery_time が大きいほどゆっくり戻る。
func add_recoil(degrees: float, recovery_time: float) -> void:
	_recoil += deg_to_rad(degrees)
	_recoil_recovery_time = recovery_time


func take_damage(amount: int) -> void:
	if health <= 0:
		return
	health = maxi(health - amount, 0)
	_hurt_sound.play()
	damaged.emit()
	if health == 0:
		died.emit()


## 体力を回復する。最大を超える分は回復しない。実際に回復した量を返す。
func heal(amount: int) -> int:
	if health <= 0:
		return 0
	var healed: int = clampi(settings.max_health - health, 0, amount)
	health += healed
	return healed


func eye_position() -> Vector3:
	return global_position + Vector3.UP * _eye_height + _lean_vector(_lean)


func body_center() -> Vector3:
	return _collision.global_position


## 敵が狙う位置。体の中心、頭、足元の順。しゃがむと低くなる。リーン中は、傾けた頭も狙う。
func aim_points() -> PackedVector3Array:
	var points: PackedVector3Array = [
		body_center(),
		global_position + Vector3.UP * (_shape.height - 0.2),
		global_position + Vector3.UP * 0.25,
	]
	if absf(_lean) > 0.05:
		points.append(eye_position())
	return points


## 倒れた後。操作を受け付けず、止まって床に落ちる。
func _process_down(delta: float) -> void:
	is_sliding = false
	is_aiming = false
	is_climbing = false
	_previous_lean = _lean
	_lean = move_toward(_lean, 0.0, settings.lean_distance / settings.lean_time * delta)
	var horizontal: Vector3 = PlayerMotion.ground_velocity(
		Vector3(velocity.x, 0.0, velocity.z), Vector3.ZERO, 0.0, settings, delta
	)
	velocity = Vector3(horizontal.x, velocity.y - settings.gravity * delta, horizontal.z)
	move_and_slide()
	_previous_eye_height = _eye_height
	_eye_height = move_toward(_eye_height, DOWN_EYE_HEIGHT, _stand_eye_height / DOWN_TIME * delta)


func _target_speed() -> float:
	var speed: float = settings.sprint_speed if Input.is_action_pressed("sprint") else settings.walk_speed
	if is_crouching:
		speed = settings.crouch_speed
	# のぞき込んでいる間は走れない。
	return minf(speed, settings.aim_speed) if is_aiming else speed


## スライディングの開始と終了を判定し、開始時の加速を反映した水平速度を返す。
func _update_slide(horizontal: Vector3, grounded: bool, delta: float) -> Vector3:
	_slide_boost_wait = maxf(_slide_boost_wait - delta, 0.0)
	var speed: float = horizontal.length()
	if is_sliding:
		is_sliding = grounded and is_crouching and not is_aiming and speed > settings.slide_end_speed
		return horizontal
	# しゃがみキーを押したまま着地した場合も、勢いがあれば滑り始める。
	if not grounded or is_aiming or not Input.is_action_pressed("crouch") or speed < settings.slide_enter_speed:
		return horizontal
	is_sliding = true
	if _slide_boost_wait > 0.0:
		return horizontal
	_slide_boost_wait = settings.slide_boost_cooldown
	return horizontal.normalized() * maxf(speed, settings.slide_speed)


## 正面の近くに壁があれば、その壁の向き (水平) を返す。なければゼロを返す。
func _wall_ahead() -> Vector3:
	var forward: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, yaw)
	var hit: KinematicCollision3D = KinematicCollision3D.new()
	if not test_move(global_transform, forward * WALL_PROBE, hit) or hit.get_angle() <= floor_max_angle:
		return Vector3.ZERO
	var normal: Vector3 = Vector3(hit.get_normal().x, 0.0, hit.get_normal().z).normalized()
	if forward.dot(-normal) < WALL_FACING:
		return Vector3.ZERO
	return normal


## 壁ジャンプで蹴れる壁を、周り8方向で探す。いちばん近い壁の向きを返す。なければゼロを返す。
## 直前に蹴った壁は、地面に着くまで除く。
func _kickable_wall() -> Vector3:
	var best: Vector3 = Vector3.ZERO
	var best_distance: float = INF
	var hit: KinematicCollision3D = KinematicCollision3D.new()
	for i: int in 8:
		var direction: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, yaw + i * TAU / 8.0)
		if not test_move(global_transform, direction * skill_settings.wall_jump_reach, hit):
			continue
		if hit.get_angle() <= floor_max_angle:
			continue
		var normal: Vector3 = Vector3(hit.get_normal().x, 0.0, hit.get_normal().z).normalized()
		if normal.dot(_kicked_wall) > WALL_SAME:
			continue
		var distance: float = hit.get_travel().length()
		if distance < best_distance:
			best_distance = distance
			best = normal
	return best


## 手の届く高さに縁があり、上に立てる空きがあれば、よじ登りを始めて true を返す。
func _try_start_mantle() -> bool:
	var wall: Vector3 = _wall_ahead()
	if wall.is_zero_approx():
		return false
	# 段差を上る処理と同じく、持ち上げる → 進める → 下ろす、の順に試す。
	var hit: KinematicCollision3D = KinematicCollision3D.new()
	var up: Vector3 = Vector3.UP * settings.mantle_reach
	if test_move(global_transform, up, hit):
		up = hit.get_travel()
	var raised: Transform3D = global_transform.translated(up)
	var ahead: Vector3 = -wall * (WALL_PROBE + MANTLE_DEPTH)
	if test_move(raised, ahead):
		return false
	if not test_move(raised.translated(ahead), -up, hit) or hit.get_angle() > floor_max_angle:
		return false
	var height: float = up.y + hit.get_travel().y
	if height <= settings.max_step_height:
		return false
	_mantle_from = global_position
	_mantle_rise = Vector3.UP * (height + 0.01)
	_mantle_ahead = ahead
	_mantle_left = settings.mantle_time
	is_climbing = false
	is_sliding = false
	velocity = Vector3.ZERO
	return true


## よじ登りの途中。操作を受け付けず、決めた道筋で縁の上へ移る。
func _process_mantle(delta: float) -> void:
	var start: Vector3 = global_position
	_mantle_left = maxf(_mantle_left - delta, 0.0)
	var progress: float = 1.0 - _mantle_left / settings.mantle_time
	var rise: float = minf(progress / MANTLE_RISE_SHARE, 1.0)
	var forward: float = clampf((progress - MANTLE_RISE_SHARE) / (1.0 - MANTLE_RISE_SHARE), 0.0, 1.0)
	global_position = _mantle_from + _mantle_rise * rise + _mantle_ahead * forward
	velocity = Vector3.ZERO
	if _mantle_left <= 0.0:
		move_and_slide()
		apply_floor_snap()
	_update_eye(start, false, false, delta)


## 走って壁へ向かい、ジャンプを押し続けている間、壁を駆け上がる。地面に着くまで1回だけ。
func _update_wall_climb(horizontal: Vector3, delta: float) -> Vector3:
	var wall: Vector3 = _wall_ahead()
	var holding: bool = Input.is_action_pressed("jump")
	if is_climbing:
		_climb_left -= settings.wall_climb_speed * delta
		if wall.is_zero_approx() or not holding or _climb_left <= 0.0:
			is_climbing = false
			velocity.y = minf(velocity.y, 0.0)
	elif (
		_climb_available and holding and not wall.is_zero_approx()
		and horizontal.dot(-wall) >= settings.wall_climb_min_speed
	):
		is_climbing = true
		_climb_available = false
		_climb_left = settings.wall_climb_height
	# 登っている間は壁に押し付け、横へ流れないようにする。
	return -wall if is_climbing else horizontal


## Q と E で体を傾け、目を横へずらす。壁があれば、その手前で止める。
func _update_lean(delta: float) -> void:
	_previous_lean = _lean
	var side: float = signf(Input.get_axis("lean_left", "lean_right"))
	var target: float = side * _lean_room(side)
	_lean = move_toward(_lean, target, settings.lean_distance / settings.lean_time * delta)


## 指定した側 (右が正) へ、目をどこまでずらせるか (m)。
func _lean_room(side: float) -> float:
	if side == 0.0:
		return 0.0
	_lean_query.transform = Transform3D(Basis.IDENTITY, global_position + Vector3.UP * _eye_height)
	_lean_query.motion = _lean_vector(side * settings.lean_distance)
	_lean_query.exclude = [get_rid()]
	var fraction: float = get_world_3d().direct_space_state.cast_motion(_lean_query)[0]
	return settings.lean_distance * fraction


func _lean_vector(amount: float) -> Vector3:
	return Vector3.RIGHT.rotated(Vector3.UP, yaw) * amount


func _update_crouch(delta: float) -> void:
	var missing_height: float = _stand_height - _shape.height
	# 頭上がふさがっている間は、キーを離しても立ち上がらない。
	is_crouching = Input.is_action_pressed("crouch") or (
		missing_height > 0.0 and test_move(global_transform, Vector3.UP * missing_height)
	)
	var target: float = settings.crouch_height if is_crouching else _stand_height
	if is_equal_approx(_shape.height, target):
		return
	var rate: float = (_stand_height - settings.crouch_height) / settings.crouch_time
	_shape.height = move_toward(_shape.height, target, rate * delta)
	_collision.position.y = _shape.height * 0.5


## 進む先に上れる段差があれば、段の上に乗るための移動量を返す。なければゼロを返す。
func _find_step_up(motion: Vector3) -> Vector3:
	var hit: KinematicCollision3D = KinematicCollision3D.new()
	if motion.is_zero_approx():
		return Vector3.ZERO
	var direction: Vector3 = motion.normalized()
	if not test_move(global_transform, motion + direction * STEP_DETECT_MARGIN, hit):
		return Vector3.ZERO
	if hit.get_angle() <= floor_max_angle:
		return Vector3.ZERO
	# 持ち上げる → 進める → 下ろす、の順に試し、立てる床があるかを調べる。
	var up: Vector3 = Vector3.UP * settings.max_step_height
	if test_move(global_transform, up, hit):
		up = hit.get_travel()
	var raised: Transform3D = global_transform.translated(up)
	var forward: Vector3 = motion + direction * STEP_FORWARD
	if test_move(raised, forward, hit):
		forward = hit.get_travel()
	if not test_move(raised.translated(forward), -up, hit) or hit.get_angle() > floor_max_angle:
		return Vector3.ZERO
	var height: float = up.y + hit.get_travel().y
	if height <= 0.01:
		return Vector3.ZERO
	# この後の move_and_slide で motion の分は進むので、足りない分だけを加える。
	var extra: float = maxf(forward.length() - motion.length(), 0.0)
	return Vector3.UP * height + direction * extra


## 段を踏み外した直後に、すぐ下の段へ下ろす。
func _try_step_down(horizontal: Vector3) -> void:
	var forward: Vector3 = horizontal.normalized() * STEP_FORWARD
	if test_move(global_transform, forward):
		return
	var hit: KinematicCollision3D = KinematicCollision3D.new()
	var target: Transform3D = global_transform.translated(forward)
	if not test_move(target, Vector3.DOWN * settings.max_step_height, hit):
		return
	if hit.get_angle() <= floor_max_angle:
		global_position += forward + hit.get_travel()
		apply_floor_snap()


func _update_eye(start: Vector3, stepped_up: bool, grounded: bool, delta: float) -> void:
	_previous_eye_height = _eye_height
	_step_offset *= exp(-delta / settings.step_smooth_time)
	if grounded:
		var moved: Vector3 = global_position - start
		# 坂では起こらない大きさの下降を、段差を下りたとみなす。
		var stepped_down: bool = -moved.y > Vector2(moved.x, moved.z).length() + 0.02
		if stepped_up or stepped_down:
			_step_offset = clampf(
				_step_offset - moved.y, -settings.max_step_height, settings.max_step_height
			)
	var crouch_amount: float = inverse_lerp(_stand_height, settings.crouch_height, _shape.height)
	_eye_height = lerpf(_stand_eye_height, settings.crouch_eye_height, crouch_amount) + _step_offset


func _update_camera() -> void:
	var eye: float = lerpf(
		_previous_eye_height, _eye_height, Engine.get_physics_interpolation_fraction()
	)
	var lean: float = lerpf(_previous_lean, _lean, Engine.get_physics_interpolation_fraction())
	_camera.global_position = (
		get_global_transform_interpolated().origin + Vector3.UP * eye + _lean_vector(lean)
	)
	var view_pitch: float = minf(pitch + _recoil, deg_to_rad(settings.max_pitch))
	var lean_roll: float = -lean / settings.lean_distance * deg_to_rad(settings.lean_angle)
	_camera.global_rotation = Vector3(view_pitch, yaw, _roll + lean_roll)
	# 拡大率から視野角を求める。視野角の比ではなく、tan の比が見える大きさの比になる。
	var zoom: float = lerpf(1.0, weapon.settings.ads_zoom, aim_amount)
	_camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(_base_fov) * 0.5) / zoom))
