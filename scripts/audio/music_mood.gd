class_name MusicMood
extends RefCounted
## 探索と戦闘のどちらの曲にするかを決める。ノードに依存しない。
## 戦っている間は戦闘の曲。戦いが終わっても hold_time の間は戦闘の曲を続ける。

var combat: bool = false

var _hold_time: float
var _calm_time: float = 0.0


func _init(hold_time: float) -> void:
	_hold_time = hold_time


## 時間を進め、今の状態 (戦っているか) から曲を決める。曲が変わったら true を返す。
func advance(delta: float, fighting: bool) -> bool:
	var before: bool = combat
	if fighting:
		combat = true
		_calm_time = 0.0
	elif combat:
		_calm_time += delta
		if _calm_time >= _hold_time:
			combat = false
	return combat != before
