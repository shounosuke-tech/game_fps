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

@export_group("体力")
## 最大体力
@export_range(1, 1000) var max_health: int = 100
