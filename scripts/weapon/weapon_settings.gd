class_name WeaponSettings
extends Resource
## 銃の性能と手応えを決める数値。1人用の射的銃は config/gun_settings.tres、対戦の銃は config/weapons/*.tres。

## 画面に出す名前の翻訳キー
@export var name_key: String = "WEAPON_GALLERY"
## 手元に見える銃の絵。view_frames が 1 なら絵の中心を銃の位置に置く (1人用の射的銃)。
## 2以上なら、画面全体 (320x180) の絵を横に並べた物で、順に 構え、撃った瞬間、ポンプやボルト、リロードで弾倉を抜いた所、入れる所
@export var view_texture: Texture2D
@export_range(1, 8) var view_frames: int = 1
## のぞき込んだときの絵 (画面全体)。空なら、手元の絵を持ち上げる
@export var ads_texture: Texture2D
## 銃口の画面での位置 (発射炎を出す所)。view_frames が 1 なら絵の中心からの位置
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
@export_range(1, 60) var magazine_size: int = 8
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
## 跳ね上がった視点が戻る時間 (秒)。大きいほどゆっくり戻る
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
## のぞき込んだとき、手元の銃を持ち上げる量 (ドット)
@export_range(0.0, 100.0, 1.0) var ads_gun_raise: float = 20.0
## のぞき込んでいる間の移動の速さの倍率 (プレイヤーののぞき込み中の速さに掛ける)
@export_range(0.1, 1.0, 0.05) var ads_move_multiplier: float = 1.0
## のぞき込むとスコープの丸い枠を出すなら true
@export var scope: bool = false
