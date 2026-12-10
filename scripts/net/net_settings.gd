class_name NetSettings
extends Resource
## 通信の数値。config/net_settings.tres をエディタで開いて調整する。

## 部屋の待ち受けに使う番号
@export_range(1024, 65535) var port: int = 7777
## 1部屋に入れる人の最大 (部屋を立てた人を含む)
@export_range(2, 8) var max_players: int = 8
## 部屋から全員へ、位置などを送る回数 (回/秒)
@export_range(5, 60) var snapshot_rate: int = 30
## 他の人の体を、届いた位置からこの時間 (秒) 遅らせて、なめらかに映す
@export_range(0.0, 0.5, 0.01) var interpolation_delay: float = 0.08
## 弾の判定で、撃った人の画面に合わせて巻き戻す最大の時間 (秒)
@export_range(0.0, 1.0, 0.01) var max_rewind: float = 0.2
## 自分の体の位置が、部屋の計算とこの距離 (m) 以上ずれたら直す
@export_range(0.01, 2.0, 0.01) var correction_threshold: float = 0.3
## 試験用: 届いたものを、この時間 (秒) 遅らせて受け取る。0 なら遅らせない
@export_range(0.0, 1.0, 0.005) var simulated_latency: float = 0.0
## Steam のアプリの番号。開発中はテスト用アプリ (480)。自分の番号を取ったら変える
@export var steam_app_id: int = 480
