class_name Weapon
extends Node3D
## カメラの子に置き、画面中央へ撃つ。手元の銃の絵と効果音も扱う。

## 弾が何かに当たったとき。damaged は敵や的なら true、weak は弱点に当たったなら true。
signal shot_landed(damaged: bool, downed: bool, weak: bool)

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

var _kick: float = 0.0
var _flash_left: float = 0.0

@onready var _player: Player = owner as Player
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


func _ready() -> void:
	state = WeaponState.new(settings)
	state.reload_finished.connect(_reload_end_sound.play)


func _unhandled_input(event: InputEvent) -> void:
	if not _can_use():
		return
	if event.is_action_pressed("shoot"):
		state.request_fire()
	elif event.is_action_pressed("reload"):
		reload()


func _physics_process(delta: float) -> void:
	if not _can_use():
		return
	match state.advance(delta):
		WeaponState.FireResult.FIRED:
			_fire()
		WeaponState.FireResult.EMPTY:
			_empty_sound.play()
			reload()


func _process(delta: float) -> void:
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
	_reload_end_sound.play()


func _can_use() -> bool:
	return equipped and _player.health > 0


func reload() -> void:
	if state.start_reload():
		_reload_start_sound.play()


func _fire() -> void:
	# 反動を加える前の、いま画面に見えている向きへ撃つ。
	var from: Vector3 = global_position
	var to: Vector3 = from - global_basis.z * settings.max_range
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from, to, 0b11, [_player.get_rid()]
	)
	query.collide_with_areas = true
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)

	_shoot_sound.play()
	# のぞき込んでいる間は、反動も銃の跳ね上がりも小さい。
	var steady: float = lerpf(1.0, settings.ads_recoil_multiplier, _player.aim_amount)
	_kick = settings.gun_kick * steady
	_flash_left = FLASH_TIME
	_flash.rotation = (randi() % 4) * PI / 2.0
	_player.add_recoil(settings.recoil_angle * steady, settings.recoil_recovery_time)
	if not hit.is_empty():
		_land(hit)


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
		downed = collider.call("take_damage", roundi(settings.damage * multiplier))
	if downed:
		_player.heal(Skill.kill_heal(_player.skill, _player.skill_settings))
	if weak:
		_headshot_sound.play()
	if downed:
		_down_sound.play()
	elif damaged and not weak:
		_hit_sound.play()
	elif not damaged:
		_wall_sound.play()
	var impact: Impact = IMPACT_SCENE.instantiate() as Impact
	add_child(impact)
	var tint: Color = WALL_COLOR
	if damaged:
		tint = WEAK_COLOR if weak else DAMAGED_COLOR
	impact.start(hit["position"], hit["normal"], tint)
	shot_landed.emit(damaged, downed, weak)
