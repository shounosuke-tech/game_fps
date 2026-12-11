class_name WeaponState
extends RefCounted
## 残弾、予備の弾、連射間隔、リロードの管理だけを行う。ノードに依存しない。

signal reload_finished

enum FireResult { NONE, FIRED, EMPTY }

## 撃てるまでの残りが、これ以下なら撃てる (秒)。足し引きの誤差を吸収する
const COOLDOWN_EPSILON: float = 0.0001

var ammo: int
## 予備の弾。リロードすると、ここから弾倉へ移る。
var reserve: int
var reload_left: float = 0.0
## これまでに撃った数。弾のばらつきの乱数の種に使い、部屋と参加者で同じ散り方にする
var shots_fired: int = 0
## 熱 (0〜1)。熱で撃つ銃だけが使う
var heat: float = 0.0
## 熱くなりすぎて、冷めるまで撃てない間 true
var overheated: bool = false
## 刃の回る速さ (0〜1)。刃の銃だけが使う。連射の速さが変わる
var spin: float = 0.0

var _settings: WeaponSettings
var _cooldown: float = 0.0
var _buffer_left: float = -1.0
var _reload_total: float = 1.0
## 最後に撃ってからの時間 (秒)。熱が冷め始めるのを決める
var _since_shot: float = 0.0


func _init(settings: WeaponSettings) -> void:
	_settings = settings
	ammo = settings.magazine_size
	reserve = settings.start_reserve


func is_reloading() -> bool:
	return reload_left > 0.0


## リロードの進み具合を 0〜1 で返す。
func reload_progress() -> float:
	return 1.0 - reload_left / _reload_total if is_reloading() else 0.0


## 予備の弾を足す。上限を超える分は足さない。実際に足した数を返す。
func add_reserve(amount: int) -> int:
	var added: int = clampi(_settings.max_reserve - reserve, 0, amount)
	reserve += added
	return added


func request_fire() -> void:
	_buffer_left = _settings.fire_buffer_time


## 次に撃てるまでを、少なくとも seconds 秒にする (持ち替えた直後など)。
func delay(seconds: float) -> void:
	_cooldown = maxf(_cooldown, seconds)


## リロードをやめる (持ち替えたとき)。込めた分は戻らない。
func cancel_reload() -> void:
	reload_left = 0.0


## リロードを始められたら true を返す。time_multiplier はリロードの時間に掛ける倍率 (対戦の技)。
func start_reload(time_multiplier: float = 1.0) -> bool:
	if _settings.uses_heat() or is_reloading() or ammo >= _settings.magazine_size or reserve <= 0:
		return false
	_reload_total = _settings.reload_time
	if ammo == 0 and not _settings.reload_one_by_one:
		_reload_total += _settings.empty_reload_extra
	_reload_total *= time_multiplier
	reload_left = _reload_total
	_buffer_left = -1.0
	return true


## 時間を進め、この瞬間に発射したかどうかを返す。
## held が true なら、押しっぱなし (連射の銃) として、弾がある限り撃ち続ける。
func advance(delta: float, held: bool = false) -> FireResult:
	# 撃てるまでの残り。連射の間隔が更新の間隔で割り切れなくても速さが変わらないよう、1回分の端数は持ち越す。
	_cooldown -= delta
	_advance_heat(delta)
	_advance_spin(delta, held)
	# 1発ずつ込める銃は、弾が残っていれば、撃とうとした時点で込めるのをやめる。
	if _settings.reload_one_by_one and is_reloading() and (_buffer_left >= 0.0 or held) and ammo > 0:
		reload_left = 0.0
	if is_reloading():
		reload_left = maxf(reload_left - delta, 0.0)
		if not is_reloading():
			var moved: int = mini(_settings.magazine_size - ammo, reserve)
			if _settings.reload_one_by_one:
				moved = mini(moved, 1)
			ammo += moved
			reserve -= moved
			if _settings.reload_one_by_one and ammo < _settings.magazine_size and reserve > 0:
				reload_left = _reload_total
			else:
				reload_finished.emit()
	var result: FireResult = FireResult.NONE
	var wants: bool = _buffer_left >= 0.0 or (held and ammo > 0)
	if wants and not is_reloading() and _cooldown <= COOLDOWN_EPSILON:
		_buffer_left = -1.0
		if _settings.uses_heat() and overheated:
			return FireResult.NONE
		if _settings.uses_heat() or ammo > 0:
			if _settings.uses_heat():
				_add_heat()
			else:
				ammo -= 1
			shots_fired += 1
			# 撃ち続けているときだけ端数を持ち越す。しばらく撃っていなければ持ち越さない。
			var carry: float = _cooldown if _cooldown > -delta else 0.0
			_cooldown = carry + 1.0 / fire_rate()
			result = FireResult.FIRED
		else:
			result = FireResult.EMPTY
	_buffer_left = maxf(_buffer_left - delta, -1.0)
	return result


## 今の1秒間に撃てる数。刃の銃は、刃の速さで変わる。
func fire_rate() -> float:
	if not _settings.uses_spin():
		return _settings.shots_per_second
	return _settings.shots_per_second * lerpf(_settings.spin_start_rate, 1.0, spin)


func get_settings() -> WeaponSettings:
	return _settings


## 押している間は刃を回し、離すと止める。リロード中と弾がないときも止まっていく。
func _advance_spin(delta: float, held: bool) -> void:
	if not _settings.uses_spin():
		return
	if held and ammo > 0 and not is_reloading():
		spin = minf(spin + delta / _settings.spin_up_time, 1.0)
	else:
		spin = maxf(spin - delta / _settings.spin_down_time, 0.0)


## 熱を冷ます。熱くなりすぎた後は、熱がなくなるまで撃てない。
func _advance_heat(delta: float) -> void:
	if not _settings.uses_heat():
		return
	_since_shot += delta
	if overheated:
		heat = maxf(heat - _settings.overheat_cool_per_second * delta, 0.0)
		overheated = heat > 0.0
	elif _since_shot >= _settings.heat_cool_delay:
		heat = maxf(heat - _settings.heat_cool_per_second * delta, 0.0)


func _add_heat() -> void:
	_since_shot = 0.0
	heat = minf(heat + _settings.heat_per_shot, 1.0)
	if heat >= 1.0 - COOLDOWN_EPSILON:
		heat = 1.0
		overheated = true
