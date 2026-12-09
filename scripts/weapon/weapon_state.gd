class_name WeaponState
extends RefCounted
## 残弾、予備の弾、連射間隔、リロードの管理だけを行う。ノードに依存しない。

signal reload_finished

enum FireResult { NONE, FIRED, EMPTY }

var ammo: int
## 予備の弾。リロードすると、ここから弾倉へ移る。
var reserve: int
var reload_left: float = 0.0

var _settings: WeaponSettings
var _cooldown: float = 0.0
var _buffer_left: float = -1.0


func _init(settings: WeaponSettings) -> void:
	_settings = settings
	ammo = settings.magazine_size
	reserve = settings.start_reserve


func is_reloading() -> bool:
	return reload_left > 0.0


## リロードの進み具合を 0〜1 で返す。
func reload_progress() -> float:
	return 1.0 - reload_left / _settings.reload_time if is_reloading() else 0.0


## 予備の弾を足す。上限を超える分は足さない。実際に足した数を返す。
func add_reserve(amount: int) -> int:
	var added: int = clampi(_settings.max_reserve - reserve, 0, amount)
	reserve += added
	return added


func request_fire() -> void:
	_buffer_left = _settings.fire_buffer_time


## リロードを始められたら true を返す。
func start_reload() -> bool:
	if is_reloading() or ammo >= _settings.magazine_size or reserve <= 0:
		return false
	reload_left = _settings.reload_time
	_buffer_left = -1.0
	return true


## 時間を進め、この瞬間に発射したかどうかを返す。
func advance(delta: float) -> FireResult:
	_cooldown = maxf(_cooldown - delta, 0.0)
	if is_reloading():
		reload_left = maxf(reload_left - delta, 0.0)
		if not is_reloading():
			var moved: int = mini(_settings.magazine_size - ammo, reserve)
			ammo += moved
			reserve -= moved
			reload_finished.emit()
	var result: FireResult = FireResult.NONE
	if _buffer_left >= 0.0 and not is_reloading() and is_zero_approx(_cooldown):
		_buffer_left = -1.0
		if ammo > 0:
			ammo -= 1
			_cooldown = 1.0 / _settings.shots_per_second
			result = FireResult.FIRED
		else:
			result = FireResult.EMPTY
	_buffer_left = maxf(_buffer_left - delta, -1.0)
	return result
