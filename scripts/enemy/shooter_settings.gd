class_name ShooterSettings
extends EnemySettings
## 弾を撃つ敵の数値。config/shooter_enemy.tres をエディタで開いて調整する。

@export_group("撃つ")
## これより近づかれると後ずさりする距離 (m)
@export_range(0.0, 20.0, 0.5) var retreat_distance: float = 3.0
## 弾の速さ (m/s)
@export_range(1.0, 50.0, 0.5) var bullet_speed: float = 9.0
## 弾の威力
@export_range(1, 100) var bullet_damage: int = 15
## 1回の攻撃で続けて撃つ弾の数。1発ごとに、撃つ瞬間の位置を狙う
@export_range(1, 10) var burst_count: int = 3
## 続けて撃つ弾の間隔 (秒)。間隔 × (弾の数 - 1) は、攻撃後の硬直より短くする
@export_range(0.05, 1.0, 0.01) var burst_interval: float = 0.15
