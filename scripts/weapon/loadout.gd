class_name Loadout
extends RefCounted
## 持っている銃 (2丁まで) と、今どれを手に持っているか。ノードに依存しない。
## 銃をしまっているときは、素手 (殴る、蹴る) になる。

## 銃をしまった状態の番号
const HOLSTERED: int = -1
const SLOT_COUNT: int = 2

## 拾った結果
enum TakeResult { NONE, ADDED, AMMO, NEEDS_SWAP }

## 枠ごとの銃。空なら null
var slots: Array[WeaponSettings] = [null, null]
## 枠ごとの弾の状態。空なら null
var states: Array[WeaponState] = [null, null]
## 手に持っている枠。HOLSTERED ならしまっている
var current: int = 0
## 最後に手に持っていた枠。しまっている間も、出すときはこの銃になる
var hand: int = 0


## 1丁だけ持った状態にする (生き返ったとき)。
func reset(start: WeaponSettings, reserve: int) -> void:
	slots = [null, null]
	states = [null, null]
	_put(0, start, reserve)
	current = 0
	hand = 0


func is_holstered() -> bool:
	return current == HOLSTERED


## 手に持っている銃。しまっていれば null。
func current_settings() -> WeaponSettings:
	return null if is_holstered() else slots[current]


func current_state() -> WeaponState:
	return null if is_holstered() else states[current]


## 最後に手に持っていた銃。しまっている間も返す。
func hand_settings() -> WeaponSettings:
	return slots[hand]


func hand_state() -> WeaponState:
	return states[hand]


## 持ち替える。index が HOLSTERED ならしまう。空の枠や、今と同じなら false。
func select(index: int) -> bool:
	if index == current:
		return false
	if index != HOLSTERED and (index < 0 or index >= SLOT_COUNT or slots[index] == null):
		return false
	current = index
	if index != HOLSTERED:
		hand = index
	return true


## settings の銃を持っている枠。持っていなければ -1。
func has(settings: WeaponSettings) -> int:
	return slots.find(settings)


func is_full() -> bool:
	return not slots.has(null)


## 落ちている銃に触れた。同じ銃なら弾を増やし、空いた枠があれば拾う。2丁持っていれば NEEDS_SWAP。
## 拾った銃の弾倉は ammo (負なら満タン)、予備は reserve。
func take(settings: WeaponSettings, reserve: int, ammo: int = -1) -> TakeResult:
	var owned: int = has(settings)
	if owned >= 0:
		return TakeResult.AMMO if states[owned].add_reserve(settings.pickup_ammo) > 0 else TakeResult.NONE
	var empty: int = slots.find(null)
	if empty < 0:
		return TakeResult.NEEDS_SWAP
	_put(empty, settings, reserve, ammo)
	return TakeResult.ADDED


## 手に持っている銃 (しまっていれば、最後に持っていた銃) を settings と入れ替え、それを手に持つ。
## 置いた銃を返す。同じ銃を持っていれば入れ替えない (null)。
func swap(settings: WeaponSettings, reserve: int, ammo: int = -1) -> WeaponSettings:
	if has(settings) >= 0:
		return null
	var dropped: WeaponSettings = slots[hand]
	_put(hand, settings, reserve, ammo)
	current = hand
	return dropped


func _put(index: int, settings: WeaponSettings, reserve: int, ammo: int = -1) -> void:
	slots[index] = settings
	states[index] = WeaponState.new(settings)
	states[index].reserve = reserve
	if ammo >= 0:
		states[index].ammo = mini(ammo, settings.magazine_size)
