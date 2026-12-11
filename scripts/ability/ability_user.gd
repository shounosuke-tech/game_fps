class_name AbilityUser
extends Node
## 対戦の体 (親の Player) に付けて、スキル (Q) と ULT (Z) を使う。状態は AbilityState が数える。
## 体を動かしている側 (部屋、通信なし、参加者の自分の体) は、入力を見て使う。
## 体力やダメージを決めるのは authority の側 (部屋と通信なし) だけ。参加者の手元では、動き (突進) だけを先に行う。
## 置く物 (壁、砲台) は、試合 (VersusMain) が used を受けて出す。

## 技を使った (部屋と通信なしでは、置く物を出し、他の人へ知らせるために使う)
signal used(slot: AbilityState.Slot, settings: AbilitySettings)
## 突進が相手に当たった (当てた人の画面に、当たった印を出すため)
signal landed(downed: bool)
## 突進で相手を押し飛ばした (通信で、押された人の画面へ伝えるため)
signal pushed(target: Player, push: Vector3)

var state: AbilityState
## 体力とダメージを決める側なら true。参加者の手元では false
var authority: bool = true

var _player: Player
## 今の突進の技と、もう当たったか
var _dash: AbilitySettings
var _dash_hit: bool = false
## 続く回復の端数
var _heal_carry: float = 0.0
var _sound: AudioStreamPlayer
var _sound_3d: AudioStreamPlayer3D


func _init(skill: AbilitySettings = null, ult: AbilitySettings = null) -> void:
	state = AbilityState.new(skill, ult)


func _ready() -> void:
	_player = get_parent() as Player
	_player.abilities = state
	_player.died.connect(_on_died)
	_sound = AudioStreamPlayer.new()
	_sound.bus = &"SFX"
	add_child(_sound)
	_sound_3d = AudioStreamPlayer3D.new()
	_sound_3d.bus = &"SFX"
	_sound_3d.unit_size = 8.0
	add_child(_sound_3d)


func _exit_tree() -> void:
	_sound.stop()
	_sound_3d.stop()


func _physics_process(delta: float) -> void:
	var input: PlayerInput = _player.input
	var wants: Array[bool] = [input.skill_pressed, input.ult_pressed]
	input.skill_pressed = false
	input.ult_pressed = false
	if not _player.simulate:
		return
	var alive: bool = _player.health > 0
	state.advance(delta, alive)
	if not alive:
		_dash = null
		return
	for slot: int in 2:
		if wants[slot]:
			use(slot as AbilityState.Slot)
	if _dash and _player.is_dashing():
		_check_dash_hit()
	elif _dash:
		_dash = null
	if authority:
		_heal_over_time(delta)


## 技を使う。使えたら true。
func use(slot: AbilityState.Slot) -> bool:
	if _player.health <= 0 or _player.is_dashing():
		return false
	var settings: AbilitySettings = state.use(slot)
	if settings == null:
		return false
	if authority and settings.heal_amount != 0:
		_player.heal(_player.max_health if settings.heal_amount < 0 else settings.heal_amount)
	if settings.dashes():
		_start_dash(settings)
	if settings.blade and not _player.weapon.holstered:
		_player.weapon.select_slot(Loadout.HOLSTERED)
	play_use_sound(settings)
	used.emit(slot, settings)
	return true


## 使った音。自分の体なら手元で、他の人の体ならその場所で鳴らす。
func play_use_sound(settings: AbilitySettings) -> void:
	if settings.use_sound == null:
		return
	if _player.local:
		_sound.stream = settings.use_sound
		_sound.play()
	else:
		_sound_3d.stream = settings.use_sound
		_sound_3d.play()


## 通信: 部屋から届いた状態を反映する。他の人が新しく使った技は、音を鳴らす。
func apply_packed(data: Array) -> void:
	var fresh: Array[AbilityState.Slot] = state.apply_packed(data)
	if _player.local:
		return
	for slot: AbilityState.Slot in fresh:
		var settings: AbilitySettings = state.settings_of(slot)
		if settings:
			play_use_sound(settings)


func _start_dash(settings: AbilitySettings) -> void:
	var direction: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, _player.yaw)
	if settings.dash_follows_move and not _player.input.move.is_zero_approx():
		direction = PlayerMotion.wish_direction(_player.input.move, _player.yaw)
	_player.start_dash(direction, settings.dash_distance, settings.dash_time)
	_dash = settings
	_dash_hit = false


## 突進中に、前にいる相手に触れたら、威力を与えて押し飛ばし、突進を止める (部屋と通信なしだけ)。
func _check_dash_hit() -> void:
	if not authority or _dash_hit or _dash.hit_damage <= 0:
		return
	var target: Player = dash_target(_player, _dash.hit_reach)
	if target == null:
		return
	_dash_hit = true
	var direction: Vector3 = _player.dash_direction()
	var downed: bool = target.take_damage(_dash.hit_damage, _player)
	if _dash.hit_push > 0.0 and not downed:
		var push: Vector3 = direction * _dash.hit_push + Vector3.UP * _dash.hit_lift
		target.push(push)
		pushed.emit(target, push)
	_player.stop_dash()
	if _player.local:
		_player.weapon.confirm_hit(downed, false)
	landed.emit(downed)


## 突進している player の前で、reach (m) 以内にいる相手。いなければ null。
static func dash_target(player: Player, reach: float) -> Player:
	var center: Vector3 = player.body_center()
	var direction: Vector3 = player.dash_direction()
	var best: Player = null
	var best_distance: float = INF
	for node: Node in player.get_tree().get_nodes_in_group("versus_players"):
		var other: Player = node as Player
		if other == null or other == player or other.health <= 0 or other.is_protected() or other.get_world_3d() != player.get_world_3d():
			continue
		var offset: Vector3 = other.body_center() - center
		var distance: float = offset.length()
		# 後ろの相手には当たらない。
		if distance > reach or Vector3(offset.x, 0.0, offset.z).dot(direction) < 0.0:
			continue
		if distance < best_distance:
			best_distance = distance
			best = other
	return best


func _heal_over_time(delta: float) -> void:
	var rate: float = state.heal_per_second()
	if rate <= 0.0:
		_heal_carry = 0.0
		return
	_heal_carry += rate * delta
	var amount: int = floori(_heal_carry)
	_heal_carry -= amount
	if amount > 0:
		_player.heal(amount)


func _on_died() -> void:
	state.end_effects()
	_dash = null
	_player.stop_dash()
