class_name PickupSettings
extends Resource
## 拾う物の効き目。config/pickup_settings.tres をエディタで開いて調整する。

## 回復の瓶で回復する体力
@export_range(1, 200) var health_amount: int = 35
## 弾の箱で増える予備の弾
@export_range(1, 200) var ammo_amount: int = 16
## 倒した敵が落とす弾で増える予備の弾
@export_range(1, 200) var dropped_ammo_amount: int = 4
