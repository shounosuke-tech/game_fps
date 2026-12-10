class_name SkillAltar
extends Node3D
## スキルを1つ置いた台。近づくと説明が出て、調べるキーで選ぶ。

signal picked(skill: Skill.Id)

const BOB_HEIGHT: float = 0.06
const BOB_SPEED: float = 2.0

@export var skill: Skill.Id = Skill.Id.WEAK_POINT
@export var icon: Texture2D

var _time: float = 0.0

@onready var _zone: HintZone = $Zone
@onready var _icon: Sprite3D = $Icon
@onready var _icon_y: float = _icon.position.y


func _ready() -> void:
	_zone.key = Skill.name_key(skill) + "_HINT"
	_icon.texture = icon


func _process(delta: float) -> void:
	_time += delta
	_icon.position.y = _icon_y + sin(_time * BOB_SPEED) * BOB_HEIGHT


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and _player_near():
		get_viewport().set_input_as_handled()
		picked.emit(skill)


func _player_near() -> bool:
	for body: Node3D in _zone.get_overlapping_bodies():
		var player: Player = body as Player
		if player and player.health > 0:
			return true
	return false
