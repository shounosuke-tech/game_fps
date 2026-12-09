class_name Skill
extends RefCounted
## スキルの種類と、基本値に効果を重ねる計算。数値は config/skill_settings.tres にある。

enum Id { NONE, WALL_JUMP, WEAK_POINT, KILL_HEAL }


## スキルの名前の翻訳キー。
static func name_key(id: Id) -> String:
	return "SKILL_%s" % Id.keys()[id]


## 弱点に当てたときの威力の倍率。弱点ダメージ増加を持っていれば、基本の倍率にさらに掛ける。
static func weak_point_multiplier(base: float, id: Id, settings: SkillSettings) -> float:
	return base * settings.weak_point_bonus if id == Id.WEAK_POINT else base


## 敵を倒したときに回復する量。
static func kill_heal(id: Id, settings: SkillSettings) -> int:
	return settings.kill_heal if id == Id.KILL_HEAL else 0


## 壁ジャンプした後の水平の速度。壁へ向かう分を消し、壁と平行な分は残して、壁から離れる向きへ押し出す。
## wall は壁の向き (壁からプレイヤーへ向かう水平の単位ベクトル)。
static func wall_jump_velocity(horizontal: Vector3, wall: Vector3, settings: SkillSettings) -> Vector3:
	var along: Vector3 = horizontal - wall * horizontal.dot(wall)
	return along + wall * settings.wall_jump_push_speed
