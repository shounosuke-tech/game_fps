class_name Weapon
extends Node3D
## カメラの子に置き、画面中央へ撃つ。手元の銃の絵と効果音も扱う。

## 弾が何かに当たったとき。damaged は敵や的なら true、weak は弱点に当たったなら true。
signal shot_landed(damaged: bool, downed: bool, weak: bool)
## 撃ったとき。通信で、他の人の画面に撃った様子を出すために使う。
signal fired

const IMPACT_SCENE: PackedScene = preload("res://scenes/impact.tscn")
const FLASH_TIME: float = 0.05
const KICK_RECOVERY_TIME: float = 0.06
const RELOAD_DROP: float = 50.0
const DAMAGED_COLOR: Color = Color("f2c14e")
const WEAK_COLOR: Color = Color("e8433f")
const WALL_COLOR: Color = Color("f4f0e0")

@export var settings: WeaponSettings

var state: WeaponState
## 銃を持っているか。持っていない間は撃てない。
var equipped: bool = true
## 弾の当たり先を決める処理。空なら、今の物理の世界へ光線を飛ばす。
## 通信では、部屋が撃った人の画面に合わせて巻き戻して決めたり、参加者の画面では壁だけに当てたりする。
## 受け取るのは (撃つ位置, 届く先)、返すのは intersect_ray と同じ形の辞書。
var resolver: Callable = Callable()

var _kick: float = 0.0
var _flash_left: float = 0.0

@onready var _player: Player = owner as Player
@onready var _view: CanvasLayer = $View
@onready var _gun: Node2D = $View/Gun
@onready var _gun_rest: Vector2 = _gun.position
@onready var _flash: Sprite2D = $View/Gun/Flash
@onready var _light: OmniLight3D = $MuzzleLight
@onready var _shoot_sound: AudioStreamPlayer = $ShootSound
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
	state = WeaponState.new(settings)
	state.reload_finished.connect(_play.bind(_reload_end_sound))


func _physics_process(delta: float) -> void:
	# 撃つとリロードの入力は、体 (Player) が受け取ったものを使い、使ったら消す。
	var input: PlayerInput = _player.input
	var shoot: bool = input.shoot_pressed
	var reload_now: bool = input.reload_pressed
	input.shoot_pressed = false
	input.reload_pressed = false
	if not _can_use():
		return
	if shoot:
		state.request_fire()
	if reload_now:
		reload()
	match state.advance(delta):
		WeaponState.FireResult.FIRED:
			_fire()
		WeaponState.FireResult.EMPTY:
			_play(_empty_sound)
			reload()


func _process(delta: float) -> void:
	_view.visible = _player.local
	_gun.visible = _can_use()
	_kick *= exp(-delta / KICK_RECOVERY_TIME)
	_flash_left = maxf(_flash_left - delta, 0.0)
	_flash.visible = _flash_left > 0.0
	_light.visible = _flash.visible
	# リロード中は銃を画面の下へ下げ、終わりに戻す。
	var drop: float = minf(sin(state.reload_progress() * PI) * 2.0, 1.0) * RELOAD_DROP
	# のぞき込んでいる間は、銃を画面の中央寄りへ持ち上げる。
	var raise: float = settings.ads_gun_raise * _player.aim_amount
	_gun.position = (_gun_rest + Vector2(0.0, _kick + drop - raise)).round()


func equip() -> void:
	equipped = true
	_play(_reload_end_sound)


## 生き返ったときに、弾倉を満たし、予備の弾を指定の数にする。
func reset_for_spawn(reserve: int) -> void:
	state = WeaponState.new(settings)
	state.reload_finished.connect(_play.bind(_reload_end_sound))
	state.reserve = reserve
	_kick = 0.0
	_flash_left = 0.0


## 手元で鳴らす音。自分の銃のときだけ鳴らす。
func _play(sound: AudioStreamPlayer) -> void:
	if _player.local:
		sound.play()


func _can_use() -> bool:
	return equipped and _player.health > 0


func reload() -> void:
	if state.start_reload():
		_play(_reload_start_sound)


func _fire() -> void:
	# 反動を加える前の、いま画面に見えている向きへ撃つ。
	# カメラは描画のたびに動くので、物理の更新の時点の目の位置と向きを、体から直接もらう。
	var from: Vector3 = _player.eye_position()
	var to: Vector3 = from + _player.aim_direction() * settings.max_range
	var hit: Dictionary = resolver.call(from, to) if resolver.is_valid() else cast(from, to, 0b11)
	fired.emit()

	if _player.local:
		_shoot_sound.play()
	else:
		_shoot_sound_3d.play()
	# のぞき込んでいる間は、反動も銃の跳ね上がりも小さい。
	var steady: float = lerpf(1.0, settings.ads_recoil_multiplier, _player.aim_amount)
	_kick = settings.gun_kick * steady
	_flash_left = FLASH_TIME
	_flash.rotation = (randi() % 4) * PI / 2.0
	_player.add_recoil(settings.recoil_angle * steady, settings.recoil_recovery_time)
	if not hit.is_empty():
		_land(hit)


## 今の物理の世界で、from から to へ光線を飛ばす。自分の体には当たらない。
func cast(from: Vector3, to: Vector3, mask: int) -> Dictionary:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, mask, _player.own_rids())
	query.collide_with_areas = true
	return get_world_3d().direct_space_state.intersect_ray(query)


## 通信: 他の人が撃った様子 (音と光) だけを出す。
func show_remote_fire() -> void:
	_shoot_sound_3d.play()
	_flash_left = FLASH_TIME


## 通信: 部屋が「当たった」と知らせてきたとき、当たった音と照準の印を出す。
func confirm_hit(downed: bool, weak: bool) -> void:
	if weak:
		_play(_headshot_sound)
	if downed:
		_play(_down_sound)
	elif not weak:
		_play(_hit_sound)
	shot_landed.emit(true, downed, weak)


func _land(hit: Dictionary) -> void:
	var collider: Object = hit["collider"]
	var damaged: bool = collider.has_method("take_damage")
	var downed: bool = false
	var hitbox: Hitbox = collider as Hitbox
	var weak: bool = hitbox != null and hitbox.is_weak_point
	if damaged:
		var multiplier: float = 1.0
		if weak:
			multiplier = Skill.weak_point_multiplier(
				settings.weak_point_multiplier, _player.skill, _player.skill_settings
			)
		downed = collider.call("take_damage", roundi(settings.damage * multiplier), _player)
	if downed:
		_player.heal(Skill.kill_heal(_player.skill, _player.skill_settings))
	if weak:
		_play(_headshot_sound)
	if downed:
		_play(_down_sound)
	elif damaged and not weak:
		_play(_hit_sound)
	elif not damaged:
		_play(_wall_sound)
	var impact: Impact = IMPACT_SCENE.instantiate() as Impact
	add_child(impact)
	var tint: Color = WALL_COLOR
	if damaged:
		tint = WEAK_COLOR if weak else DAMAGED_COLOR
	impact.start(hit["position"], hit["normal"], tint)
	shot_landed.emit(damaged, downed, weak)
