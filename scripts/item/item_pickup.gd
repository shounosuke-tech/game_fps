class_name ItemPickup
extends Area3D
## 床に置かれた回復の瓶や弾の箱。触れると拾う。満タンで効き目がないときは拾わずに残る。

signal taken

enum Kind { HEALTH, AMMO, DROPPED_AMMO }

const BOB_HEIGHT: float = 0.06
const BOB_SPEED: float = 3.0

@export var kind: Kind = Kind.AMMO
@export var settings: PickupSettings

## 通信の参加者の画面に出す、見せるだけの物なら true。拾う判定は部屋が行う。
var view_only: bool = false
## 最後に拾った人と、増えた予備の弾の数。
var taker: Player = null
var ammo_given: int = 0

var _time: float = 0.0
var _player: Player

@onready var _sprite: Sprite3D = $Sprite
@onready var _sprite_y: float = _sprite.position.y
@onready var _sound: AudioStreamPlayer = $Sound


func _ready() -> void:
	add_to_group("pickups")
	_time = randf() * TAU


func _physics_process(_delta: float) -> void:
	# 満タンで拾えなかった後も、効き目が出しだい拾えるよう、重なっている間は毎回試す。
	if not monitoring or view_only:
		return
	for body: Node3D in get_overlapping_bodies():
		var player: Player = body as Player
		if player and _apply(player):
			taker = player
			take(player.local)
			return


func _process(delta: float) -> void:
	_time += delta
	_sprite.position.y = _sprite_y + sin(_time * BOB_SPEED) * BOB_HEIGHT


## 効き目を与えたら true を返す。
func _apply(player: Player) -> bool:
	match kind:
		Kind.HEALTH:
			return player.heal(settings.health_amount) > 0
		Kind.AMMO:
			return _give_ammo(player, settings.ammo_amount)
		Kind.DROPPED_AMMO:
			# 倒れた人が落とした弾は、拾った人が手に持っている銃の弾になる。量は銃ごとに決める。
			var amount: int = settings.dropped_ammo_amount
			if player.weapon.settings.pickup_ammo > 0:
				amount = player.weapon.settings.pickup_ammo
			return _give_ammo(player, amount)
	return false


func _give_ammo(player: Player, amount: int) -> bool:
	# 銃を拾う前は、弾を拾えない。
	if not player.weapon.equipped:
		return false
	ammo_given = player.weapon.state.add_reserve(amount)
	return ammo_given > 0


## 拾われた。見せるだけの物は、部屋から知らせが来たときに呼ぶ。
func take(by_local_player: bool) -> void:
	set_deferred("monitoring", false)
	_sprite.hide()
	if by_local_player:
		_sound.play()
	taken.emit()
	# 音を鳴らし終えてから消す。音が出ない環境でも消えるよう、再生の終わりではなく時間で決める。
	get_tree().create_timer(_sound.stream.get_length() + 0.1).timeout.connect(queue_free)
