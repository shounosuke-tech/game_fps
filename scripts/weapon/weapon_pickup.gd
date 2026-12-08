class_name WeaponPickup
extends Area3D
## 床に置かれた銃。これがあるステージでは、拾うまで撃てない。


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_disarm_player.call_deferred()


func _disarm_player() -> void:
	var player: Player = get_tree().get_first_node_in_group("player") as Player
	if player:
		player.weapon.equipped = false


func _on_body_entered(body: Node3D) -> void:
	var player: Player = body as Player
	if player:
		player.weapon.equip()
		queue_free()
