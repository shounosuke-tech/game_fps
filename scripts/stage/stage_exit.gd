class_name StageExit
extends Area3D
## ステージの出口。開くまでは通れない。

## 開いた出口にプレイヤーが触れた
signal reached
## 閉じた出口にプレイヤーが触れた
signal blocked

@export var open_material: Material

var is_open: bool = false

@onready var _door: MeshInstance3D = $Door
@onready var _lamp: MeshInstance3D = $Lamp
@onready var _light: OmniLight3D = $Light
@onready var _open_sound: AudioStreamPlayer = $OpenSound


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func open() -> void:
	if is_open:
		return
	is_open = true
	_door.material_override = open_material
	_lamp.material_override = open_material
	_light.show()
	_open_sound.play()
	# すでに出口の前に立っている場合。
	for body: Node3D in get_overlapping_bodies():
		_on_body_entered(body)


func _on_body_entered(body: Node3D) -> void:
	var player: Player = body as Player
	if player == null or player.health <= 0:
		return
	if is_open:
		reached.emit()
	else:
		blocked.emit()
