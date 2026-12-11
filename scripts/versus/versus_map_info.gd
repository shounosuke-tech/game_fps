class_name VersusMapInfo
extends Resource
## 対戦のマップ1枚の情報。待合室とタイトルで選ぶ。

## 画面に出す名前 (翻訳キー)
@export var name_key: String = ""
## マップの場面。復活地点 (spawn_points の組) と床の銃 (GunPickup) を置く
@export var scene: PackedScene
