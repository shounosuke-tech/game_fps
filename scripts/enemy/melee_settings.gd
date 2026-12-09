class_name MeleeSettings
extends EnemySettings
## 近づいて殴る敵の数値。config/melee_enemy.tres をエディタで開いて調整する。

@export_group("殴る")
## 予備動作の後、この距離 (m、水平) までにいる相手に当たる。攻撃を始める距離より長くする
@export_range(0.5, 10.0, 0.1) var strike_reach: float = 1.75
## 高さの差がこれ (m) 以内の相手にだけ攻撃する。段の上にいる相手は殴れない
@export_range(0.1, 5.0, 0.1) var strike_height: float = 1.0
## 殴る威力
@export_range(1, 100) var strike_damage: int = 20
