class_name PoseHistory
extends RefCounted
## 1人分の体の位置の記録。時刻を指定すると、その時点の位置を前後の記録から求める。
## 部屋は弾の判定の巻き戻しに、参加者は他の人の体をなめらかに映すのに使う。

## 記録を残す長さ (秒)
const KEEP_TIME: float = 1.0

## 1つの記録。life は生き返るたびに増える番号で、違う命の記録の間は補間しない。
class Pose:
	var time: float
	var position: Vector3
	var yaw: float
	var pitch: float
	var height: float
	var alive: bool
	var life: int

	func _init(t: float, p: Vector3, y: float, pi: float, h: float, a: bool, l: int) -> void:
		time = t
		position = p
		yaw = y
		pitch = pi
		height = h
		alive = a
		life = l


var _poses: Array[Pose] = []


func add(pose: Pose) -> void:
	# 遅れて届いた古い記録は捨てる。
	if not _poses.is_empty() and pose.time <= _poses[-1].time:
		return
	_poses.append(pose)
	while _poses.size() > 2 and _poses[0].time < pose.time - KEEP_TIME:
		_poses.pop_front()


func clear() -> void:
	_poses.clear()


func is_empty() -> bool:
	return _poses.is_empty()


func latest() -> Pose:
	return _poses[-1] if not _poses.is_empty() else null


## time の時点の位置。記録より前なら最初、後なら最後の記録を返す。
func sample(time: float) -> Pose:
	if _poses.is_empty():
		return null
	if time <= _poses[0].time:
		return _poses[0]
	for i: int in range(1, _poses.size()):
		var b: Pose = _poses[i]
		if b.time < time:
			continue
		var a: Pose = _poses[i - 1]
		if a.life != b.life:
			return b
		var t: float = inverse_lerp(a.time, b.time, time)
		return Pose.new(
			time, a.position.lerp(b.position, t), lerp_angle(a.yaw, b.yaw, t),
			lerpf(a.pitch, b.pitch, t), lerpf(a.height, b.height, t), a.alive and b.alive, b.life
		)
	return _poses[-1]
