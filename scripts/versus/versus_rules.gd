class_name VersusRules
extends RefCounted
## 個人戦の決まり (得点、時間、順位、復活地点の選び方)。ノードに依存しない。
## 参加者は 0 から始まる番号で区別する。

var settings: VersusSettings
## 残り時間 (秒)
var time_left: float
var finished: bool = false

var _scores: Array[int] = []


func _init(versus_settings: VersusSettings) -> void:
	settings = versus_settings
	time_left = settings.time_limit


## 参加者を加え、その番号を返す。
func add_player() -> int:
	_scores.append(0)
	return _scores.size() - 1


func player_count() -> int:
	return _scores.size()


func score(id: int) -> int:
	return _scores[id]


## 時間を進める。試合が終わったら true を返す。
func advance(delta: float) -> bool:
	if finished:
		return true
	time_left = maxf(time_left - delta, 0.0)
	if time_left <= 0.0:
		finished = true
	return finished


## 倒した記録をつける。killer が -1 (誰でもない) か victim 自身なら、victim を -1 点にする。
func on_kill(killer: int, victim: int) -> void:
	if finished:
		return
	if killer < 0 or killer == victim:
		_scores[victim] -= 1
		return
	_scores[killer] += 1
	if _scores[killer] >= settings.score_limit:
		finished = true


## 得点の高い順に並べた番号。同点なら番号の小さい順。
func ranking() -> Array[int]:
	var order: Array[int] = []
	for id: int in _scores.size():
		order.append(id)
	order.sort_custom(func(a: int, b: int) -> bool:
		return _scores[a] > _scores[b] or (_scores[a] == _scores[b] and a < b)
	)
	return order


## 順位 (1 から)。同点なら同じ順位。
func rank_of(id: int) -> int:
	var rank: int = 1
	for other: int in _scores.size():
		if _scores[other] > _scores[id]:
			rank += 1
	return rank


## 他の人からいちばん遠い復活地点を選ぶ。遠さは、いちばん近い人までの距離で比べる。
## 他に誰もいなければ、random で選ぶ。
static func choose_spawn(spawns: Array[Vector3], others: Array[Vector3], random: RandomNumberGenerator) -> int:
	if others.is_empty():
		return random.randi_range(0, spawns.size() - 1)
	var best: int = 0
	var best_distance: float = -1.0
	for i: int in spawns.size():
		var nearest: float = INF
		for other: Vector3 in others:
			nearest = minf(nearest, spawns[i].distance_to(other))
		if nearest > best_distance:
			best_distance = nearest
			best = i
	return best
