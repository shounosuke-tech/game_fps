class_name Skill
extends RefCounted
## スキルの種類と、基本値に効果を重ねる計算。数値は config/skill_settings.tres にある。

enum Id { NONE, WEAK_POINT, KILL_HEAL }


## スキルの名前の翻訳キー。
static func name_key(id: Id) -> String:
	return "SKILL_%s" % Id.keys()[id]


## 弱点に当てたときの威力の倍率。弱点ダメージ増加を持っていれば、基本の倍率にさらに掛ける。
static func weak_point_multiplier(base: float, id: Id, settings: SkillSettings) -> float:
	return base * settings.weak_point_bonus if id == Id.WEAK_POINT else base


## 敵を倒したときに回復する量。
static func kill_heal(id: Id, settings: SkillSettings) -> int:
	return settings.kill_heal if id == Id.KILL_HEAL else 0

