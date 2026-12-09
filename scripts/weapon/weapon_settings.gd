class_name WeaponSettings
extends Resource
## 銃の性能と手応えを決める数値。config/gun_settings.tres をエディタで開いて調整する。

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
