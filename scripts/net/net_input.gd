class_name NetInput
extends RefCounted
## 参加者が部屋へ送る、1回の物理の更新分の入力。送りやすいよう配列にする。
## 中身: [番号, 左右, 前後, ボタン, 左右の向き, 上下の向き, 見ていた時刻]

const JUMP_HELD: int = 1
const JUMP_PRESSED: int = 2
const SPRINT: int = 4
const CROUCH: int = 8
const AIM: int = 16
const SHOOT: int = 32
const RELOAD: int = 64
const SHOOT_HELD: int = 128
const INTERACT: int = 256
## 持ち替えの操作は、ボタンのこの位置から2ビットに入れる (PlayerInput.select に 2 を足した値)
const SELECT_SHIFT: int = 9
## 対戦のスキルと ULT (持ち替えの2ビットの後)
const SKILL: int = 2048
const ULT: int = 4096
const SIZE: int = 7


## pitch は反動を含めた、画面の中心の上下の向き。view_time は、見ていた他の人の体の時刻 (部屋の時計)。
static func encode(seq: int, input: PlayerInput, yaw: float, pitch: float, view_time: float) -> Array:
	var flags: int = 0
	if input.jump_held:
		flags |= JUMP_HELD
	if input.jump_pressed:
		flags |= JUMP_PRESSED
	if input.sprint:
		flags |= SPRINT
	if input.crouch:
		flags |= CROUCH
	if input.aim:
		flags |= AIM
	if input.shoot_pressed:
		flags |= SHOOT
	if input.reload_pressed:
		flags |= RELOAD
	if input.shoot_held:
		flags |= SHOOT_HELD
	if input.interact_pressed:
		flags |= INTERACT
	if input.skill_pressed:
		flags |= SKILL
	if input.ult_pressed:
		flags |= ULT
	flags |= (input.select - PlayerInput.SELECT_NONE) << SELECT_SHIFT
	return [seq, input.move.x, input.move.y, flags, yaw, pitch, view_time]


## 通信で届いた物が、入力の形をしているか。
static func is_valid(packet: Variant) -> bool:
	if typeof(packet) != TYPE_ARRAY or (packet as Array).size() != SIZE:
		return false
	for value: Variant in packet:
		if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
			return false
	var move: Vector2 = Vector2(packet[1], packet[2])
	return is_finite(move.x) and is_finite(move.y) and is_finite(float(packet[4])) and is_finite(float(packet[5]))


static func seq_of(packet: Array) -> int:
	return int(packet[0])


static func yaw_of(packet: Array) -> float:
	return float(packet[4])


static func pitch_of(packet: Array) -> float:
	return float(packet[5])


static func view_time_of(packet: Array) -> float:
	return float(packet[6])


## 入力を体へ渡す。移動の長さは 1 まで抑える。
static func apply(packet: Array, input: PlayerInput) -> void:
	var flags: int = int(packet[3])
	input.move = Vector2(float(packet[1]), float(packet[2])).limit_length(1.0)
	input.jump_held = flags & JUMP_HELD != 0
	input.jump_pressed = flags & JUMP_PRESSED != 0
	input.sprint = flags & SPRINT != 0
	input.crouch = flags & CROUCH != 0
	input.aim = flags & AIM != 0
	input.shoot_pressed = flags & SHOOT != 0
	input.reload_pressed = flags & RELOAD != 0
	input.shoot_held = flags & SHOOT_HELD != 0
	input.interact_pressed = flags & INTERACT != 0
	input.skill_pressed = flags & SKILL != 0
	input.ult_pressed = flags & ULT != 0
	input.select = ((flags >> SELECT_SHIFT) & 0b11) + PlayerInput.SELECT_NONE
