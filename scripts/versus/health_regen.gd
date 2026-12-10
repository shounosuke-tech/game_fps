class_name HealthRegen
extends RefCounted
## しばらくダメージを受けていなければ、体力を少しずつ戻す。ノードに依存しない。

var _settings: VersusSettings
## 最後にダメージを受けてからの時間 (秒)
var _calm: float = 0.0
## 1未満の回復の端数
var _carry: float = 0.0


func _init(settings: VersusSettings) -> void:
	_settings = settings


## ダメージを受けた、または生き返った。回復を待ち直す。
func reset() -> void:
	_calm = 0.0
	_carry = 0.0


## 時間を進め、今回戻す体力を返す。満タンなら 0。
func advance(delta: float, health: int, max_health: int) -> int:
	_calm += delta
	if health <= 0 or health >= max_health or _calm < _settings.regen_delay:
		_carry = 0.0
		return 0
	_carry += _settings.regen_per_second * delta
	var amount: int = mini(floori(_carry), max_health - health)
	_carry -= floori(_carry)
	return amount
