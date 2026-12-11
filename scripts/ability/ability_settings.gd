class_name AbilitySettings
extends Resource
## 対戦のキャラクターの技 (スキルと ULT) の1つ。config/abilities/*.tres をエディタで開いて調整する。
## 技は部品の組み合わせで作る。使うと、決まった順に効く: 回復、突進、続く効果 (duration)、置く物 (deploy)。
## 使わない部品は 0 のままにする。

## 置く物
enum Deploy { NONE, WALL, TURRET }
## ボットが使う場面
enum BotUse {
	## 撃ち合っている間
	FIGHT,
	## 撃ち合っている相手が、突進の届く所にいて、そちらを向いているとき
	CLOSE_IN,
	## 体力が bot_health_share より少ないとき
	LOW_HEALTH,
	## 撃ち合っていて、体力が bot_health_share より少ないとき
	FIGHT_LOW_HEALTH,
	## 撃ち合っていないとき (相手を探す)
	CALM,
}

## 画面に出す名前の翻訳キー
@export var name_key: String = ""
## 技の説明文の翻訳キー (キャラクターを選ぶ画面に出す)
@export var description_key: String = ""
## 使ったときの音
@export var use_sound: AudioStream
## 効いている間、他の人から見える体の光の色 (効果のある技だけ)
@export var glow_color: Color = Color("f2c14e")

@export_group("使える間隔")
## スキル: 使ってから、また使えるまでの時間 (秒)
@export_range(0.0, 120.0, 0.5) var cooldown: float = 10.0
## ULT: 時間だけでたまり切るまでの時間 (秒)
@export_range(1.0, 600.0, 1.0) var charge_time: float = 150.0
## ULT: 相手に与えたダメージだけでたまり切る量 (体力)
@export_range(1.0, 5000.0, 10.0) var charge_damage: float = 800.0

@export_group("回復")
## 使った瞬間に戻す体力。負なら満タンまで
@export_range(-1, 1000) var heal_amount: int = 0

@export_group("突進")
## 突進する距離 (m)。0 なら突進しない
@export_range(0.0, 20.0, 0.5) var dash_distance: float = 0.0
## 突進にかかる時間 (秒)
@export_range(0.05, 1.0, 0.01) var dash_time: float = 0.2
## true なら移動キーの向きへ (押していなければ前へ)、false なら向いている向きへ突進する
@export var dash_follows_move: bool = false
## 突進中に相手に触れたときの威力。0 なら当たらない。当たると突進は止まる
@export_range(0, 500) var hit_damage: int = 0
## 当たった相手を押し飛ばす速さ (m/s)、浮かせる速さ (m/s)
@export_range(0.0, 30.0, 0.5) var hit_push: float = 0.0
@export_range(0.0, 10.0, 0.5) var hit_lift: float = 0.0
## 当たる距離 (m、自分の体の中心から相手の体の中心まで)
@export_range(0.3, 3.0, 0.05) var hit_reach: float = 1.2

@export_group("続く効果")
## 効果が続く時間 (秒)。0 なら続く効果はない
@export_range(0.0, 60.0, 0.5) var duration: float = 0.0
## 動く速さに掛ける倍率
@export_range(0.5, 3.0, 0.05) var speed_multiplier: float = 1.0
## リロードの時間に掛ける倍率
@export_range(0.1, 2.0, 0.05) var reload_time_multiplier: float = 1.0
## 受けるダメージに掛ける倍率
@export_range(0.0, 2.0, 0.05) var damage_taken_multiplier: float = 1.0
## 1秒あたりに戻す体力
@export_range(0.0, 500.0, 1.0) var heal_per_second: float = 0.0
## 相手をミニマップに映す範囲 (m)。0 なら映さない。負ならマップ全体
@export_range(-1.0, 100.0, 1.0) var reveal_radius: float = 0.0
## true なら使った瞬間に銃をしまい、素手 (刀) の技を強くする
@export var blade: bool = false
## 素手の威力と届く距離に掛ける倍率 (blade のとき)
@export_range(1.0, 5.0, 0.05) var melee_damage_multiplier: float = 1.0
@export_range(1.0, 3.0, 0.05) var melee_range_multiplier: float = 1.0
## 手元に見える刀の絵 (blade のとき)。320x180 を横に4枚 (構え、振りかぶり、振り抜く途中、振り抜いた後)。tools/generate_blade.gd で作る
@export var blade_view: Texture2D

@export_group("置く物")
@export var deploy: Deploy = Deploy.NONE
## 置いておく時間 (秒)
@export_range(1.0, 60.0, 0.5) var deploy_time: float = 5.0
## 置く場所の、自分からの前の距離 (m)
@export_range(0.5, 5.0, 0.1) var deploy_distance: float = 1.5
## 壁の幅、高さ、厚さ (m)
## 置いた物の体力。相手の弾や素手で減り、0 で壊れる。0 なら壊れない
@export_range(0, 2000) var deploy_health: int = 0
## 置いた物が壊れたときの音
@export var break_sound: AudioStream
@export var wall_size: Vector3 = Vector3(2.4, 2.2, 0.3)
## 砲台: 狙える距離 (m)、1秒に撃つ数、1発の威力、弾の散らばり (度)
@export_range(1.0, 60.0, 1.0) var turret_range: float = 25.0
@export_range(0.5, 20.0, 0.5) var turret_rate: float = 5.0
@export_range(1, 200) var turret_damage: int = 8
@export_range(0.0, 15.0, 0.5) var turret_spread: float = 2.0
## 砲台の撃つ音
@export var turret_sound: AudioStream

@export_group("ボット")
## ボットが使う場面
@export var bot_use: BotUse = BotUse.FIGHT
## 体力の割合 (LOW_HEALTH、FIGHT_LOW_HEALTH で使う)
@export_range(0.05, 1.0, 0.05) var bot_health_share: float = 0.5


## 突進する技なら true。
func dashes() -> bool:
	return dash_distance > 0.0


## 効果が続く技なら true。
func lasts() -> bool:
	return duration > 0.0


## 画面に出す説明文。説明文の {time} などに、この技の数値を入れる。
func description() -> String:
	if description_key.is_empty():
		return ""
	return tr(description_key).format({
		"distance": number_text(dash_distance),
		"damage": hit_damage,
		"duration": number_text(duration),
		"speed_up": roundi((speed_multiplier - 1.0) * 100.0),
		"reload": roundi(reload_time_multiplier * 100.0),
		"guard": roundi((1.0 - damage_taken_multiplier) * 100.0),
		"radius": number_text(reveal_radius),
		"melee": number_text(melee_damage_multiplier),
		"reach": number_text(melee_range_multiplier),
		"heal": heal_amount,
		"per_second": number_text(heal_per_second),
		"time": number_text(deploy_time),
		"health": deploy_health,
	})


## 小数点以下が 0 なら整数で、それ以外は小数1桁で書く。
static func number_text(value: float) -> String:
	return str(roundi(value)) if is_equal_approx(value, roundf(value)) else "%.1f" % value
