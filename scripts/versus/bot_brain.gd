class_name BotBrain
extends RefCounted
## ボットの判断 (歩き回る、撃ち合う、見失った相手を探す)。ノードに依存しない。

enum State { ROAM, FIGHT, SEARCH }

var settings: BotSettings
var state: State = State.ROAM
## 横歩きの向き (-1: 左、1: 右)
var strafe: float = 1.0
## 狙いのずれ (x: 左右、y: 上下。ラジアン)
var aim_offset: Vector2 = Vector2.ZERO

var _random: RandomNumberGenerator
var _seen_time: float = 0.0
var _unseen_time: float = 0.0
var _strafe_left: float = 0.0
var _offset_left: float = 0.0


func _init(bot_settings: BotSettings, random: RandomNumberGenerator) -> void:
	settings = bot_settings
	_random = random


## 判断を進める。sees は相手が見えているか。
func advance(delta: float, sees: bool) -> void:
	_strafe_left -= delta
	if _strafe_left <= 0.0:
		_strafe_left = _random.randf_range(settings.strafe_time_min, settings.strafe_time_max)
		strafe = -strafe if _random.randf() < 0.7 else strafe
	_offset_left -= delta
	if _offset_left <= 0.0:
		_offset_left = settings.aim_error_interval
		var error: float = deg_to_rad(settings.aim_error)
		aim_offset = Vector2(_random.randf_range(-error, error), _random.randf_range(-error, error) * 0.5)
	if sees:
		state = State.FIGHT
		_seen_time += delta
		_unseen_time = 0.0
		return
	_seen_time = 0.0
	if state == State.FIGHT:
		_unseen_time += delta
		if _unseen_time >= settings.lose_time:
			state = State.SEARCH


## 撃ち始めてよいか。見つけてから反応の時間がたっていれば true。
func can_fire() -> bool:
	return state == State.FIGHT and _seen_time >= settings.reaction_time


## 攻撃を受けたとき、相手の来た方へ探しに行く。
func alert() -> void:
	if state != State.FIGHT:
		state = State.SEARCH


## 探していた場所に着いたら、歩き回りに戻る。
func finish_search() -> void:
	if state == State.SEARCH:
		state = State.ROAM


## current の向きを target へ、最大 max_step (ラジアン) だけ近づける。
static func turn_toward(current: float, target: float, max_step: float) -> float:
	var difference: float = wrapf(target - current, -PI, PI)
	return wrapf(current + clampf(difference, -max_step, max_step), -PI, PI)
