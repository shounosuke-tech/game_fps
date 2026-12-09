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

@export var settings: PlayerSettings

var yaw: float = 0.0
var pitch: float = 0.0
var health: int
var is_crouching: bool = false
var is_sliding: bool = false

var _slide_boost_wait: float = 0.0

## 段差を越えた直後の視点のずれ。0 に戻っていく。
var _step_offset: float = 0.0
var _eye_height: float
var _previous_eye_height: float
## 反動で視点が跳ね上がっている角度 (ラジアン)。0 に戻っていく。
var _recoil: float = 0.0
var _roll: float = 0.0
var _recoil_recovery_time: float = 0.1

@onready var weapon: Weapon = $Camera/Weapon
@onready var _camera: Camera3D = $Camera
@onready var _hurt_sound: AudioStreamPlayer = $HurtSound
@onready var _collision: CollisionShape3D = $Collision
@onready var _shape: CylinderShape3D = _collision.shape as CylinderShape3D
@onready var _stand_height: float = _shape.height
@onready var _stand_eye_height: float = _camera.position.y


func _ready() -> void:
	health = settings.max_health
	yaw = rotation.y
	rotation = Vector3.ZERO
	_eye_height = _stand_eye_height
	_previous_eye_height = _eye_height
	# 位置は描画時に補間し、向きはマウス入力を即座に反映するため、カメラを体から切り離す。
	_camera.top_level = true
	_update_camera()


func _unhandled_input(event: InputEvent) -> void:
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion and health > 0 and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		# relative は画面の拡大率で変わるため、screen_relative を使う。
		look(motion.screen_relative)


func _process(delta: float) -> void:
	_recoil *= exp(-delta / _recoil_recovery_time)
	if health <= 0:
		_roll = move_toward(_roll, DOWN_ROLL, DOWN_ROLL / DOWN_TIME * delta)
	_update_camera()


func _physics_process(delta: float) -> void:
	if health <= 0:
		_process_down(delta)
		return
	_update_crouch(delta)
	var input: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var on_floor: bool = is_on_floor()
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
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	# 重力を移動の前後に半分ずつ加え、ジャンプの高さが更新頻度で変わらないようにする。
	var half_gravity: float = settings.gravity * delta * 0.5
	if jumping:
		velocity.y = PlayerMotion.jump_velocity(settings.jump_height, settings.gravity) - half_gravity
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
	if not is_on_floor():
		velocity.y -= half_gravity
	_update_eye(start, step_up.y > 0.0, on_floor and is_on_floor(), delta)


## マウスの移動量だけ視点を回す。感度は、基本値にプレイヤーが設定した倍率を掛けたもの。
func look(mouse_delta: Vector2) -> void:
	var radians_per_count: float = deg_to_rad(settings.mouse_sensitivity * UserSettings.mouse_scale)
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


func eye_position() -> Vector3:
	return global_position + Vector3.UP * _eye_height


func body_center() -> Vector3:
	return _collision.global_position


## 敵が狙う位置。体の中心、頭、足元の順。しゃがむと低くなる。
func aim_points() -> PackedVector3Array:
	return [
		body_center(),
		global_position + Vector3.UP * (_shape.height - 0.2),
		global_position + Vector3.UP * 0.25,
	]


## 倒れた後。操作を受け付けず、止まって床に落ちる。
func _process_down(delta: float) -> void:
	is_sliding = false
	var horizontal: Vector3 = PlayerMotion.ground_velocity(
		Vector3(velocity.x, 0.0, velocity.z), Vector3.ZERO, 0.0, settings, delta
	)
	velocity = Vector3(horizontal.x, velocity.y - settings.gravity * delta, horizontal.z)
	move_and_slide()
	_previous_eye_height = _eye_height
	_eye_height = move_toward(_eye_height, DOWN_EYE_HEIGHT, _stand_eye_height / DOWN_TIME * delta)


func _target_speed() -> float:
	if is_crouching:
		return settings.crouch_speed
	return settings.sprint_speed if Input.is_action_pressed("sprint") else settings.walk_speed


## スライディングの開始と終了を判定し、開始時の加速を反映した水平速度を返す。
func _update_slide(horizontal: Vector3, grounded: bool, delta: float) -> Vector3:
	_slide_boost_wait = maxf(_slide_boost_wait - delta, 0.0)
	var speed: float = horizontal.length()
	if is_sliding:
		is_sliding = grounded and is_crouching and speed > settings.slide_end_speed
		return horizontal
	# しゃがみキーを押したまま着地した場合も、勢いがあれば滑り始める。
	if not grounded or not Input.is_action_pressed("crouch") or speed < settings.slide_enter_speed:
		return horizontal
	is_sliding = true
	if _slide_boost_wait > 0.0:
		return horizontal
	_slide_boost_wait = settings.slide_boost_cooldown
	return horizontal.normalized() * maxf(speed, settings.slide_speed)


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
	_camera.global_position = get_global_transform_interpolated().origin + Vector3.UP * eye
	var view_pitch: float = minf(pitch + _recoil, deg_to_rad(settings.max_pitch))
	_camera.global_rotation = Vector3(view_pitch, yaw, _roll)
