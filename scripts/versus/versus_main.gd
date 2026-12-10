class_name VersusMain
extends Node
## 対戦の試合を進める。参加者 (人1人とボット) を出し、倒した記録、復活、終わりと結果を扱う。
## 今は通信なし (この PC の中だけ)。

enum Phase { PLAYING, ENDED }

const PLAYER_SCENE: PackedScene = preload("res://scenes/versus/versus_player.tscn")
const DROP_SCENE: PackedScene = preload("res://scenes/dropped_ammo.tscn")

@export var settings: VersusSettings
@export var bot_settings: BotSettings

var rules: VersusRules
var phase: Phase = Phase.PLAYING
## 参加者。並びの番号が、決まり (rules) の番号と同じ。
var players: Array[Player] = []
var local_player: Player
var random: RandomNumberGenerator = RandomNumberGenerator.new()

## 倒れた人と、生き返るまでの残り時間
var _respawn_left: Dictionary[Player, float] = {}

@onready var _world: Node3D = $World
@onready var _players_node: Node3D = $World/Players
@onready var _pause_menu: PauseMenu = $PauseMenu
@onready var _hud: VersusHud = $Hud


func _ready() -> void:
	UserSettings.ensure_loaded()
	random.randomize()
	rules = VersusRules.new(settings)
	_pause_menu.resume_requested.connect(_set_paused.bind(false))
	_pause_menu.quit_requested.connect(Title.go_to.bind(get_tree()))
	_hud.again_requested.connect(_play_again)
	_hud.title_requested.connect(Title.go_to.bind(get_tree()))
	local_player = _add_player(true)
	for i: int in settings.bot_count:
		_add_player(false)
	_set_paused(false)
	_update_hud()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and phase == Phase.PLAYING:
		_set_paused(true)


func _physics_process(delta: float) -> void:
	if phase != Phase.PLAYING or get_tree().paused:
		return
	for player: Player in _respawn_left.keys():
		_respawn_left[player] -= delta
		if _respawn_left[player] <= 0.0:
			_respawn_left.erase(player)
			player.respawn(_spawn_transform(player), settings.spawn_reserve)
	if rules.advance(delta):
		_end()


func _process(_delta: float) -> void:
	if phase == Phase.PLAYING:
		_update_hud()


func _input(event: InputEvent) -> void:
	if phase != Phase.PLAYING:
		return
	if get_tree().paused:
		# メニューが使わなかった Esc で再開する。クリックはメニューのボタンへ渡す。
		if not _pause_menu.handle_input(event):
			if event.is_action_pressed("pause"):
				_set_paused(false)
			else:
				return
	elif event.is_action_pressed("pause"):
		_set_paused(true)
	else:
		return
	get_viewport().set_input_as_handled()


## 画面や結果に出す名前。
func display_name(player: Player) -> String:
	if player == local_player:
		return tr("VERSUS_YOU")
	return tr("VERSUS_BOT").format({"n": players.find(player)})


func id_of(player: Player) -> int:
	return players.find(player)


func _add_player(is_local: bool) -> Player:
	var player: Player = PLAYER_SCENE.instantiate() as Player
	player.local = is_local
	player.max_health = settings.player_health
	player.name = "Player%d" % players.size()
	if not is_local:
		var bot: BotController = BotController.new()
		bot.name = "Bot"
		bot.settings = bot_settings
		bot.random.seed = random.randi()
		player.add_child(bot)
	players.append(player)
	rules.add_player()
	_players_node.add_child(player)
	player.respawn(_spawn_transform(player), settings.spawn_reserve)
	player.died.connect(_on_player_died.bind(player))
	return player


## 他の人からいちばん遠い復活地点。
func _spawn_transform(player: Player) -> Transform3D:
	var markers: Array[Node] = get_tree().get_nodes_in_group("spawn_points")
	var spots: Array[Vector3] = []
	for marker: Node in markers:
		spots.append((marker as Node3D).global_position)
	var others: Array[Vector3] = []
	for other: Player in players:
		if other != player and other.is_inside_tree() and other.health > 0:
			others.append(other.global_position)
	var index: int = VersusRules.choose_spawn(spots, others, random)
	return (markers[index] as Node3D).global_transform


func _on_player_died(victim: Player) -> void:
	if phase != Phase.PLAYING:
		return
	var killer: Player = victim.last_attacker as Player
	rules.on_kill(id_of(killer) if killer else -1, id_of(victim))
	_respawn_left[victim] = settings.respawn_delay
	# 倒れた人は、拾える弾を落とす。物理の判定の途中で呼ばれるので、追加は後回しにする。
	var drop: Node3D = DROP_SCENE.instantiate() as Node3D
	drop.position = victim.global_position
	_world.add_child.call_deferred(drop)
	if killer == local_player and victim != local_player:
		_hud.show_notice(tr("VERSUS_YOU_DOWNED").format({"name": display_name(victim)}))
	if rules.finished:
		_end()


func _update_hud() -> void:
	var id: int = id_of(local_player)
	_hud.show_status(rules.time_left, rules.score(id), rules.rank_of(id))
	var killer: Player = local_player.last_attacker as Player
	var by: String = display_name(killer) if killer and killer != local_player else ""
	_hud.show_down(by, _respawn_left.get(local_player, 0.0))


func _end() -> void:
	if phase == Phase.ENDED:
		return
	phase = Phase.ENDED
	_update_hud()
	get_tree().paused = true
	_pause_menu.close()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var rows: Array[Array] = []
	for id: int in rules.ranking():
		rows.append([rules.rank_of(id), display_name(players[id]), rules.score(id), players[id] == local_player])
	_hud.show_result(rows)


func _play_again() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene.call_deferred()


func _set_paused(paused: bool) -> void:
	get_tree().paused = paused
	if paused:
		_pause_menu.open()
	else:
		_pause_menu.close()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED
