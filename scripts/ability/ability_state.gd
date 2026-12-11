class_name AbilityState
extends RefCounted
## 1人分のスキルと ULT の状態。使えるまでの時間、ULT のたまり具合、続いている効果を数える。ノードに依存しない。
## スキルは使うと cooldown の間使えない。ULT は時間と、相手に与えたダメージでたまり、たまり切ると使える。
## ULT の効果が続いている間は、ULT はたまらない。倒れても、使えるまでの時間とたまった分は残る (続く効果は消える)。

enum Slot { SKILL, ULT }

## 通信: 手元で使ってから、この時間 (秒) たっても部屋が使ったと知らせてこなければ、部屋の値に戻す (部屋が断った)
const PREDICTION_GRACE: float = 1.0

var skill: AbilitySettings
var ult: AbilitySettings
## スキルがまた使えるまでの残り時間 (秒)
var skill_left: float = 0.0
## ULT のたまり具合 (0〜1)
var ult_charge: float = 0.0
## 使った回数。通信で、部屋の知らせと手元のどちらが新しいかを比べる
var skill_uses: int = 0
var ult_uses: int = 0
## 続いている効果の残り時間 (秒)。[スキル, ULT]
var effect_left: Array[float] = [0.0, 0.0]
## 手元で最後に使ってからの時間 (秒)。[スキル, ULT]
var _since_use: Array[float] = [INF, INF]


func _init(skill_settings: AbilitySettings = null, ult_settings: AbilitySettings = null) -> void:
	skill = skill_settings
	ult = ult_settings


func settings_of(slot: Slot) -> AbilitySettings:
	return skill if slot == Slot.SKILL else ult


## 時間を進める。alive が false (倒れている) なら、ULT は時間ではたまらない。
func advance(delta: float, alive: bool) -> void:
	skill_left = maxf(skill_left - delta, 0.0)
	for slot: int in 2:
		effect_left[slot] = maxf(effect_left[slot] - delta, 0.0)
		_since_use[slot] += delta
	if alive and ult and not is_active(Slot.ULT):
		ult_charge = minf(ult_charge + delta / ult.charge_time, 1.0)


## 相手に amount のダメージを与えた。ULT がたまる。
func add_damage(amount: float) -> void:
	if ult and not is_active(Slot.ULT) and amount > 0.0:
		ult_charge = minf(ult_charge + amount / ult.charge_damage, 1.0)


func can_use(slot: Slot) -> bool:
	if settings_of(slot) == null:
		return false
	if slot == Slot.SKILL:
		return skill_left <= 0.0
	return ult_charge >= 1.0 and not is_active(Slot.ULT)


## 使う。使えなければ null、使えたらその技を返す。
func use(slot: Slot) -> AbilitySettings:
	if not can_use(slot):
		return null
	var used: AbilitySettings = settings_of(slot)
	if slot == Slot.SKILL:
		skill_left = used.cooldown
		skill_uses += 1
	else:
		ult_charge = 0.0
		ult_uses += 1
	effect_left[slot] = used.duration
	_since_use[slot] = 0.0
	return used


## 効果が続いているか。
func is_active(slot: Slot) -> bool:
	return effect_left[slot] > 0.0


## 続いている効果を消す (倒れたとき)。
func end_effects() -> void:
	effect_left = [0.0, 0.0]


## 使えるまでの度合い (0〜1、1 で使える)。画面の表示に使う。
func ready_share(slot: Slot) -> float:
	if slot == Slot.ULT:
		return ult_charge
	if skill == null or skill.cooldown <= 0.0:
		return 1.0
	return 1.0 - skill_left / skill.cooldown


## 続いている効果の技 (なければ空)。
func active_settings() -> Array[AbilitySettings]:
	var list: Array[AbilitySettings] = []
	for slot: int in 2:
		var settings: AbilitySettings = settings_of(slot as Slot)
		if settings and effect_left[slot] > 0.0:
			list.append(settings)
	return list


func speed_multiplier() -> float:
	var value: float = 1.0
	for settings: AbilitySettings in active_settings():
		value *= settings.speed_multiplier
	return value


func reload_time_multiplier() -> float:
	var value: float = 1.0
	for settings: AbilitySettings in active_settings():
		value *= settings.reload_time_multiplier
	return value


func damage_taken_multiplier() -> float:
	var value: float = 1.0
	for settings: AbilitySettings in active_settings():
		value *= settings.damage_taken_multiplier
	return value


func heal_per_second() -> float:
	var value: float = 0.0
	for settings: AbilitySettings in active_settings():
		value += settings.heal_per_second
	return value


## 相手を映す範囲 (m)。0 なら映さない、負ならマップ全体。
func reveal_radius() -> float:
	var value: float = 0.0
	for settings: AbilitySettings in active_settings():
		if settings.reveal_radius < 0.0:
			return -1.0
		value = maxf(value, settings.reveal_radius)
	return value


## 刀の効果 (素手の技を強くする)。なければ null。
func blade() -> AbilitySettings:
	for settings: AbilitySettings in active_settings():
		if settings.blade:
			return settings
	return null


## 効いている効果のうち、体を光らせる色。なければ透明。
func glow_color() -> Color:
	var list: Array[AbilitySettings] = active_settings()
	return list[-1].glow_color if not list.is_empty() else Color.TRANSPARENT


## 通信で送る形。[スキルの残り, ULT のたまり具合, スキルを使った回数, ULT を使った回数, スキルの効果の残り, ULT の効果の残り]
func pack() -> Array:
	return [skill_left, ult_charge, skill_uses, ult_uses, effect_left[0], effect_left[1]]


## 部屋から届いた状態を反映する。手元で先に使った分 (届いた回数より多い) は、しばらく手元の値を残す。
## 新しく使われた技を返す (他の人の体で、使った音を鳴らすため)。
func apply_packed(data: Array) -> Array[Slot]:
	var used: Array[Slot] = []
	if data.size() < 6:
		return used
	var skill_count: int = int(data[2])
	var ult_count: int = int(data[3])
	if skill_count > skill_uses:
		used.append(Slot.SKILL)
	if ult_count > ult_uses:
		used.append(Slot.ULT)
	if skill_count >= skill_uses or _since_use[0] > PREDICTION_GRACE:
		skill_left = float(data[0])
		effect_left[0] = float(data[4])
		skill_uses = skill_count
	if ult_count >= ult_uses or _since_use[1] > PREDICTION_GRACE:
		ult_charge = clampf(float(data[1]), 0.0, 1.0)
		effect_left[1] = float(data[5])
		ult_uses = ult_count
	return used
