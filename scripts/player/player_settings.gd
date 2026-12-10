class_name PlayerSettings
extends Resource
## プレイヤーの操作感を決める数値。config/player_settings.tres をエディタで開いて調整する。

@export_group("移動")
## 歩く速さ (m/s)
@export_range(1.0, 15.0, 0.1) var walk_speed: float = 3.0
## 走る速さ (m/s)
@export_range(1.0, 20.0, 0.1) var sprint_speed: float = 5.0
## 動き出しの鋭さ (m/s²)。大きいほどすぐ最高速になる
@export_range(5.0, 300.0, 1.0) var acceleration: float = 80.0
## 止まる鋭さ (m/s²)。小さいと滑る感じになる
@export_range(5.0, 300.0, 1.0) var deceleration: float = 100.0
## 空中で曲がる鋭さ (m/s²)。大きいほど素早く向きが変わる
@export_range(0.0, 100.0, 1.0) var air_acceleration: float = 25.0
## 空中でキーの方向へ出せる速さ (m/s)。大きいほど、視点を動かさなくても大きく曲がる
@export_range(0.0, 10.0, 0.1) var air_control_speed: float = 3.0

@export_group("勢い")
## 走るより速い勢いが、地上で落ちていく速さ (m/s²)。小さいほど、スライディングやジャンプでつけた勢いが長く残る
@export_range(0.0, 100.0, 0.5) var overspeed_decay: float = 8.0
## 着地してから、この時間 (秒) は地面で勢いが落ちない。この間に跳べば勢いをつないで跳び続けられる
@export_range(0.0, 0.5, 0.01) var landing_grace_time: float = 0.08
## 着地のこの時間 (秒) 前までに押したジャンプは、着地した瞬間に跳ぶ
@export_range(0.0, 0.5, 0.01) var jump_buffer_time: float = 0.1

@export_group("タップストレイフ")
## 空中で移動キーを押した瞬間に、勢いの向きをその方向へ曲げる最大の角度 (度)
@export_range(0.0, 180.0, 1.0) var tap_strafe_turn: float = 45.0
## 曲げたときに残る速さの割合
@export_range(0.5, 1.0, 0.01) var tap_strafe_speed_keep: float = 0.95
## 1回の空中で使える回数
@export_range(0, 10) var tap_strafe_count: int = 3
## この速さ (m/s) より遅いときは使えない
@export_range(0.0, 15.0, 0.1) var tap_strafe_min_speed: float = 4.0

@export_group("壁ジャンプ")
## 壁を蹴って跳ぶ高さ (m)。空中のどこから跳んでも、上向きの速さはこの高さまで跳べる値にそろえる
@export_range(0.1, 3.0, 0.05) var wall_jump_height: float = 1.0
## 壁から離れる向きへ押し出す速さ (m/s)
@export_range(0.0, 15.0, 0.1) var wall_jump_push_speed: float = 5.0
## 壁を蹴れる距離 (m)。体の表面から壁までがこの距離以内なら蹴れる
@export_range(0.05, 1.0, 0.05) var wall_jump_reach: float = 0.35

@export_group("ジャンプ")
## ジャンプの高さ (m)
@export_range(0.1, 5.0, 0.05) var jump_height: float = 1.2
## 重力 (m/s²)。大きいほど素早く落ちる
@export_range(5.0, 60.0, 0.5) var gravity: float = 22.0

@export_group("視点")
## マウスを1カウント動かしたときの回転量 (度)
@export_range(0.01, 1.0, 0.01) var mouse_sensitivity: float = 0.1
## 上下を向ける限界 (度)
@export_range(45.0, 89.0, 1.0) var max_pitch: float = 89.0

@export_group("段差")
## 歩いて上り下りできる段差の高さ (m)
@export_range(0.0, 0.8, 0.05) var max_step_height: float = 0.35
## 段差を越えたときに視点が追いつく時間 (秒)。0 に近いほどガクッと動く
@export_range(0.01, 0.5, 0.01) var step_smooth_time: float = 0.08

@export_group("しゃがみ")
## しゃがんで動く速さ (m/s)
@export_range(0.5, 10.0, 0.1) var crouch_speed: float = 1.5
## しゃがんだときの体の高さ (m)。目の高さより大きくする
@export_range(0.8, 1.7, 0.05) var crouch_height: float = 1.1
## しゃがんだときの目の高さ (m)
@export_range(0.4, 1.6, 0.05) var crouch_eye_height: float = 0.95
## 立つ、しゃがむの切り替えにかかる時間 (秒)
@export_range(0.01, 1.0, 0.01) var crouch_time: float = 0.15

@export_group("スライディング")
## 滑り始めるのに必要な速さ (m/s)。歩きより大きく、走りより小さくする
@export_range(0.5, 15.0, 0.1) var slide_enter_speed: float = 4.5
## 滑り始めの速さ (m/s)
@export_range(1.0, 20.0, 0.1) var slide_speed: float = 7.0
## 滑っている間の減速 (m/s²)。小さいほど長く滑る
@export_range(0.5, 50.0, 0.5) var slide_deceleration: float = 5.0
## この速さ (m/s) を下回ると、普通のしゃがみに戻る
@export_range(0.5, 10.0, 0.1) var slide_end_speed: float = 2.0
## 滑りながら曲がれる速さ (度/秒)
@export_range(0.0, 360.0, 5.0) var slide_turn_rate: float = 60.0
## 加速が付くスライディングを、次に出せるまでの時間 (秒)。それまでは加速なしで滑る
@export_range(0.0, 10.0, 0.1) var slide_boost_cooldown: float = 2.0

@export_group("よじ登り")
## 跳んでいる間に、足元からこの高さ (m) までの縁ならよじ登れる。段差の高さより大きくする
@export_range(0.1, 3.0, 0.05) var mantle_reach: float = 0.8
## よじ登りにかかる時間 (秒)
@export_range(0.05, 2.0, 0.01) var mantle_time: float = 0.35

@export_group("壁登り")
## 壁登りを始めるのに必要な、壁へ向かう速さ (m/s)。歩きより大きくすると、走らないと登れない
@export_range(0.0, 15.0, 0.1) var wall_climb_min_speed: float = 4.0
## 壁を駆け上がる速さ (m/s)
@export_range(0.5, 15.0, 0.1) var wall_climb_speed: float = 4.5
## 1回の壁登りで上がれる高さ (m)。地面に着くまで、次の壁登りはできない
@export_range(0.1, 5.0, 0.05) var wall_climb_height: float = 1.5

@export_group("のぞき込み (ADS)")
## のぞき込んでいる間の移動の速さ (m/s)。走りとスライディングはできない
@export_range(0.5, 10.0, 0.1) var aim_speed: float = 1.8

@export_group("リーン")
## 体を傾けたとき、目が横へずれる距離 (m)。壁があれば、その手前で止まる
@export_range(0.05, 1.0, 0.05) var lean_distance: float = 0.4
## 体を傾けたときの、視点の傾き (度)
@export_range(0.0, 30.0, 0.5) var lean_angle: float = 8.0
## 傾き切るまでの時間 (秒)
@export_range(0.01, 0.5, 0.01) var lean_time: float = 0.12

@export_group("体力")
## 最大体力
@export_range(1, 1000) var max_health: int = 100
