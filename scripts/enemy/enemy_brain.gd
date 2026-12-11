class_name EnemyBrain
extends RefCounted
## 敵の状態遷移だけを行う。ノードに依存しない。

enum State { IDLE, NOTICE, CHASE, WINDUP, RECOVER }
enum Event { NONE, NOTICED, WINDUP_STARTED, FIRED, LOST }

var state: State = State.IDLE

var _settings: EnemySettings
var _time_left: float = 0.0
var _unseen_time: float = 0.0


func _init(settings: EnemySettings) -> void:
	_settings = settings


## 今の状態が終わるまでの残り時間 (秒)。予備動作の進み具合を絵に出すため。
func time_left() -> float:
	return maxf(_time_left, 0.0)


## 撃たれたときなど、見えていなくても気付かせる。気付いた瞬間なら true を返す。
func alert() -> bool:
	_unseen_time = 0.0
	if state != State.IDLE:
		return false
	_enter(State.NOTICE, _settings.notice_time)
	return true


## 時間を進め、この瞬間に起きたことを返す。can_shoot は、障害物に当たらずに撃てるなら true。
func advance(
	delta: float, sees_player: bool, distance: float, can_shoot: bool = true
) -> Event:
	_time_left -= delta
	_unseen_time = 0.0 if sees_player else _unseen_time + delta
	match state:
		State.IDLE:
			if sees_player and distance <= _settings.sight_range:
				alert()
				return Event.NOTICED
		State.CHASE:
			if sees_player and can_shoot and distance <= _settings.attack_range:
				_enter(State.WINDUP, _settings.windup_time)
				return Event.WINDUP_STARTED
			if _unseen_time >= _settings.lose_time:
				_enter(State.IDLE, 0.0)
				return Event.LOST
		State.WINDUP:
			if _time_left <= 0.0:
				_enter(State.RECOVER, _settings.recover_time)
				return Event.FIRED
		State.NOTICE, State.RECOVER:
			if _time_left <= 0.0:
				_enter(State.CHASE, 0.0)
	return Event.NONE


func _enter(next: State, duration: float) -> void:
	state = next
	_time_left = duration
