class_name SkillSettings
extends Resource
## スキルの効果の数値。config/skill_settings.tres をエディタで開いて調整する。

@export_group("壁ジャンプ")
## 壁を蹴って跳ぶ高さ (m)。空中のどこから跳んでも、上向きの速さはこの高さまで跳べる値にそろえる
@export_range(0.1, 3.0, 0.05) var wall_jump_height: float = 1.0
## 壁から離れる向きへ押し出す速さ (m/s)
@export_range(0.0, 15.0, 0.1) var wall_jump_push_speed: float = 5.0
## 壁を蹴れる距離 (m)。体の表面から壁までがこの距離以内なら蹴れる
@export_range(0.05, 1.0, 0.05) var wall_jump_reach: float = 0.35

@export_group("弱点ダメージ増加")
## 弱点に当てたときの威力に、さらに掛ける倍率
@export_range(1.0, 5.0, 0.05) var weak_point_bonus: float = 1.5

@export_group("倒すと回復")
## 敵を1体倒すたびに回復する量
@export_range(0, 100) var kill_heal: int = 15
