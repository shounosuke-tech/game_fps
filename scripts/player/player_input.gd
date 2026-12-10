class_name PlayerInput
extends RefCounted
## プレイヤーの体を動かす入力。人ならキーボードとマウス、ボットなら AI が中身を決める。
## 体 (Player) と銃 (Weapon) は、この中身だけを見て動く。

## 移動 (x: 右が正、y: 後ろが正)。長さは 1 まで
var move: Vector2 = Vector2.ZERO
var jump_held: bool = false
var sprint: bool = false
var crouch: bool = false
var aim: bool = false
## リーン (-1: 左、1: 右)
var lean: float = 0.0
## 押した瞬間の入力。使った側が consume_presses で消す。
var jump_pressed: bool = false
var shoot_pressed: bool = false
var reload_pressed: bool = false


## キーボードとマウスの、押し続けている入力を読む。物理の更新ごとに呼ぶ。
func read_local() -> void:
	move = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	jump_held = Input.is_action_pressed("jump")
	jump_pressed = Input.is_action_just_pressed("jump")
	sprint = Input.is_action_pressed("sprint")
	crouch = Input.is_action_pressed("crouch")
	aim = Input.is_action_pressed("aim")
	lean = Input.get_axis("lean_left", "lean_right")


## 押した瞬間の入力を消す。体と銃が使い終わった後に呼ぶ。
func consume_presses() -> void:
	jump_pressed = false
	shoot_pressed = false
	reload_pressed = false


## すべて離した状態にする。
func clear() -> void:
	move = Vector2.ZERO
	jump_held = false
	sprint = false
	crouch = false
	aim = false
	lean = 0.0
	consume_presses()
