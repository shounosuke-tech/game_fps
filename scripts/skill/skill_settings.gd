class_name SkillSettings
extends Resource
## スキルの効果の数値。config/skill_settings.tres をエディタで開いて調整する。

@export_group("弱点ダメージ増加")
## 弱点に当てたときの威力に、さらに掛ける倍率
@export_range(1.0, 5.0, 0.05) var weak_point_bonus: float = 1.5

@export_group("倒すと回復")
## 敵を1体倒すたびに回復する量
@export_range(0, 100) var kill_heal: int = 15
