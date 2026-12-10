class_name VersusSettings
extends Resource
## 対戦の試合の数値。config/versus_settings.tres をエディタで開いて調整する。

## 試合の時間 (秒)
@export_range(30.0, 1800.0, 10.0) var time_limit: float = 300.0
## この数を倒した人が出たら、試合が終わる
@export_range(1, 100) var score_limit: int = 15
## 倒れてから生き返るまでの時間 (秒)
@export_range(0.5, 10.0, 0.1) var respawn_delay: float = 3.0
## ボットの数。人と合わせて最大8人
@export_range(0, 7) var bot_count: int = 7
## 体力の上限。1人用 (config/player_settings.tres) とは別に決める
@export_range(1, 1000) var player_health: int = 200
## 生き返ったときの予備の弾の数
@export_range(0, 999) var spawn_reserve: int = 16
