class_name InputQueue
extends RefCounted
## 部屋が持つ、参加者1人分の届いた入力の列。物理の更新ごとに1つずつ使う。
## 届いていない間は空を返す。部屋はその間その体を止め、届いてから同じ入力で動かす。
## 繰り返しで埋めると、後から届いた分と合わせて参加者より多く動いてしまうため。
## 入力は落ちることがあるので、参加者は直前の数回分も一緒に送る。同じ番号は1回だけ使う。

## これより多くたまったら、古い分を飛ばして遅れを縮める
const MAX_WAITING: int = 6

## 最後に使った入力の番号。まだなければ -1
var last_seq: int = -1

var _waiting: Dictionary[int, Array] = {}


func push(packet: Array) -> void:
	var seq: int = NetInput.seq_of(packet)
	if seq > last_seq and not _waiting.has(seq):
		_waiting[seq] = packet


func waiting_count() -> int:
	return _waiting.size()


## 次に使う入力。届いていなければ空。
func next() -> Array:
	while _waiting.size() > MAX_WAITING:
		_waiting.erase(_lowest())
	if _waiting.is_empty():
		return []
	var seq: int = last_seq + 1 if _waiting.has(last_seq + 1) else _lowest()
	var packet: Array = _waiting[seq]
	_waiting.erase(seq)
	last_seq = seq
	return packet


func _lowest() -> int:
	var lowest: int = -1
	for seq: int in _waiting:
		if lowest < 0 or seq < lowest:
			lowest = seq
	return lowest
