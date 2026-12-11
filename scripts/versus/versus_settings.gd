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

@export_group("マップ")
## 選べるマップ。最初の物が、選ばなかったときのマップ
@export var maps: Array[VersusMapInfo] = []

@export_group("キャラクター")
## 選べるキャラクター。並びの番号で、部屋と参加者がどのキャラクターかを伝え合う。ボットはこの中からランダムに選ぶ
@export var characters: Array[CharacterSettings] = []

@export_group("銃")
## 対戦で使う銃。並びの番号で、部屋と参加者がどの銃かを伝え合う。最初の銃を、全員が最初から持つ
@export var weapons: Array[WeaponSettings] = []
## マップに置かれた銃が、拾われてからまた現れるまでの時間 (秒)
@export_range(1.0, 120.0, 1.0) var gun_respawn_time: float = 20.0
## 人が置いていった銃が消えるまでの時間 (秒)
@export_range(1.0, 120.0, 1.0) var dropped_gun_time: float = 30.0

@export_group("体力")
## 生き返ってから、撃たれても体力が減らない時間 (秒)。自分が撃つか殴ると、そこで終わる
@export_range(0.0, 10.0, 0.1) var spawn_protection_time: float = 2.0
## 最後にダメージを受けてから、体力が回復し始めるまでの時間 (秒)
@export_range(0.0, 30.0, 0.5) var regen_delay: float = 5.0
## 回復の速さ (1秒あたりの体力)
@export_range(0.0, 500.0, 1.0) var regen_per_second: float = 40.0

@export_group("ミニマップ")
## 自分が撃った向きの線を出しておく時間 (秒)
@export_range(0.05, 3.0, 0.05) var minimap_shot_time: float = 0.35
## 自分が撃った向きの線の長さ (m)。ミニマップは 1m 2ドット
@export_range(1.0, 12.0, 0.5) var minimap_shot_length: float = 5.0
## 撃たれた向きの印を出しておく時間 (秒)
@export_range(0.1, 5.0, 0.1) var minimap_hurt_time: float = 1.5
