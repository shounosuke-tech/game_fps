class_name BotSettings
extends Resource
## ボットの強さと動き方。config/bot_settings.tres をエディタで開いて調整する。

@export_group("見る")
## 相手が見える距離 (m)
@export_range(5.0, 100.0, 1.0) var sight_range: float = 35.0
## 見える範囲の角度 (度)。正面からこの半分まで
@export_range(30.0, 360.0, 5.0) var field_of_view: float = 120.0
## 相手を見つけてから撃ち始めるまでの時間 (秒)
@export_range(0.0, 2.0, 0.05) var reaction_time: float = 0.4
## 見失ってから、追うのをやめるまでの時間 (秒)
@export_range(0.0, 10.0, 0.1) var lose_time: float = 2.5

@export_group("狙う")
## 向きを変える速さ (度/秒)
@export_range(30.0, 1440.0, 10.0) var turn_speed: float = 360.0
## 狙いのずれの大きさ (度)。この範囲で、ずれ方を時々変える
@export_range(0.0, 20.0, 0.1) var aim_error: float = 2.5
## ずれ方を変える間隔 (秒)
@export_range(0.05, 3.0, 0.05) var aim_error_interval: float = 0.6
## 狙いたい向きとの差がこの角度 (度) 以内なら撃つ
@export_range(0.5, 20.0, 0.5) var fire_tolerance: float = 3.0

@export_group("動く")
## 撃ち合うときに保ちたい距離 (m)
@export_range(1.0, 30.0, 0.5) var fight_distance: float = 9.0
## 戦う距離の幅 (m)。fight_distance からこれ以上離れたら、近づくか離れる
@export_range(0.5, 10.0, 0.5) var fight_band: float = 3.0
## 届く距離の短い銃では、届く距離にこの割合を掛けた距離まで近づく
@export_range(0.1, 1.0, 0.05) var short_reach_share: float = 0.6
## 横歩きの向きを変える間隔 (秒) の最小と最大
@export_range(0.1, 5.0, 0.1) var strafe_time_min: float = 0.5
@export_range(0.1, 5.0, 0.1) var strafe_time_max: float = 1.5
## 歩き回るとき、次の目的地を決め直すまでの最長の時間 (秒)
@export_range(1.0, 60.0, 1.0) var roam_time: float = 12.0
