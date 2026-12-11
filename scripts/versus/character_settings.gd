class_name CharacterSettings
extends Resource
## 対戦のキャラクター1体の数値と見た目。config/characters/*.tres。
## 強さの釣り合いは「体力 ÷ 当たりやすさ (体と頭の見える面積)」がほぼそろうように決める (docs/GDD.md 12-5)。
## 壁や通路を通るときの体の大きさ (移動の当たり判定) は、全員同じ。

enum Look { RUNNER, BRUISER, GLITCH, VIPER, MEDIC, ANDROID }

## 画面に出す名前と、一言の説明の翻訳キー
@export var name_key: String = ""
@export var role_key: String = ""

@export_group("ステータス")
## 体力の上限
@export_range(1, 1000) var max_health: int = 200
## 歩き、走り、しゃがみ、のぞき込みの速さに掛ける倍率
@export_range(0.5, 1.5, 0.01) var speed_multiplier: float = 1.0
## 自然回復の速さに掛ける倍率と、回復が始まるまでの待ち時間に掛ける倍率
@export_range(0.1, 5.0, 0.05) var regen_rate_multiplier: float = 1.0
@export_range(0.1, 5.0, 0.05) var regen_delay_multiplier: float = 1.0

@export_group("技")
## スキル (Q) と ULT (Z)。config/abilities/*.tres
@export var skill: AbilitySettings
@export var ult: AbilitySettings

@export_group("体の大きさ")
## 身長の倍率。見た目、弾の当たり判定の高さ、目の高さに掛ける (1.0 で身長 1.8 m)
@export_range(0.6, 1.4, 0.01) var body_scale: float = 1.0
## 横幅の倍率。見た目の横幅と、胴の当たり判定の半径に掛ける (身長の倍率も掛かる)
@export_range(0.6, 1.6, 0.01) var width_scale: float = 1.0
## 頭の大きさの倍率。見た目の頭と、頭の当たり判定の半径に掛ける (身長の倍率も掛かる)
@export_range(0.6, 1.6, 0.01) var head_scale: float = 1.0

@export_group("見た目")
## 形の種類 (飾りの付け方)。scripts/versus/versus_model.gd が組み立てる
@export var look: Look = Look.RUNNER
## 色の段階の名前 (scripts/render/toon_palette.gd)。上着、ズボン、肌 (顔と手)、靴、差し色 (光る所など)
@export var top_ramp: String = "teal"
@export var bottom_ramp: String = "black"
@export var skin_ramp: String = "skin"
@export var shoe_ramp: String = "black"
@export var accent_ramp: String = "glow_cyan"


## 当たりやすさ: 胴と頭の、正面から見た面積 (標準の体を 1 とする)。釣り合いの目安に使う。
func exposure() -> float:
	var body: float = 0.98 * width_scale * body_scale * body_scale
	var head: float = 0.152 * pow(head_scale * body_scale, 2.0)
	return (body + head) / 1.132
