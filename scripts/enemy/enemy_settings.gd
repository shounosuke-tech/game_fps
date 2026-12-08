class_name EnemySettings
extends Resource
## 敵の強さと動きを決める数値。config/enemy_settings.tres をエディタで開いて調整する。

@export_group("体")
## 体力
@export_range(1, 2000) var max_health: int = 200
## 移動の速さ (m/s)
@export_range(0.0, 15.0, 0.1) var move_speed: float = 3.5

@export_group("気付く")
## 気付く距離 (m)
@export_range(1.0, 50.0, 0.5) var sight_range: float = 15.0
## 気付いてから動き出すまでの時間 (秒)
@export_range(0.0, 3.0, 0.05) var notice_time: float = 0.4
## 見えなくなってから諦めるまでの時間 (秒)
@export_range(0.5, 30.0, 0.5) var lose_time: float = 5.0

@export_group("攻撃")
## 攻撃を始める距離 (m)
@export_range(1.0, 50.0, 0.5) var attack_range: float = 8.0
## 撃つ前の予備動作の時間 (秒)。短いほど難しい
@export_range(0.05, 3.0, 0.05) var windup_time: float = 0.5
## 撃った後、次の行動までの時間 (秒)。短いほど難しい
@export_range(0.05, 5.0, 0.05) var recover_time: float = 0.8
## これより近づかれると後ずさりする距離 (m)
@export_range(0.0, 20.0, 0.5) var retreat_distance: float = 3.0
## 弾の速さ (m/s)
@export_range(1.0, 50.0, 0.5) var bullet_speed: float = 9.0
## 弾の威力
@export_range(1, 100) var bullet_damage: int = 15
