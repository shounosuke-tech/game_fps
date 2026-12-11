class_name EnemyModel
extends ToonFigure
## 1人用の敵の立体の体。骨組みは ToonFigure で組み立て、姿勢は BodyPose で計算する。
## GUARD: 腕に銃を付けた警備兵 (撃つ敵)。THUG: 右腕を機械にした改造チンピラ (殴る敵)。
## 予備動作は避けるための合図なので、遠くからでも分かる大きな構えにする。

enum Look { GUARD, THUG }

const HURT_TIME: float = 0.12
## 倒れるのにかかる時間 (秒)
const DOWN_TIME: float = 0.4
## 向きを変える速さ (ラジアン/秒)
const TURN_SPEED: float = 10.0
## 撃った反動、殴る腕を振り下ろす時間 (秒)
const ATTACK_TIME: float = 0.15
## 予備動作のうち、構え終わるまでの割合。残りは構えたまま止める
const RAISE_PART: float = 0.4

## 警備兵の手の位置 (肩の高さの中心から、前が -z)。[右手, 左手]。下ろした構えと、狙った構え
const GUARD_REST: Array[Vector3] = [Vector3(0.2, -0.3, -0.2), Vector3(-0.22, -0.42, 0.02)]
const GUARD_AIM: Array[Vector3] = [Vector3(0.1, -0.02, -0.52), Vector3(0.0, -0.08, -0.36)]
## チンピラの手の位置。下ろした構え、振り上げた構え、振り下ろした構え
const THUG_REST: Array[Vector3] = [Vector3(0.26, -0.45, -0.08), Vector3(-0.24, -0.42, 0.0)]
const THUG_RAISE: Array[Vector3] = [Vector3(0.18, 0.42, 0.1), Vector3(-0.15, -0.1, -0.3)]
const THUG_SLAM: Array[Vector3] = [Vector3(0.12, -0.45, -0.5), Vector3(-0.2, -0.3, -0.2)]
## チンピラの前かがみ (しゃがみの割合)
const THUG_HUNCH: float = 0.35

@export var look: Look = Look.GUARD
## 身長、横幅、頭の大きさの倍率 (見た目だけ。当たり判定は敵のシーンの Head と Body で決める)
@export var body_scale: float = 1.0
@export var width_scale: float = 1.0
@export var head_scale: float = 1.0

## 向いている左右の向き (ラジアン。Player.yaw と同じ向きの決め方)
var yaw: float = 0.0

var _enemy: Enemy
var _hurt_left: float = 0.0
var _down_time: float = 0.0
var _attack_left: float = 0.0
## 警備兵の目の光。予備動作の間、大きくして合図にする
var _eye_light: Node3D


func _ready() -> void:
	_enemy = owner as Enemy
	_build()
	yaw = _enemy.global_rotation.y
	_last_position = _enemy.global_position


## 撃たれた瞬間に赤く光る。
func show_hurt() -> void:
	_hurt_left = HURT_TIME


## 撃った、殴った瞬間の動き。
func show_attack() -> void:
	_attack_left = ATTACK_TIME


func _process(delta: float) -> void:
	if _enemy.brain == null:
		return
	var alive: bool = _enemy.health > 0
	_hurt_left = maxf(_hurt_left - delta, 0.0)
	_attack_left = maxf(_attack_left - delta, 0.0)
	_set_flash(1.0 if _hurt_left > 0.0 else 0.0)
	_advance_walk(_enemy.global_position, delta, alive)
	_down_time = 0.0 if alive else _down_time + delta
	var state: EnemyBrain.State = _enemy.brain.state
	var target: Vector3 = _enemy.target_position()
	var to_target: Vector3 = target - _enemy.global_position
	# 向き: 気付いた後は相手を向く。追う間は進む向きを向く。
	var facing: Vector3 = Vector3.ZERO
	var moving: Vector3 = Vector3(_enemy.velocity.x, 0.0, _enemy.velocity.z)
	if state == EnemyBrain.State.CHASE and moving.length() > 0.3:
		facing = moving
	elif state != EnemyBrain.State.IDLE:
		facing = to_target
	elif moving.length() > 0.3:
		facing = moving
	facing.y = 0.0
	if alive and facing.length() > 0.01:
		yaw = rotate_toward(yaw, atan2(-facing.x, -facing.z), TURN_SPEED * delta)
	# 上下の向き: 相手を見ているときは、相手の胴を向く。
	var flat: float = Vector2(to_target.x, to_target.z).length()
	var aiming: bool = alive and state != EnemyBrain.State.IDLE
	var shoulder_y: float = _enemy.head_height() - BodyPose.NECK - BodyPose.SHOULDER_DROP
	pose.pitch = atan2(to_target.y - shoulder_y, maxf(flat, 0.5)) if aiming else 0.0
	pose.head_height = _enemy.head_height() / body_scale
	pose.crouch = THUG_HUNCH if look == Look.THUG else 0.0
	pose.down = _down_time / DOWN_TIME
	var windup: float = 0.0
	if state == EnemyBrain.State.WINDUP:
		windup = 1.0 - _enemy.brain.time_left() / maxf(_enemy.settings.windup_time, 0.01)
	pose.custom_hands = _hands(state, windup, alive)
	pose.recoil = _attack_left / ATTACK_TIME if look == Look.GUARD else 0.0
	pose.solve()
	# 体 (敵のノード) が回して置かれていても、世界での向きに合わせる。
	_apply_pose(yaw - _enemy.global_rotation.y, body_scale, width_scale, head_scale)
	if _eye_light:
		var glow: float = 1.0 + 0.8 * smoothstep(0.0, RAISE_PART, windup)
		_eye_light.scale = Vector3(glow, glow, 1.0)


## 状態に合わせた手の位置。windup は予備動作の進み具合 (0〜1)。
func _hands(state: EnemyBrain.State, windup: float, alive: bool) -> Array[Vector3]:
	var raise: float = smoothstep(0.0, RAISE_PART, windup)
	if look == Look.GUARD:
		var aim: float = raise if state == EnemyBrain.State.WINDUP else (1.0 if state == EnemyBrain.State.RECOVER and alive else 0.0)
		return _blend(GUARD_REST, GUARD_AIM, aim)
	match state:
		EnemyBrain.State.WINDUP:
			return _blend(THUG_REST, THUG_RAISE, raise)
		EnemyBrain.State.RECOVER:
			if not alive:
				return _blend(THUG_REST, THUG_REST, 0.0)
			# 振り下ろした腕は、硬直の間 (撃ち返す機会) そのまま止める。
			return _blend(THUG_RAISE, THUG_SLAM, 1.0 - _attack_left / ATTACK_TIME)
	return _blend(THUG_REST, THUG_REST, 0.0)


func _blend(from: Array[Vector3], to: Array[Vector3], amount: float) -> Array[Vector3]:
	return [from[0].lerp(to[0], amount), from[1].lerp(to[1], amount)]


# --- 組み立て -----------------------------------------------------------


func _build() -> void:
	var chest: float = BodyPose.TORSO * 0.55
	match look:
		Look.GUARD:
			# 警備兵: 紺の防護服、金属の胸当てと肩当て、ヘルメットに赤く光る一つ目、右腕の銃。
			_build_body("navy", "navy", "black", "black", "navy")
			_part(_head, "black", Vector3(0.0, 0.02, 0.0), Vector3(0.3, 0.3, 0.3))
			_part(_head, "metal", Vector3(0.0, 0.0, -0.152), Vector3(0.26, 0.09, 0.01))
			_eye_light = _part(_head, "glow_red", Vector3(0.0, 0.0, -0.16), Vector3(0.06, 0.05, 0.01))
			_part(_torso, "metal", Vector3(0.0, chest, -0.12), Vector3(0.36, 0.3, 0.03))
			for x: float in [-0.26, 0.26]:
				_part(_arms, "metal", Vector3(x, 0.04, 0.0), Vector3(0.14, 0.1, 0.18))
			for knee: Node3D in _knees:
				_part(knee, "metal", Vector3(0.0, -0.03, -0.08), Vector3(0.12, 0.1, 0.03))
			var hand: Node3D = _arm_parts[0][2]
			_part(hand, "metal", Vector3(0.0, 0.03, -0.1), Vector3(0.11, 0.11, 0.3))
			_part(hand, "glow_red", Vector3(0.0, 0.03, -0.255), Vector3(0.05, 0.05, 0.01))
		Look.THUG:
			# 改造チンピラ: 赤いタンクトップ、むき出しの腕、銀の大きな機械の右腕と肩当て、光るゴーグル、背中の管。
			_build_body("red", "black", "skin", "black", "skin")
			(_arm_parts[1][0] as MeshInstance3D).mesh.material = _material("skin")
			for i: int in 2:
				var part: MeshInstance3D = _arm_parts[0][i]
				(part.mesh as BoxMesh).size = Vector3(0.14, 0.14, 1.0)
				part.mesh.material = _material("chrome")
			var fist: MeshInstance3D = _arm_parts[0][2]
			(fist.mesh as BoxMesh).size = Vector3(0.16, 0.16, 0.16)
			fist.mesh.material = _material("chrome")
			_part(_arms, "chrome", Vector3(0.28, 0.05, 0.0), Vector3(0.2, 0.14, 0.22))
			_part(_head, "glow_magenta", Vector3(0.0, 0.03, -0.11), Vector3(0.22, 0.05, 0.03))
			_part(_head, "black", Vector3(0.0, 0.03, 0.0), Vector3(0.23, 0.04, 0.24))
			for x: float in [-0.08, 0.08]:
				_part(_torso, "black", Vector3(x, chest + 0.12, 0.13), Vector3(0.04, 0.32, 0.04))
