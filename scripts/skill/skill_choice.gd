class_name SkillChoice
extends Node3D
## 子に置いたスキルの台をまとめる。1つ選ぶと、プレイヤーにそのスキルを与え、台をすべて消す。

signal chosen

@onready var _sound: AudioStreamPlayer = $Sound


func _ready() -> void:
	for altar: SkillAltar in altars():
		altar.picked.connect(_on_picked)


func altars() -> Array[SkillAltar]:
	var list: Array[SkillAltar] = []
	for child: Node in get_children():
		if child is SkillAltar and not child.is_queued_for_deletion():
			list.append(child)
	return list


func _on_picked(skill: Skill.Id) -> void:
	var player: Player = get_tree().get_first_node_in_group("player") as Player
	player.skill = skill
	_sound.play()
	for altar: SkillAltar in altars():
		altar.queue_free()
	chosen.emit()
