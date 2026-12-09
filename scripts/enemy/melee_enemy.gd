class_name MeleeEnemy
extends Enemy
## 走って近づき、腕を振り上げてから殴る敵。
## 予備動作の間に、手の届く範囲の外へ出れば当たらない。殴った後はしばらく動けない。


## 段の上など、高さが違う相手には攻撃しない。
func _can_attack() -> bool:
	var config: MeleeSettings = settings as MeleeSettings
	return (
		absf(_player.global_position.y - global_position.y) <= config.strike_height
		and _sees_player()
	)


func _attack() -> void:
	var config: MeleeSettings = settings as MeleeSettings
	var offset: Vector3 = _player.global_position - global_position
	var reach: float = Vector2(offset.x, offset.z).length()
	if reach <= config.strike_reach and absf(offset.y) <= config.strike_height and _sees_player():
		_player.take_damage(config.strike_damage)
