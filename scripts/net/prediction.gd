class_name Prediction
extends RefCounted
## 参加者が、自分の体を先に動かした記録。部屋の計算と比べて、ずれが大きければ直す量を出す。

## 入力の番号ごとの、その入力で動いた後の位置
var _positions: Dictionary[int, Vector3] = {}


func record(seq: int, position: Vector3) -> void:
	_positions[seq] = position


func clear() -> void:
	_positions.clear()


func size() -> int:
	return _positions.size()


## 部屋が seq 番の入力まで使った位置が server_position のとき、直す量を返す。
## ずれが threshold 以下なら 0。直したら、それより後の記録も同じだけずらす。
func correction(seq: int, server_position: Vector3, threshold: float) -> Vector3:
	if not _positions.has(seq):
		return Vector3.ZERO
	var error: Vector3 = server_position - _positions[seq]
	for old: int in _positions.keys():
		if old <= seq:
			_positions.erase(old)
	if error.length() <= threshold:
		return Vector3.ZERO
	for later: int in _positions:
		_positions[later] += error
	return error
