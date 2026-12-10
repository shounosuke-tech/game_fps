class_name Weapon
extends Node3D
## カメラの子に置き、画面中央へ撃つ。持っている銃 (2丁まで) の持ち替えと、
## 銃をしまったときの殴る・蹴るも扱う。手元の銃の絵と効果音も扱う。

## 弾が何かに当たったとき。damaged は敵や的なら true、weak は弱点に当たったなら true。
## 散弾は、1回撃つごとにまとめて1回知らせる。
signal shot_landed(damaged: bool, downed: bool, weak: bool)
## 撃った、または殴った、蹴ったとき。通信で、他の人の画面に撃った様子を出すために使う。
signal fired
## 持っている銃や、手に持つ銃が変わったとき。
signal loadout_changed
## 蹴って相手を押し飛ばしたとき。通信で、押された人の画面へ伝えるために使う。
signal pushed(target: Player, push: Vector3)

## 素手の技
enum Melee { NONE, PUNCH, KICK }

const IMPACT_SCENE: PackedScene = preload("res://scenes/impact.tscn")
const FLASH_TIME: float = 0.05
const KICK_RECOVERY_TIME: float = 0.06
const JAB_RECOVERY_TIME: float = 0.08
const RELOAD_DROP: float = 50.0
const DAMAGED_COLOR: Color = Color("f2c14e")
const WEAK_COLOR: Color = Color("e8433f")
const WALL_COLOR: Color = Color("f4f0e0")
## 手元の絵 (画面全体の絵を並べた物) の並び
const FRAME_IDLE: int = 0
const FRAME_FIRE: int = 1
const FRAME_CYCLE: int = 2
const FRAME_RELOAD_OUT: int = 3
const FRAME_RELOAD_IN: int = 4
## 素手の絵の並び
const FIST_IDLE: int = 0
const FIST_PUNCH: int = 1
const FIST_KICK: int = 2
## 撃った瞬間の絵 (遊底が下がった所) を見せる時間 (秒)
const FIRE_FRAME_TIME: float = 0.06
## 殴った、蹴った絵を見せる時間 (秒)
const MELEE_FRAME_TIME: float = 0.2
## リロード中に、画面全体の絵を下げる量 (ドット)
const RELOAD_LOWER: float = 14.0
## のぞき込み始めに、腰だめの絵を中央の下へずらす量 (ドット)
const ADS_SHIFT: Vector2 = Vector2(-30, 40)
## のぞき込んだ絵が下から上がってくる量 (ドット)
const ADS_RISE: float = 50.0
## 1人用の射的銃 (絵の中心を置く銃) の、手元の位置
const CENTERED_REST: Vector2 = Vector2(160, 156)
## 左利きの設定で、手元の画面を左右反転する変換
const MIRROR: Transform2D = Transform2D(Vector2(-1, 0), Vector2(0, 1), Vector2(320, 0))

## 最初に持つ銃。生き返ったときも、この銃だけを持つ
@export var start_settings: WeaponSettings
## 銃をしまったときの、殴る、蹴るの数値
@export var fist_settings: FistSettings

## 持っている銃と、手に持っている銃
var loadout: Loadout = Loadout.new()
## 手に持っている銃。しまっている間は、最後に持っていた銃
var settings: WeaponSettings:
	get:
		return loadout.hand_settings()
## 手に持っている銃の弾の状態。しまっている間は、最後に持っていた銃の状態
var state: WeaponState:
	get:
		return loadout.hand_state()
	set(value):
		loadout.states[loadout.hand] = value
## 銃をしまっていて、素手なら true
var holstered: bool:
	get:
		return loadout.is_holstered()
## 銃を持っているか。持っていない間は撃てない (1人用で、銃を拾う前)。
var equipped: bool = true
## 弾の当たり先を決める処理。空なら、今の物理の世界へ光線を飛ばす。
## 通信では、部屋が撃った人の画面に合わせて巻き戻して決めたり、参加者の画面では壁だけに当てたりする。
## 受け取るのは (撃つ位置, 届く先)、返すのは intersect_ray と同じ形の辞書。
var resolver: Callable = Callable()
## 最後に振った素手の技
var last_melee: Melee = Melee.NONE

var _kick: float = 0.0
var _jab: float = 0.0
var _flash_left: float = 0.0
## 持ち替えて、使えるようになるまでの残り時間と、その全体 (秒)
var _draw_left: float = 0.0
var _draw_total: float = 1.0
## ポンプやボルトの音を鳴らすまでの残り時間 (秒)。負なら鳴らさない
var _cycle_left: float = -1.0
var _melee_cooldown: float = 0.0
var _melee_buffer: float = -1.0
## 撃った瞬間の絵、ポンプやボルトの絵、殴る・蹴るの絵を見せる残り時間 (秒)
var _fire_frame_left: float = 0.0
var _cycle_show_left: float = 0.0
var _melee_frame_left: float = 0.0
## このリロードで鳴らした音 (1: 弾倉を抜く、2: 入れる) と、撃ち尽くしてから始めたか
var _reload_marks: int = 0
var _reload_from_empty: bool = false
## 前の更新の弾倉の弾 (1発ずつ込める銃で、込めた音を鳴らすため)
var _last_ammo: int = 0
## 手元の銃の基準の位置
var _gun_base: Vector2 = CENTERED_REST
## リロードの終わりの音をつないだ弾の状態
var _watched: WeaponState

@onready var _player: Player = owner as Player
@onready var _view: CanvasLayer = $View
@onready var _gun: Node2D = $View/Gun
@onready var _sprite: Sprite2D = $View/Gun/Sprite
@onready var _ads_sprite: Sprite2D = $View/Gun/AdsSprite
@onready var _default_texture: Texture2D = _sprite.texture
@onready var _flash: Sprite2D = $View/Gun/Flash
@onready var _light: OmniLight3D = $MuzzleLight
@onready var _shoot_sound: AudioStreamPlayer = $ShootSound
@onready var _default_shoot: AudioStream = _shoot_sound.stream
@onready var _cycle_sound: AudioStreamPlayer = $CycleSound
@onready var _reload_sound: AudioStreamPlayer = $ReloadSound
@onready var _melee_sound: AudioStreamPlayer = $MeleeSound
@onready var _hit_sound: AudioStreamPlayer = $HitSound
@onready var _headshot_sound: AudioStreamPlayer = $HeadshotSound
@onready var _down_sound: AudioStreamPlayer = $DownSound
@onready var _wall_sound: AudioStreamPlayer = $WallSound
@onready var _empty_sound: AudioStreamPlayer = $EmptySound
@onready var _reload_start_sound: AudioStreamPlayer = $ReloadStartSound
@onready var _reload_end_sound: AudioStreamPlayer = $ReloadEndSound
## 他の人が撃った音。自分以外の銃は、この音だけを鳴らす。
@onready var _shoot_sound_3d: AudioStreamPlayer3D = $ShootSound3D


func _ready() -> void:
	loadout.reset(start_settings, start_settings.start_reserve)
	_show_current()


func _physics_process(delta: float) -> void:
	# 撃つ、リロード、持ち替えの入力は、体 (Player) が受け取ったものを使い、使ったら消す。
	var input: PlayerInput = _player.input
	var shoot: bool = input.shoot_pressed
	var held: bool = input.shoot_held
	var reload_now: bool = input.reload_pressed
	var select: int = input.select
	input.shoot_pressed = false
	input.reload_pressed = false
	input.select = PlayerInput.SELECT_NONE
	# 調べる (銃の入れ替え) は、試合が先に使う。
	input.interact_pressed = false
	_watch_state()
	if not _can_use():
		return
	if select != PlayerInput.SELECT_NONE:
		select_slot(select)
	_draw_left = maxf(_draw_left - delta, 0.0)
	_advance_cycle(delta)
	if holstered:
		_advance_fists(shoot, delta)
		return
	if shoot:
		state.request_fire()
	if reload_now:
		reload()
	match state.advance(delta, held and settings.automatic):
		WeaponState.FireResult.FIRED:
			_fire()
		WeaponState.FireResult.EMPTY:
			_play(_empty_sound)
			reload()
	_update_reload_sounds()


func _process(delta: float) -> void:
	_view.visible = _player.local
	# スコープをのぞいている間は、手元の銃を隠す。
	var scoped: bool = not holstered and settings.scope and _player.aim_amount > 0.9
	_gun.visible = _can_use() and not scoped
	if _player.local:
		# 左利きの設定では、手元の画面を左右反転する。
		_view.transform = MIRROR if UserSettings.left_handed else Transform2D.IDENTITY
	_kick *= exp(-delta / KICK_RECOVERY_TIME)
	_jab *= exp(-delta / JAB_RECOVERY_TIME)
	_flash_left = maxf(_flash_left - delta, 0.0)
	_fire_frame_left = maxf(_fire_frame_left - delta, 0.0)
	_cycle_show_left = maxf(_cycle_show_left - delta, 0.0)
	_melee_frame_left = maxf(_melee_frame_left - delta, 0.0)
	_flash.visible = _flash_left > 0.0 and not holstered
	_light.visible = _flash.visible
	# 持ち替えた直後は、銃を画面の下へ下げる。
	var drop: float = _draw_left / _draw_total * RELOAD_DROP
	_ads_sprite.visible = false
	_sprite.visible = true
	if holstered:
		_pose_fists(drop)
	elif settings.view_frames <= 1:
		_pose_centered(drop)
	else:
		_pose_full(drop)


## 素手の絵。殴った、蹴った直後は、その絵にする。
func _pose_fists(drop: float) -> void:
	_sprite.frame = FIST_IDLE
	if _melee_frame_left > 0.0:
		_sprite.frame = FIST_KICK if last_melee == Melee.KICK else FIST_PUNCH
	_gun.position = (_gun_base + Vector2(0.0, drop - _jab)).round()


## 絵の中心を置く銃 (1人用の射的銃)。リロード中は下げ、のぞき込むと持ち上げる。
func _pose_centered(drop: float) -> void:
	drop = maxf(drop, minf(sin(state.reload_progress() * PI) * 2.0, 1.0) * RELOAD_DROP)
	var raise: float = settings.ads_gun_raise * _player.aim_amount
	_gun.position = (_gun_base + Vector2(0.0, _kick + drop - raise - _jab)).round()
	_flash.position = settings.muzzle_point


## 画面全体の絵を並べた銃。撃つ、ポンプやボルト、リロードの場面に合わせて絵を選ぶ。
func _pose_full(drop: float) -> void:
	var frame: int = FRAME_IDLE
	var offset: Vector2 = Vector2(0.0, _kick + drop)
	if state.is_reloading():
		var progress: float = state.reload_progress()
		if settings.reload_one_by_one:
			# 1発ずつ: 弾を持った手と、込める手を繰り返す。
			frame = FRAME_RELOAD_OUT if progress < 0.5 else FRAME_RELOAD_IN
			offset.y += RELOAD_LOWER
		else:
			# 下げている途中で、弾倉を抜いた絵、入れる絵に切り替える。
			if progress >= 0.15 and progress < 0.85:
				frame = FRAME_RELOAD_OUT if progress < 0.55 else FRAME_RELOAD_IN
			offset.y += clampf(minf(progress, 1.0 - progress) / 0.15, 0.0, 1.0) * RELOAD_LOWER
	elif _cycle_show_left > 0.0:
		frame = FRAME_CYCLE
	elif _fire_frame_left > 0.0:
		frame = FRAME_FIRE
	elif settings.slide_lock and state.ammo == 0:
		# 撃ち尽くすと、遊底が下がったまま止まる。
		frame = FRAME_CYCLE
	_sprite.frame = frame
	var aim: float = _player.aim_amount
	var ads: bool = settings.ads_texture != null and aim >= 0.5 and not state.is_reloading()
	if ads:
		# のぞき込んだ絵が、下から上がってくる。
		_sprite.visible = false
		_ads_sprite.visible = true
		offset = Vector2(0.0, ADS_RISE * (1.0 - (aim - 0.5) / 0.5) + _kick * 0.5)
		_flash.position = settings.ads_muzzle_point
	else:
		offset += ADS_SHIFT * minf(aim / 0.5, 1.0)
		_flash.position = settings.muzzle_point
	_gun.position = (_gun_base + offset).round()


func equip() -> void:
	equipped = true
	_play(_reload_end_sound)


## 生き返ったときに、最初の銃だけを持ち、弾倉を満たし、予備の弾を指定の数にする。
func reset_for_spawn(reserve: int) -> void:
	loadout.reset(start_settings, reserve)
	_kick = 0.0
	_jab = 0.0
	_flash_left = 0.0
	_draw_left = 0.0
	_cycle_left = -1.0
	_melee_cooldown = 0.0
	_melee_buffer = -1.0
	_show_current()
	loadout_changed.emit()


## 持ち替える。index は枠の番号、Loadout.HOLSTERED ならしまう。
## しまっているときにしまう操作をすると、最後に持っていた銃を出す。
func select_slot(index: int) -> void:
	if index == Loadout.HOLSTERED and holstered:
		index = loadout.hand
	var previous: WeaponState = loadout.current_state()
	if not loadout.select(index):
		return
	if previous:
		previous.cancel_reload()
	_start_draw()


## 落ちている銃に触れた。空いた枠に拾ったら、その銃に持ち替える。
func take(gun: WeaponSettings, reserve: int, ammo: int = -1) -> Loadout.TakeResult:
	var previous: WeaponState = loadout.current_state()
	var result: Loadout.TakeResult = loadout.take(gun, reserve, ammo)
	match result:
		Loadout.TakeResult.ADDED:
			loadout.select(loadout.has(gun))
			if previous:
				previous.cancel_reload()
			_start_draw()
		Loadout.TakeResult.AMMO:
			_play(_reload_end_sound)
	return result


## 手に持っている銃を gun と入れ替える。置いた銃を返す。
func swap(gun: WeaponSettings, reserve: int, ammo: int = -1) -> WeaponSettings:
	var previous: WeaponState = loadout.current_state()
	var dropped: WeaponSettings = loadout.swap(gun, reserve, ammo)
	if dropped:
		if previous:
			previous.cancel_reload()
		_start_draw()
	return dropped


func _start_draw() -> void:
	_draw_total = fist_settings.draw_time if holstered else settings.draw_time
	_draw_left = _draw_total
	_cycle_left = -1.0
	if holstered:
		_melee_cooldown = maxf(_melee_cooldown, _draw_total)
		_melee_buffer = -1.0
	else:
		state.delay(_draw_total)
	_play(_reload_end_sound)
	_show_current()
	loadout_changed.emit()


## 手元の絵と音を、手に持っている物に合わせる。
func _show_current() -> void:
	_fire_frame_left = 0.0
	_cycle_show_left = 0.0
	if holstered:
		_set_view(fist_settings.view_texture, 3)
		return
	_set_view(settings.view_texture if settings.view_texture else _default_texture, settings.view_frames)
	_ads_sprite.texture = settings.ads_texture
	var sound: AudioStream = settings.shoot_sound if settings.shoot_sound else _default_shoot
	_shoot_sound.stream = sound
	_shoot_sound_3d.stream = sound
	_cycle_sound.stream = settings.cycle_sound


## 手元の絵を変える。frames が 1 なら絵の中心を手元の位置に、2以上なら画面全体の絵として左上に置く。
func _set_view(texture: Texture2D, frames: int) -> void:
	_sprite.texture = texture
	_sprite.hframes = frames
	_sprite.frame = 0
	_sprite.centered = frames <= 1
	_gun_base = CENTERED_REST if frames <= 1 else Vector2.ZERO


## 手に持っている銃の弾の状態が入れ替わったら、リロードの終わりの音をつなぎ直す。
func _watch_state() -> void:
	if state == _watched:
		return
	if _watched and _watched.reload_finished.is_connected(_on_reload_finished):
		_watched.reload_finished.disconnect(_on_reload_finished)
	_watched = state
	_watched.reload_finished.connect(_on_reload_finished)
	_last_ammo = state.ammo


## 手元で鳴らす音。自分の銃のときだけ鳴らす。
func _play(sound: AudioStreamPlayer) -> void:
	if _player.local:
		sound.play()


func _can_use() -> bool:
	return equipped and _player.health > 0


func reload() -> void:
	if holstered:
		return
	var from_empty: bool = state.ammo == 0
	if state.start_reload():
		_reload_marks = 0
		_reload_from_empty = from_empty
		if not settings.mag_out_sound:
			_play(_reload_start_sound)


## リロードが終わった。撃ち尽くしてからなら遊底やレバーを引く音、そうでなければ終わりの音。
func _on_reload_finished() -> void:
	if _reload_from_empty and settings.rack_sound:
		_play_stream(settings.rack_sound)
	elif not settings.mag_in_sound:
		_play(_reload_end_sound)


## リロードの途中の音 (弾倉を抜く、入れる、1発込める)。
func _update_reload_sounds() -> void:
	if settings.reload_one_by_one:
		if state.ammo > _last_ammo and settings.mag_in_sound:
			_play_stream(settings.mag_in_sound)
	elif state.is_reloading():
		var progress: float = state.reload_progress()
		if progress >= 0.15 and _reload_marks & 1 == 0:
			_reload_marks |= 1
			if settings.mag_out_sound:
				_play_stream(settings.mag_out_sound)
		if progress >= 0.55 and _reload_marks & 2 == 0:
			_reload_marks |= 2
			if settings.mag_in_sound:
				_play_stream(settings.mag_in_sound)
	_last_ammo = state.ammo


## 銃ごとのリロードの音を、手元で鳴らす。
func _play_stream(stream: AudioStream) -> void:
	if _player.local:
		_reload_sound.stream = stream
		_reload_sound.play()


func _advance_cycle(delta: float) -> void:
	if _cycle_left < 0.0:
		return
	_cycle_left -= delta
	if _cycle_left < 0.0:
		# ポンプやボルトを引く。散弾銃と狙撃銃は、ここで薬莢が飛ぶ。
		_cycle_show_left = settings.cycle_show_time
		if _cycle_sound.stream:
			_play(_cycle_sound)
		if settings.eject_on_cycle:
			_eject()


func _fire() -> void:
	# 反動を加える前の、いま画面に見えている向きへ撃つ。
	# カメラは描画のたびに動くので、物理の更新の時点の目の位置と向きを、体から直接もらう。
	var from: Vector3 = _player.eye_position()
	var aim: Vector3 = _player.aim_direction()
	var spread: float = settings.ads_spread if _player.is_aiming else settings.hip_spread
	var damaged: bool = false
	var downed: bool = false
	var weak: bool = false
	var touched: bool = false
	for pellet: int in settings.pellets:
		var direction: Vector3 = Ballistics.spread_direction(aim, spread, Ballistics.seed_for(state.shots_fired, pellet))
		var hit: Dictionary = _resolve(from, from + direction * settings.max_range)
		if hit.is_empty():
			continue
		touched = true
		var result: Array[bool] = _land(hit, from)
		damaged = damaged or result[0]
		downed = downed or result[1]
		weak = weak or result[2]
	fired.emit()

	if _player.local:
		_shoot_sound.play()
	else:
		_shoot_sound_3d.play()
	_cycle_left = settings.cycle_delay if settings.cycle_sound else -1.0
	_fire_frame_left = FIRE_FRAME_TIME
	if not settings.eject_on_cycle:
		_eject()
	# のぞき込んでいる間は、反動も銃の跳ね上がりも小さい。
	var steady: float = lerpf(1.0, settings.ads_recoil_multiplier, _player.aim_amount)
	_kick = settings.gun_kick * steady
	_flash_left = FLASH_TIME
	_flash.rotation = (randi() % 4) * PI / 2.0
	_player.add_recoil(settings.recoil_angle * steady, settings.recoil_recovery_time)
	if touched:
		_feedback(damaged, downed, weak)


func _resolve(from: Vector3, to: Vector3) -> Dictionary:
	return resolver.call(from, to) if resolver.is_valid() else cast(from, to, 0b11)


## 今の物理の世界で、from から to へ光線を飛ばす。自分の体には当たらない。
func cast(from: Vector3, to: Vector3, mask: int) -> Dictionary:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, mask, _player.own_rids())
	query.collide_with_areas = true
	return get_world_3d().direct_space_state.intersect_ray(query)


## 通信: 他の人が撃った様子 (音と光) だけを出す。gun が null なら素手の技 (melee)。
func show_remote_fire(gun: WeaponSettings, melee: Melee = Melee.NONE) -> void:
	if gun == null:
		_shoot_sound_3d.stream = fist_settings.kick_sound if melee == Melee.KICK else fist_settings.punch_sound
		_shoot_sound_3d.play()
		return
	_shoot_sound_3d.stream = gun.shoot_sound if gun.shoot_sound else _default_shoot
	_shoot_sound_3d.play()
	_flash_left = FLASH_TIME


## 通信: 部屋が「当たった」と知らせてきたとき、当たった音と照準の印を出す。
func confirm_hit(downed: bool, weak: bool) -> void:
	_feedback(true, downed, weak)


## 当たった音を鳴らし、照準の印のために知らせる。
func _feedback(damaged: bool, downed: bool, weak: bool) -> void:
	if weak:
		_play(_headshot_sound)
	if downed:
		_play(_down_sound)
	elif damaged and not weak:
		_play(_hit_sound)
	elif not damaged:
		_play(_wall_sound)
	shot_landed.emit(damaged, downed, weak)


## 1粒の弾が当たった。威力を与え、当たった跡を出す。[damaged, downed, weak] を返す。
func _land(hit: Dictionary, from: Vector3) -> Array[bool]:
	var collider: Object = hit["collider"]
	# 生き返った直後で守られている相手は、壁と同じ扱いにする (当たった印を出さない)。
	var damaged: bool = collider.has_method("take_damage") and not _is_protected(collider)
	var downed: bool = false
	var hitbox: Hitbox = collider as Hitbox
	var weak: bool = hitbox != null and hitbox.is_weak_point
	if damaged:
		var multiplier: float = Ballistics.falloff(settings, from.distance_to(hit["position"]))
		if weak:
			multiplier *= Skill.weak_point_multiplier(
				settings.weak_point_multiplier, _player.skill, _player.skill_settings
			)
		downed = collider.call("take_damage", maxi(roundi(settings.damage * multiplier), 1), _player)
	if downed:
		_player.heal(Skill.kill_heal(_player.skill, _player.skill_settings))
	var impact: Impact = IMPACT_SCENE.instantiate() as Impact
	add_child(impact)
	var tint: Color = WALL_COLOR
	if damaged:
		tint = WEAK_COLOR if weak else DAMAGED_COLOR
	impact.start(hit["position"], hit["normal"], tint)
	return [damaged, downed, weak]


# --- 素手 ---------------------------------------------------------------


func _advance_fists(shoot: bool, delta: float) -> void:
	_melee_cooldown = maxf(_melee_cooldown - delta, 0.0)
	if shoot:
		_melee_buffer = fist_settings.buffer_time
	if _melee_buffer >= 0.0 and is_zero_approx(_melee_cooldown):
		_melee_buffer = -1.0
		# 空中ではキックになる。
		_swing(Melee.PUNCH if _player.is_on_floor() else Melee.KICK)
	_melee_buffer = maxf(_melee_buffer - delta, -1.0)


func _swing(melee: Melee) -> void:
	var kick: bool = melee == Melee.KICK
	last_melee = melee
	_melee_frame_left = MELEE_FRAME_TIME
	_melee_cooldown = fist_settings.kick_interval if kick else fist_settings.punch_interval
	_jab = fist_settings.jab_distance
	var from: Vector3 = _player.eye_position()
	var aim: Vector3 = _player.aim_direction()
	var reach: float = fist_settings.kick_range if kick else fist_settings.punch_range
	var hit: Dictionary = _resolve(from, from + aim * reach)
	fired.emit()
	var sound: AudioStream = fist_settings.kick_sound if kick else fist_settings.punch_sound
	if _player.local:
		_melee_sound.stream = sound
		_melee_sound.play()
	else:
		_shoot_sound_3d.stream = sound
		_shoot_sound_3d.play()
	if hit.is_empty():
		return
	var collider: Object = hit["collider"]
	if not collider.has_method("take_damage") or _is_protected(collider):
		_feedback(false, false, false)
		return
	var downed: bool = collider.call("take_damage", fist_settings.kick_damage if kick else fist_settings.punch_damage, _player)
	if downed:
		_player.heal(Skill.kill_heal(_player.skill, _player.skill_settings))
	var target: Player = _player_of(collider)
	if kick and target and not downed:
		var push: Vector3 = Vector3(aim.x, 0.0, aim.z).normalized() * fist_settings.kick_push
		push.y = fist_settings.kick_lift
		target.push(push)
		pushed.emit(target, push)
	_feedback(true, downed, false)


## 当たった物が人の体 (当たり判定を含む) なら、その人。
func _player_of(collider: Object) -> Player:
	if collider is Hitbox:
		return (collider as Node).owner as Player
	return collider as Player


func _is_protected(collider: Object) -> bool:
	var target: Player = _player_of(collider)
	return target != null and target.is_protected()


## 手元の画面で、排莢口から薬莢を飛ばす。自分の銃だけ。
func _eject() -> void:
	if not _player.local or settings.casing_texture == null or settings.view_frames <= 1 or not _gun.visible:
		return
	var casing: Casing = Casing.new()
	_view.add_child(casing)
	var at: Vector2 = _gun.position + settings.eject_point
	if _player.aim_amount >= 0.5:
		at = Vector2(196, 150)
	casing.start(settings.casing_texture, at, Vector2(randf_range(70.0, 110.0), randf_range(-150.0, -100.0)))
