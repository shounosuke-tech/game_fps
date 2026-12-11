class_name WeaponSettings
extends Resource
## 銃の性能と手応えを決める数値。config/weapons/*.tres (1人用もハンドガンを使う)。

## 画面に出す名前の翻訳キー
@export var name_key: String = ""
## 手元に見える銃の絵。画面全体 (320x180) の絵を横に view_frames 枚並べた物 (構え、撃つ、ポンプやボルト、弾倉を抜く、入れる)。
@export var view_texture: Texture2D
@export_range(1, 8) var view_frames: int = 5
## のぞき込んだときの絵 (画面全体)。空なら、構えの絵を画面の中央の下へ寄せる
@export var ads_texture: Texture2D
## 銃口の画面での位置 (発射炎を出す所)
@export var muzzle_point: Vector2 = Vector2(0, -32)
## のぞき込んだときの銃口の画面での位置
@export var ads_muzzle_point: Vector2 = Vector2(160, 97)
## 排莢口の画面での位置。薬莢はここから右上へ飛ぶ
@export var eject_point: Vector2 = Vector2(200, 112)
## 薬莢の絵 (回る4枚を横に並べた物)。空なら薬莢を出さない
@export var casing_texture: Texture2D
## 薬莢を、撃った時ではなく、ポンプやボルトを引いた時に出すなら true
@export var eject_on_cycle: bool = false
## 撃ち尽くすと遊底が下がったまま止まる銃 (自動拳銃) なら true
@export var slide_lock: bool = false
## 床に置かれたときの絵
@export var world_texture: Texture2D
## 撃った音。空なら銃の場面に置いた音を使う
@export var shoot_sound: AudioStream
## 撃った後のポンプやボルトの音。空なら鳴らさない
@export var cycle_sound: AudioStream
## 撃ってから cycle_sound を鳴らすまでの時間 (秒)
@export_range(0.0, 2.0, 0.05) var cycle_delay: float = 0.3
## ポンプやボルトを引いた絵を見せる時間 (秒)
@export_range(0.0, 2.0, 0.05) var cycle_show_time: float = 0.3
## リロードの音: 弾倉を抜く、入れる (1発ずつ込める銃は1発ごと)、撃ち尽くした後に遊底やレバーを引く
@export var mag_out_sound: AudioStream
@export var mag_in_sound: AudioStream
@export var rack_sound: AudioStream

@export_group("性能")
## 1発の威力
@export_range(1, 200) var damage: int = 34
## 弱点（頭など）に当てたときの威力の倍率
@export_range(1.0, 5.0, 0.1) var weak_point_multiplier: float = 1.5
## 1秒間に撃てる最大の数
@export_range(0.5, 20.0, 0.1) var shots_per_second: float = 4.0
## 装弾数
@export_range(1, 200) var magazine_size: int = 8
## 銃を手に入れたときの予備の弾の数
@export_range(0, 999) var start_reserve: int = 16
## 予備の弾を持てる最大の数
@export_range(0, 999) var max_reserve: int = 40
## リロードにかかる時間 (秒)
@export_range(0.1, 5.0, 0.05) var reload_time: float = 1.4
## 弾が届く距離 (m)
@export_range(5.0, 200.0, 1.0) var max_range: float = 100.0
## 早めに押したクリックを覚えておく時間 (秒)
@export_range(0.0, 0.5, 0.01) var fire_buffer_time: float = 0.12
## 押している間、撃ち続けるなら true (連射)
@export var automatic: bool = false
## 1回撃つと飛ぶ粒の数 (散弾)
@export_range(1, 20) var pellets: int = 1
## 持ち替えて撃てるようになるまでの時間 (秒)
@export_range(0.0, 2.0, 0.05) var draw_time: float = 0.35
## 倒れた人が落とした弾の箱を拾ったとき、増える予備の弾
@export_range(0, 999) var pickup_ammo: int = 8

@export_group("ばらつき")
## のぞき込まずに撃ったとき、弾が散る範囲 (度、中心からの角度)
@export_range(0.0, 20.0, 0.1) var hip_spread: float = 0.0
## のぞき込んで撃ったとき、弾が散る範囲 (度)
@export_range(0.0, 20.0, 0.1) var ads_spread: float = 0.0

@export_group("距離による威力の低下")
## この距離 (m) から威力が落ち始める。0 なら落ちない
@export_range(0.0, 200.0, 0.5) var falloff_start: float = 0.0
## この距離 (m) で、威力が falloff_min_multiplier 倍になる
@export_range(0.0, 200.0, 0.5) var falloff_end: float = 0.0
## いちばん遠いときの威力の倍率
@export_range(0.0, 1.0, 0.05) var falloff_min_multiplier: float = 1.0

@export_group("リロード")
## 1発ずつ込めるなら true (ショットガン)。reload_time は1発分の時間になり、途中で撃てる
@export var reload_one_by_one: bool = false
## 弾倉が空のとき、リロードに足す時間 (秒)
@export_range(0.0, 2.0, 0.05) var empty_reload_extra: float = 0.0

@export_group("手応え")
## 撃ったときに視点が跳ね上がる角度 (度)
@export_range(0.0, 15.0, 0.1) var recoil_angle: float = 2.5
## 跳ね上がった角度のうち、戻らずに残る割合 (0〜1)。残った分は、自分でマウスを下げて戻す。撃ち続けると照準が上がっていく
@export_range(0.0, 1.0, 0.05) var recoil_climb: float = 0.0
## 撃ったときに視点が左右へぶれる最大の角度 (度)。ぶれは戻らない
@export_range(0.0, 5.0, 0.05) var recoil_side: float = 0.0
## 左右のぶれの偏り (-1〜1)。正なら右へ、負なら左へ流れやすい
@export_range(-1.0, 1.0, 0.05) var recoil_side_bias: float = 0.0
## 跳ね上がった視点の、戻る分が戻る時間 (秒)。大きいほどゆっくり戻る
@export_range(0.01, 0.5, 0.01) var recoil_recovery_time: float = 0.07
## 撃ったときに手元の銃が動く量 (ドット)
@export_range(0.0, 40.0, 1.0) var gun_kick: float = 14.0

@export_group("のぞき込み (ADS)")
## のぞき込んだときの拡大率。1.5 なら、見える物が 1.5 倍の大きさになる。マウス感度も同じ割合で下げる
@export_range(1.0, 4.0, 0.05) var ads_zoom: float = 1.5
## のぞき込む、戻すにかかる時間 (秒)
@export_range(0.01, 0.5, 0.01) var ads_time: float = 0.12
## のぞき込んでいる間の反動の倍率。小さいほど反動が軽い
@export_range(0.0, 1.0, 0.05) var ads_recoil_multiplier: float = 0.5
## のぞき込んでいる間の移動の速さの倍率 (プレイヤーののぞき込み中の速さに掛ける)
@export_range(0.1, 1.0, 0.05) var ads_move_multiplier: float = 1.0
## のぞき込むとスコープの丸い枠を出すなら true
@export var scope: bool = false

@export_group("熱 (レーザー)")
## 1発で溜まる熱 (満タンが 1)。0 より大きい銃は、弾を使わず、リロードもしない。熱が満タンになると撃てなくなる
@export_range(0.0, 1.0, 0.01) var heat_per_shot: float = 0.0
## 撃つのをやめてから、熱が冷め始めるまでの時間 (秒)
@export_range(0.0, 2.0, 0.05) var heat_cool_delay: float = 0.25
## 1秒に冷める熱
@export_range(0.0, 5.0, 0.05) var heat_cool_per_second: float = 0.6
## 熱くなりすぎた後、1秒に冷める熱。熱がなくなるまで撃てない
@export_range(0.01, 5.0, 0.05) var overheat_cool_per_second: float = 0.5
## 熱くなりすぎたときの音
@export var overheat_sound: AudioStream

@export_group("跳ね返り")
## 壁に当たって跳ね返る回数。体に当たると止まる。届く距離 (max_range) は跳ね返った後の道のりも含む
@export_range(0, 8) var bounces: int = 0
## 跳ね返った弾が、撃った本人にも当たるなら true
@export var hits_self_after_bounce: bool = true
## 壁で跳ね返ったときに、その場所で鳴らす短い音。空なら鳴らさない
@export var bounce_sound: AudioStream

@export_group("回転する刃")
## 0 より大きい銃は、押している間に刃が回り始め、この時間 (秒) で最高の速さになる。速さに合わせて連射が速くなる
@export_range(0.0, 3.0, 0.05) var spin_up_time: float = 0.0
## 離してから、刃が止まるまでの時間 (秒)
@export_range(0.05, 3.0, 0.05) var spin_down_time: float = 0.6
## 刃が止まっているときの連射の速さの割合 (shots_per_second に掛ける)
@export_range(0.05, 1.0, 0.05) var spin_start_rate: float = 0.25
## 刃が回っている間、途切れずに鳴らす音 (くり返す音)。刃の速さで音の高さと大きさが変わる。空なら鳴らさない
@export var spin_sound: AudioStream
## 刃が止まりかけのときの音の高さの倍率 (回りきると 1)
@export_range(0.1, 1.0, 0.05) var spin_sound_pitch_min: float = 0.5
## 刃が止まりかけのときの音の大きさ (dB、回りきると 0)
@export_range(-40.0, 0.0, 1.0) var spin_sound_quiet_db: float = -14.0

@export_group("光の筋")
## 撃った弾の通り道に光の筋を出すなら true
@export var show_beam: bool = false
@export var beam_color: Color = Color("3fd0d8")
## 筋の太さ (m) と、消えるまでの時間 (秒)
@export_range(0.005, 0.2, 0.005) var beam_width: float = 0.04
@export_range(0.02, 1.0, 0.01) var beam_time: float = 0.12


## 熱で撃てる回数を決める銃 (弾を使わない) なら true。
func uses_heat() -> bool:
	return heat_per_shot > 0.0


## 刃が回る速さで連射が変わる銃なら true。
func uses_spin() -> bool:
	return spin_up_time > 0.0
