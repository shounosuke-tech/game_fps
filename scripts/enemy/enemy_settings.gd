class_name EnemySettings
extends Resource
## どの種類の敵にもある数値。種類ごとの数値は ShooterSettings と MeleeSettings にある。
## config/ の .tres をエディタで開いて調整する。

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
@export_range(0.5, 50.0, 0.1) var attack_range: float = 8.0
## 攻撃する前の予備動作の時間 (秒)。短いほど難しい
@export_range(0.05, 3.0, 0.05) var windup_time: float = 0.5
## 攻撃した後、次の行動までの時間 (秒)。短いほど難しい
@export_range(0.05, 5.0, 0.05) var recover_time: float = 0.8

@export_group("接触")
## 触れている相手に与えるダメージ
@export_range(0, 100) var contact_damage: int = 10
## 触れ続けている間、ダメージを与える間隔 (秒)
@export_range(0.05, 5.0, 0.05) var contact_interval: float = 0.5
