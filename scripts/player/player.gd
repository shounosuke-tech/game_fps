class_name Player
extends CharacterBody3D

signal damaged
signal died
## 他の人 (source) から、体力が減る攻撃を受けた
signal attacked(source: Node3D)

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
## 壁ジャンプで、直前に蹴った壁と同じ壁とみなす向きの一致度 (cos)。
const WALL_SAME: float = 0.9
const WORLD_MASK: int = 0b1
## 弾が当たる部位 (Hitbox) の層。
const HITBOX_LAYER: int = 0b10
## 当たり判定の頭の中心は、体の上端からこの距離 (m) 下。
const HEAD_DROP: float = 0.2

@export var settings: PlayerSettings
@export var skill_settings: SkillSettings
## この PC の人が操作するなら true。ボットや通信の相手なら false にし、カメラと画面表示を使わない。
@export var local: bool = true

## 体の動きをこの PC で計算するなら true。通信の相手の体 (届いた位置を映すだけ) なら false。
var simulate: bool = true
## local のとき、キーボードとマウスを自分で読むなら true。対戦では、試合の側が読んで input に入れる。
var device_input: bool = true

## 持っているスキル。部屋5の台で1つ選ぶ。
var skill: Skill.Id = Skill.Id.NONE
## 体を動かす入力。local なら毎回キーボードとマウスから読む。
var input: PlayerInput = PlayerInput.new()
## 最後にダメージを与えた相手。倒されたとき、誰に倒されたかを知るために使う。
var last_attacker: Node = null
## 体力の上限。0 なら設定 (settings.max_health) のまま。対戦では、場に出す前に対戦用の値を入れる。
var max_health: int = 0
## 対戦のキャラクター。場に出す前に入れる。null なら標準の体 (1人用)。
## 体力の上限 (max_health が 0 のとき)、速さ、弾の当たり判定の大きさ、目の高さが変わる。移動の当たり判定は変わらない
var character: CharacterSettings
## 撃たれても体力が減らない残り時間 (秒)。対戦で、生き返った直後に使う
var protected_left: float = 0.0
## 対戦のスキルと ULT の状態 (AbilityUser が入れる)。null なら技を持たない (1人用)
var abilities: AbilityState = null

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
## 先に押したジャンプを、着地まで覚えておく残り時間 (秒)
var _jump_buffer_left: float = 0.0
## 着地してからの時間 (秒)。空中では 0
var _ground_time: float = 0.0
## この空中で、あと何回タップストレイフを使えるか
var _tap_strafes_left: int = 0
## 前の更新の移動の入力。キーを押した瞬間を見分ける
var _previous_move: Vector2 = Vector2.ZERO
## 弾が当たる部位。対戦用の体にだけある。
var _hitboxes: Array[Hitbox] = []
var _body_layer: int
## 突進の残り時間 (秒) と速さ (m/s、水平)
var _dash_left: float = 0.0
var _dash_velocity: Vector3 = Vector3.ZERO

@onready var weapon: Weapon = $Camera/Weapon
@onready var _camera: Camera3D = $Camera
@onready var _hurt_sound: AudioStreamPlayer = $HurtSound
@onready var _collision: CollisionShape3D = $Collision
@onready var _shape: CylinderShape3D = _collision.shape as CylinderShape3D
@onready var _stand_height: float = _shape.height
@onready var _stand_eye_height: float = _camera.position.y
## しゃがんだときの目の高さ。キャラクターの身長に合わせる
var _crouch_eye_height: float = 0.0
@onready var _base_fov: float = _camera.fov


func _ready() -> void:
	if max_health <= 0:
		max_health = character.max_health if character else settings.max_health
	var size: float = character.body_scale if character else 1.0
	_stand_eye_height *= size
	_crouch_eye_height = settings.crouch_eye_height * size
	health = max_health
	yaw = rotation.y
	rotation = Vector3.ZERO
	_eye_height = _stand_eye_height
	_previous_eye_height = _eye_height
	# 位置は描画時に補間し、向きはマウス入力を即座に反映するため、カメラを体から切り離す。
	_camera.top_level = true
	_body_layer = collision_layer
	for child: Node in get_children():
		if child is Hitbox:
			_hitboxes.append(child)
	_scale_hitboxes()
	_update_hitboxes()
	if not local:
		_camera.current = false
		($HudLayer as CanvasLayer).visible = false
	_update_camera()


func _unhandled_input(event: InputEvent) -> void:
	if not local:
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion and health > 0 and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		# relative は画面の拡大率で変わるため、screen_relative を使う。
		look(motion.screen_relative)
	# 撃つとリロードは、メニューなどが使わなかったクリックだけを受け取る。銃が使った後に消す。
	elif event.is_action_pressed("shoot"):
		input.shoot_pressed = true
		input.shoot_held = true
	elif event.is_action_pressed("reload"):
		input.reload_pressed = true
	elif event.is_action_pressed("weapon_1"):
		input.select = 0
	elif event.is_action_pressed("weapon_2"):
		input.select = 1
	elif event.is_action_pressed("holster"):
		input.select = Loadout.HOLSTERED
	elif event.is_action_pressed("interact"):
		input.interact_pressed = true
	elif event.is_action_pressed("skill"):
		input.skill_pressed = true
	elif event.is_action_pressed("ult"):
		input.ult_pressed = true
	elif event is InputEventMouseButton:
		# ホイールの1目盛りで、1回の更新だけ前へ進む (ホイールでのタップストレイフ)、またはジャンプする。
		if event.is_action_pressed(&"move_forward_alt"):
			input.forward_pulse = true
		if event.is_action_pressed(&"jump_alt"):
			input.jump_pulse = true


func _process(delta: float) -> void:
	_recoil *= exp(-delta / _recoil_recovery_time)
	aim_amount = move_toward(aim_amount, 1.0 if is_aiming else 0.0, delta / weapon.settings.ads_time)
	if health <= 0:
		_roll = move_toward(_roll, DOWN_ROLL, DOWN_ROLL / DOWN_TIME * delta)
	_update_camera()


func _physics_process(delta: float) -> void:
	protected_left = maxf(protected_left - delta, 0.0)
	if not simulate:
		return
	if local and device_input:
		input.read_local()
	var jump_pressed: bool = input.jump_pressed
	input.jump_pressed = false
	_jump_buffer_left = settings.jump_buffer_time if jump_pressed else maxf(_jump_buffer_left - delta, 0.0)
	var fresh_move: bool = _is_fresh_move(input.move)
	_previous_move = input.move
	if health <= 0:
		_process_down(delta)
		return
	_update_crouch(delta)
	is_aiming = input.aim and weapon.equipped and not weapon.holstered and _mantle_left <= 0.0
	if _dash_left > 0.0:
		_process_dash(delta)
		return
	if _mantle_left > 0.0:
		_process_mantle(delta)
		return
	var move: Vector2 = input.move
	var on_floor: bool = is_on_floor()
	if on_floor:
		_climb_available = true
		is_climbing = false
		_kicked_wall = Vector3.ZERO
		_tap_strafes_left = settings.tap_strafe_count
		_ground_time += delta
	else:
		_ground_time = 0.0
	# 着地の少し前に押したジャンプも、着地した瞬間に跳ぶ。
	var jumping: bool = on_floor and _jump_buffer_left > 0.0
	if jumping:
		_jump_buffer_left = 0.0
	var direction: Vector3 = PlayerMotion.wish_direction(move, yaw)
	var horizontal: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	# 跳ぶ瞬間は空中として扱い、地面の減速で勢いを失わないようにする。
	var grounded: bool = on_floor and not jumping
	horizontal = _update_slide(horizontal, grounded, delta)
	if is_sliding:
		horizontal = PlayerMotion.slide_velocity(horizontal, direction, settings, delta)
	elif grounded:
		# 着地した直後は、走るより速い勢いを落とさない。この間に跳べば勢いをつなげる。
		var grace: bool = _ground_time <= settings.landing_grace_time and horizontal.length() > settings.sprint_speed
		if not grace:
			horizontal = PlayerMotion.ground_velocity(horizontal, direction, _target_speed(), settings, delta)
	else:
		# 空中で移動キーを押した瞬間、勢いの向きをその方向へ曲げる (タップストレイフ)。
		if not on_floor and fresh_move and _tap_strafes_left > 0 and not direction.is_zero_approx() and horizontal.length() >= settings.tap_strafe_min_speed:
			horizontal = PlayerMotion.tap_strafe_velocity(horizontal, direction, settings)
			_tap_strafes_left -= 1
		horizontal = PlayerMotion.air_velocity(horizontal, direction, settings, delta)
	var wall_jumping: bool = false
	if not on_floor and jump_pressed:
		var wall: Vector3 = _kickable_wall()
		if not wall.is_zero_approx():
			wall_jumping = true
			_kicked_wall = wall
			_jump_buffer_left = 0.0
			horizontal = PlayerMotion.wall_jump_velocity(horizontal, wall, settings.wall_jump_push_speed)
	# 空中で前へ進もうとしているときだけ、よじ登りと壁登りを試す。
	if wall_jumping:
		is_climbing = false
	elif not on_floor and move.y < -0.5:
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
		velocity.y = PlayerMotion.jump_velocity(settings.wall_jump_height, settings.gravity) - half_gravity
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
	var radians_per_count: float = deg_to_rad(settings.mouse_sensitivity) * mouse_factor(aim_amount, weapon.settings.ads_zoom)
	var limit: float = deg_to_rad(settings.max_pitch)
	yaw = wrapf(yaw - mouse_delta.x * radians_per_count, -PI, PI)
	pitch = clampf(pitch - mouse_delta.y * radians_per_count, -limit, limit)


## 感度の基本値に掛ける倍率。プレイヤーが設定した倍率に、のぞき込んでいる割合 (aim) だけ、のぞき込み中の倍率を重ねる。
## 拡大している間は、拡大した分 (zoom) だけ回りを遅くし、狙いやすさを保つ。
static func mouse_factor(aim: float, zoom: float) -> float:
	var ads: float = lerpf(1.0, UserSettings.ads_mouse_scale, aim)
	return UserSettings.mouse_scale * ads / lerpf(1.0, zoom, aim)


## 撃った反動。視点を degrees 度跳ね上げ、そのうち climb の割合は戻さずに向きそのものを上げる (自分でマウスを下げて戻す)。
## 残りは recovery_time で戻る。side 度だけ左右にも向きを変える (正なら右。戻らない)。
func add_recoil(degrees: float, recovery_time: float, climb: float = 0.0, side: float = 0.0) -> void:
	var kick: float = deg_to_rad(degrees)
	var limit: float = deg_to_rad(settings.max_pitch)
	pitch = clampf(pitch + kick * climb, -limit, limit)
	yaw = wrapf(yaw - deg_to_rad(side), -PI, PI)
	_recoil += kick * (1.0 - climb)
	_recoil_recovery_time = recovery_time


## ダメージを受ける。source は攻撃した相手 (分からなければ null)。この一撃で倒れたら true を返す。
func take_damage(amount: int, source: Node = null) -> bool:
	if health <= 0 or is_protected():
		return false
	if abilities:
		amount = maxi(roundi(amount * abilities.damage_taken_multiplier()), 1)
	var before: int = health
	health = maxi(health - amount, 0)
	if source != null:
		last_attacker = source
	# 相手に与えたダメージで、相手の ULT がたまる。
	var attacker: Player = source as Player
	if attacker and attacker != self and attacker.abilities:
		attacker.abilities.add_damage(before - health)
	if local:
		_hurt_sound.play()
	damaged.emit()
	if source is Node3D and source != self:
		attacked.emit(source)
	if health > 0:
		return false
	_go_down()
	return true


func _go_down() -> void:
	# 対戦用の体は、倒れたら弾にも他の人にも当たらない。
	if not _hitboxes.is_empty():
		collision_layer = 0
		for hitbox: Hitbox in _hitboxes:
			hitbox.collision_layer = 0
	died.emit()


## 通信: 部屋が決めた体力を反映する。減っていれば被弾の知らせを出し、0 になれば倒れる。
func apply_server_health(value: int) -> void:
	if value == health:
		return
	var was_alive: bool = health > 0
	var hurt: bool = value < health
	health = value
	if hurt and was_alive:
		if local:
			_hurt_sound.play()
		damaged.emit()
	if was_alive and health <= 0:
		_go_down()


## 通信: 届いた位置、向き、体の高さを映す。動きの計算はしない (simulate が false の体)。
func set_remote_pose(position_value: Vector3, yaw_value: float, pitch_value: float, height: float) -> void:
	global_position = position_value
	yaw = yaw_value
	pitch = pitch_value
	_previous_eye_height = _eye_height
	if not is_equal_approx(_shape.height, height):
		_shape.height = height
		_collision.position.y = height * 0.5
		_update_hitboxes()
	var crouch_amount: float = inverse_lerp(_stand_height, settings.crouch_height, height)
	_eye_height = lerpf(_stand_eye_height, _crouch_eye_height, crouch_amount)


## 通信: 部屋が、参加者から届いた向きにする。向きには反動を含むので、体の側の反動は消す。
func set_aim(yaw_value: float, pitch_value: float) -> void:
	yaw = yaw_value
	pitch = clampf(pitch_value, -deg_to_rad(settings.max_pitch), deg_to_rad(settings.max_pitch))
	_recoil = 0.0


## 画面の中心の上下の向き。見ている向きに、反動で跳ね上がった分を加える。
func aim_pitch() -> float:
	return minf(pitch + _recoil, deg_to_rad(settings.max_pitch))


## 弾が当たる部位。weak なら頭、そうでなければ胴。なければ null。
func hitbox(weak: bool) -> Hitbox:
	for box: Hitbox in _hitboxes:
		if box.is_weak_point == weak:
			return box
	return null


## 指定した位置と向きで生き返る。体力、姿勢、銃を初期の状態に戻す。対戦モードで使う。
func respawn(at: Transform3D, reserve: int) -> void:
	health = max_health
	protected_left = 0.0
	last_attacker = null
	global_position = at.origin
	yaw = at.basis.get_euler().y
	pitch = 0.0
	velocity = Vector3.ZERO
	_roll = 0.0
	_recoil = 0.0
	_mantle_left = 0.0
	is_sliding = false
	is_climbing = false
	is_aiming = false
	aim_amount = 0.0
	_dash_left = 0.0
	_jump_buffer_left = 0.0
	_ground_time = 0.0
	_tap_strafes_left = 0
	_previous_move = Vector2.ZERO
	_shape.height = _stand_height
	_collision.position.y = _stand_height * 0.5
	_eye_height = _stand_eye_height
	_previous_eye_height = _eye_height
	_step_offset = 0.0
	collision_layer = _body_layer
	for hitbox: Hitbox in _hitboxes:
		hitbox.collision_layer = HITBOX_LAYER
	_update_hitboxes()
	input.clear()
	weapon.reset_for_spawn(reserve)
	reset_physics_interpolation()


## 自分の撃った弾が当たらないようにする、自分の体と当たり判定。
func own_rids() -> Array[RID]:
	var rids: Array[RID] = [get_rid()]
	for hitbox: Hitbox in _hitboxes:
		rids.append(hitbox.get_rid())
	return rids


## 生き返った直後で、撃たれても体力が減らないなら true。
func is_protected() -> bool:
	return protected_left > 0.0


## 蹴られて押し飛ばされる。push は足す速さ (m/s)。
func push(amount: Vector3) -> void:
	if health <= 0 or is_protected():
		return
	velocity += amount
	_mantle_left = 0.0


## 対戦の技: direction (水平) へ、time 秒で distance (m) だけまっすぐ突進する。突進中は重力も操作も効かない。
func start_dash(direction: Vector3, distance: float, time: float) -> void:
	var flat: Vector3 = Vector3(direction.x, 0.0, direction.z)
	if flat.is_zero_approx() or time <= 0.0:
		return
	_dash_velocity = flat.normalized() * distance / time
	_dash_left = time
	_mantle_left = 0.0
	is_sliding = false
	is_climbing = false


func is_dashing() -> bool:
	return _dash_left > 0.0


## 突進している向き (水平、長さ1)。突進していなければ向いている向き。
func dash_direction() -> Vector3:
	if _dash_velocity.is_zero_approx():
		return Vector3.FORWARD.rotated(Vector3.UP, yaw)
	return _dash_velocity.normalized()


## 突進をやめる。勢いは走る速さまで落とす。
func stop_dash() -> void:
	if _dash_left <= 0.0:
		return
	_dash_left = 0.0
	velocity = _dash_velocity.limit_length(settings.sprint_speed)


func _process_dash(delta: float) -> void:
	velocity = _dash_velocity
	var start: Vector3 = global_position
	move_and_slide()
	_dash_left = maxf(_dash_left - delta, 0.0)
	if _dash_left <= 0.0:
		_dash_left = 0.01
		stop_dash()
	_update_eye(start, false, is_on_floor(), delta)


## 体力を回復する。最大を超える分は回復しない。実際に回復した量を返す。
func heal(amount: int) -> int:
	if health <= 0:
		return 0
	var healed: int = clampi(max_health - health, 0, amount)
	health += healed
	return healed


func eye_position() -> Vector3:
	return global_position + Vector3.UP * _eye_height


## 画面の中心の向き (長さ 1)。見ている向きに、反動で跳ね上がった分を加える。
func aim_direction() -> Vector3:
	return Basis.from_euler(Vector3(aim_pitch(), yaw, 0.0)) * Vector3.FORWARD


func body_center() -> Vector3:
	return _collision.global_position


## 今の体の高さ (m)。しゃがむと低くなる。
func body_height() -> float:
	return _shape.height


## 敵が狙う位置。体の中心、頭、足元の順。しゃがむと低くなる。
func aim_points() -> PackedVector3Array:
	return [
		body_center(),
		global_position + Vector3.UP * head_height(),
		global_position + Vector3.UP * 0.25,
	]


## 倒れた後。操作を受け付けず、止まって床に落ちる。
func _process_down(delta: float) -> void:
	is_sliding = false
	is_aiming = false
	is_climbing = false
	var horizontal: Vector3 = PlayerMotion.ground_velocity(
		Vector3(velocity.x, 0.0, velocity.z), Vector3.ZERO, 0.0, settings, delta
	)
	velocity = Vector3(horizontal.x, velocity.y - settings.gravity * delta, horizontal.z)
	move_and_slide()
	_previous_eye_height = _eye_height
	_eye_height = move_toward(_eye_height, DOWN_EYE_HEIGHT, _stand_eye_height / DOWN_TIME * delta)


func _target_speed() -> float:
	var speed: float = settings.sprint_speed if input.sprint else settings.walk_speed
	if is_crouching:
		speed = settings.crouch_speed
	if is_aiming:
		# のぞき込んでいる間は走れない。狙撃銃などは、さらに遅くなる。
		speed = minf(speed, settings.aim_speed * weapon.settings.ads_move_multiplier)
	if abilities:
		speed *= abilities.speed_multiplier()
	return speed * (character.speed_multiplier if character else 1.0)


## スライディングの開始と終了を判定し、開始時の加速を反映した水平速度を返す。
func _update_slide(horizontal: Vector3, grounded: bool, delta: float) -> Vector3:
	_slide_boost_wait = maxf(_slide_boost_wait - delta, 0.0)
	var speed: float = horizontal.length()
	if is_sliding:
		is_sliding = grounded and is_crouching and not is_aiming and speed > settings.slide_end_speed
		return horizontal
	# しゃがみキーを押したまま着地した場合も、勢いがあれば滑り始める。
	if not grounded or is_aiming or not input.crouch or speed < settings.slide_enter_speed:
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
		if not test_move(global_transform, direction * settings.wall_jump_reach, hit):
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


## 移動キーを押した瞬間なら true。止めていた向き、または逆の向きのキーが新しく入った。
func _is_fresh_move(move: Vector2) -> bool:
	var fresh_x: bool = absf(move.x) > 0.5 and signf(move.x) != signf(_previous_move.x)
	var fresh_y: bool = absf(move.y) > 0.5 and signf(move.y) != signf(_previous_move.y)
	return fresh_x or fresh_y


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
	var holding: bool = input.jump_held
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


func _update_crouch(delta: float) -> void:
	var missing_height: float = _stand_height - _shape.height
	# 頭上がふさがっている間は、キーを離しても立ち上がらない。
	is_crouching = input.crouch or (
		missing_height > 0.0 and test_move(global_transform, Vector3.UP * missing_height)
	)
	var target: float = settings.crouch_height if is_crouching else _stand_height
	if is_equal_approx(_shape.height, target):
		return
	var rate: float = (_stand_height - settings.crouch_height) / settings.crouch_time
	_shape.height = move_toward(_shape.height, target, rate * delta)
	_collision.position.y = _shape.height * 0.5
	_update_hitboxes()


## 弾が当たる部位を、しゃがみに合わせて動かす。頭は上端、胴は頭より下。
## 弾の当たり判定の大きさを、キャラクターに合わせる。形は体ごとに別の物にする (他の体の形を変えないため)。
func _scale_hitboxes() -> void:
	for hitbox: Hitbox in _hitboxes:
		var shape: CollisionShape3D = hitbox.get_child(0) as CollisionShape3D
		shape.shape = shape.shape.duplicate()
		if hitbox.is_weak_point:
			var head: SphereShape3D = shape.shape as SphereShape3D
			head.radius *= character.head_scale * character.body_scale if character else 1.0
		else:
			var body: CylinderShape3D = shape.shape as CylinderShape3D
			body.radius *= character.width_scale * character.body_scale if character else 1.0


## 頭の当たり判定の中心の高さ (足元から)。身長の倍率を掛け、しゃがむと下がる。
func head_height() -> float:
	return (_shape.height - HEAD_DROP) * (character.body_scale if character else 1.0)


func _update_hitboxes() -> void:
	var size: float = character.body_scale if character else 1.0
	for hitbox: Hitbox in _hitboxes:
		if hitbox.is_weak_point:
			hitbox.position.y = head_height()
		else:
			var body: CylinderShape3D = (hitbox.get_child(0) as CollisionShape3D).shape as CylinderShape3D
			body.height = (_shape.height - HEAD_DROP * 2.0) * size
			hitbox.position.y = body.height * 0.5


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
	_eye_height = lerpf(_stand_eye_height, _crouch_eye_height, crouch_amount) + _step_offset


func _update_camera() -> void:
	var eye: float = lerpf(
		_previous_eye_height, _eye_height, Engine.get_physics_interpolation_fraction()
	)
	_camera.global_position = (
		get_global_transform_interpolated().origin + Vector3.UP * eye
	)
	var view_pitch: float = minf(pitch + _recoil, deg_to_rad(settings.max_pitch))
	_camera.global_rotation = Vector3(view_pitch, yaw, _roll)
	# 拡大率から視野角を求める。視野角の比ではなく、tan の比が見える大きさの比になる。
	var zoom: float = lerpf(1.0, weapon.settings.ads_zoom, aim_amount)
	_camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(_base_fov) * 0.5) / zoom))
