class_name FistSettings
extends Resource
## 銃をしまったときの、殴る、蹴るの数値。config/fist_settings.tres をエディタで開いて調整する。

## 手元に見える拳の絵
@export var view_texture: Texture2D
## 殴った音、蹴った音
@export var punch_sound: AudioStream
@export var kick_sound: AudioStream
## 銃をしまってから殴れるまでの時間 (秒)
@export_range(0.0, 2.0, 0.05) var draw_time: float = 0.2

@export_group("殴る")
## 威力
@export_range(1, 200) var punch_damage: int = 40
## 届く距離 (m、目の位置から)
@export_range(0.5, 5.0, 0.1) var punch_range: float = 1.6
## 次に殴れるまでの時間 (秒)
@export_range(0.05, 3.0, 0.05) var punch_interval: float = 0.45

@export_group("キック (空中)")
## 威力
@export_range(1, 200) var kick_damage: int = 70
## 届く距離 (m、目の位置から)
@export_range(0.5, 5.0, 0.1) var kick_range: float = 1.8
## 次に蹴れるまでの時間 (秒)
@export_range(0.05, 3.0, 0.05) var kick_interval: float = 0.8
## 蹴った相手を押し飛ばす速さ (m/s)
@export_range(0.0, 30.0, 0.5) var kick_push: float = 7.0
## 蹴った相手を浮かせる速さ (m/s)
@export_range(0.0, 10.0, 0.5) var kick_lift: float = 2.5

@export_group("手応え")
## 殴ったときに手元の拳が前へ出る量 (ドット)
@export_range(0.0, 80.0, 1.0) var jab_distance: float = 30.0
## 早めに押したクリックを覚えておく時間 (秒)
@export_range(0.0, 0.5, 0.01) var buffer_time: float = 0.12
