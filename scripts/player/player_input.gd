class_name PlayerInput
extends RefCounted
## プレイヤーの体を動かす入力。人ならキーボードとマウス、ボットなら AI が中身を決める。
## 体 (Player) と銃 (Weapon) は、この中身だけを見て動く。

## 持ち替えの操作がない
const SELECT_NONE: int = -2

## 移動 (x: 右が正、y: 後ろが正)。長さは 1 まで
var move: Vector2 = Vector2.ZERO
var jump_held: bool = false
var sprint: bool = false
var crouch: bool = false
var aim: bool = false
## 撃つボタンを押し続けているか (連射の銃で使う)
var shoot_held: bool = false
## 押した瞬間の入力。使った側が consume_presses で消す。
var jump_pressed: bool = false
var shoot_pressed: bool = false
var reload_pressed: bool = false
var interact_pressed: bool = false
## 対戦のスキルと ULT を使う
var skill_pressed: bool = false
var ult_pressed: bool = false
## 持ち替える枠 (0、1)。Loadout.HOLSTERED ならしまう。SELECT_NONE なら操作なし
var select: int = SELECT_NONE
## ホイールで前進した。ホイールは押しっぱなしにできないので、次の1回の更新だけ前へ進む。
var forward_pulse: bool = false
## ホイールでジャンプした。次の1回の更新だけ、ジャンプを押したことにする。
var jump_pulse: bool = false


## キーボードとマウスの、押し続けている入力を読む。物理の更新ごとに呼ぶ。
func read_local() -> void:
	# 前進は2つ目の割り当て (ホイールなど) でもできる。
	var forward: float = maxf(Input.get_action_strength("move_forward"), Input.get_action_strength("move_forward_alt"))
	if forward_pulse:
		forward = 1.0
		forward_pulse = false
	move = Vector2(
		Input.get_axis("move_left", "move_right"), Input.get_action_strength("move_back") - forward
	).limit_length(1.0)
	# ジャンプも2つ目の割り当て (ホイールなど) でできる。
	jump_held = Input.is_action_pressed("jump") or Input.is_action_pressed("jump_alt") or jump_pulse
	jump_pressed = Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("jump_alt") or jump_pulse
	jump_pulse = false
	sprint = Input.is_action_pressed("sprint")
	crouch = Input.is_action_pressed("crouch")
	aim = Input.is_action_pressed("aim")
	# 押したことは、メニューなどが使わなかったクリックだけで受け取る (体の _unhandled_input)。離したことはここで見る。
	shoot_held = shoot_held and Input.is_action_pressed("shoot")


## 押した瞬間の入力を消す。体と銃が使い終わった後に呼ぶ。
func consume_presses() -> void:
	jump_pressed = false
	shoot_pressed = false
	reload_pressed = false
	interact_pressed = false
	skill_pressed = false
	ult_pressed = false
	select = SELECT_NONE


## すべて離した状態にする。
func clear() -> void:
	move = Vector2.ZERO
	forward_pulse = false
	jump_pulse = false
	jump_held = false
	sprint = false
	crouch = false
	aim = false
	shoot_held = false
	consume_presses()
