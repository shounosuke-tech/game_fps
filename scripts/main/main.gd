extends Node
## ステージの進行（プレイ中、死亡、クリア、再開）と、簡易ポーズを管理する。

enum Phase { PLAYING, DEAD, CLEARED, RESTARTING }

# 倒れたときの再開地点。シーンを読み直すと普通の変数は消えるため、static で残す。
static var _checkpoint_scene: String = ""
## 開けた扉 (このノードからの相対パス)。開けた順。
static var _checkpoint_doors: Array[NodePath] = []
static var _checkpoint_armed: bool = false
static var _checkpoint_time: float = 0.0
## 扉を開けた時点の予備の弾と、それまでに拾った物 (このノードからの相対パス)。
static var _checkpoint_reserve: int = 0
static var _checkpoint_taken: Array[NodePath] = []
## 扉を開けた時点で持っていたスキル。
static var _checkpoint_skill: Skill.Id = Skill.Id.NONE

@export var settings: StageSettings

var phase: Phase = Phase.PLAYING
## 開始からの時間 (秒)。ポーズ中は進まない。
var play_time: float = 0.0

var _dead_time: float = 0.0
var _enemies_left: int = 0
var _hint_left: float = 0.0
## 今出している案内の翻訳キー。
var hint_key: String = ""
## このプレイで拾った、ステージに置かれた物。
var _taken: Array[NodePath] = []

@onready var _pause_menu: PauseMenu = $PauseMenu
@onready var _hint_layer: CanvasLayer = $HintLayer
@onready var _hint_label: Label = $HintLayer/Label
@onready var _result: ResultScreen = $ResultScreen
@onready var _player: Player = $World/Player
@onready var _exit: StageExit = $World/StageExit


func _ready() -> void:
	UserSettings.ensure_loaded()
	# 音楽: 敵が気付いている間は戦闘の曲。
	var music: MusicPlayer = MusicPlayer.new()
	music.name = "Music"
	music.watch_enemies = true
	add_child(music)
	_pause_menu.resume_requested.connect(_set_paused.bind(false))
	_pause_menu.quit_requested.connect(_quit_to_title)
	_player.died.connect(_on_player_died)
	_exit.reached.connect(_on_exit_reached)
	_exit.blocked.connect(_show_hint.bind("HINT_EXIT_CLOSED"))
	for zone: Node in get_tree().get_nodes_in_group("hint_zones"):
		(zone as HintZone).entered.connect(_show_hint)
	if _checkpoint_scene != scene_file_path:
		_clear_checkpoint()
	if not _checkpoint_doors.is_empty():
		_resume_from_checkpoint()
	for pickup: Node in get_tree().get_nodes_in_group("pickups"):
		if not pickup.is_queued_for_deletion():
			(pickup as ItemPickup).taken.connect(_on_pickup_taken.bind(get_path_to(pickup)))
	for choice: SkillChoice in find_children("*", "SkillChoice", true, false):
		choice.chosen.connect(_on_skill_chosen)
	for door: Node in get_tree().get_nodes_in_group("stage_doors"):
		(door as StageDoor).opened.connect(_on_door_opened.bind(door))
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		if node.is_queued_for_deletion():
			continue
		_enemies_left += 1
		(node as Enemy).died.connect(_on_enemy_died)
	if _enemies_left == 0:
		_exit.open()
	_set_paused(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and phase == Phase.PLAYING:
		_set_paused(true)


func _process(delta: float) -> void:
	_hint_layer.visible = _hint_left > 0.0 and phase == Phase.PLAYING
	if phase == Phase.PLAYING and not get_tree().paused:
		play_time += delta
		_hint_left = maxf(_hint_left - delta, 0.0)
	elif phase == Phase.DEAD:
		_dead_time += delta
		if _dead_time >= settings.auto_restart_time:
			_restart()


func _input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	var clicked: bool = click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT
	match phase:
		Phase.PLAYING:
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
		Phase.DEAD:
			if not clicked or _dead_time < settings.click_restart_delay:
				return
			_restart()
		Phase.CLEARED:
			if not clicked:
				return
			_restart()
		Phase.RESTARTING:
			return
	get_viewport().set_input_as_handled()


func _on_player_died() -> void:
	if phase != Phase.PLAYING:
		return
	phase = Phase.DEAD
	_checkpoint_time = play_time
	_result.show_death()


func _on_enemy_died() -> void:
	_enemies_left -= 1
	if _enemies_left == 0:
		_exit.open()


func _show_hint(key: String) -> void:
	hint_key = key
	# 案内には、今割り当てているキーの名前を差し込む。
	_hint_label.text = tr(key).format(UserSettings.key_names())
	_hint_left = settings.hint_time


func _on_door_opened(door: StageDoor) -> void:
	_checkpoint_scene = scene_file_path
	_checkpoint_doors.append(get_path_to(door))
	_checkpoint_armed = _player.weapon.equipped
	_checkpoint_reserve = _player.weapon.state.reserve
	_checkpoint_taken = _taken.duplicate()
	_checkpoint_skill = _player.skill


func _on_skill_chosen() -> void:
	_show_hint(Skill.name_key(_player.skill) + "_GOT")


func _on_pickup_taken(path: NodePath) -> void:
	_taken.append(path)


func _on_exit_reached() -> void:
	if phase != Phase.PLAYING:
		return
	phase = Phase.CLEARED
	_clear_checkpoint()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_result.show_clear(play_time)


func _clear_checkpoint() -> void:
	_checkpoint_scene = scene_file_path
	_checkpoint_doors = []
	_checkpoint_armed = false
	_checkpoint_time = 0.0
	_checkpoint_reserve = 0
	_checkpoint_taken = []
	_checkpoint_skill = Skill.Id.NONE


## 開けた扉を開いた状態にし、最後の扉の先から始める。時間は倒れた時点から続ける。
func _resume_from_checkpoint() -> void:
	var last: StageDoor = null
	for door_path: NodePath in _checkpoint_doors:
		last = get_node(door_path) as StageDoor
		last.open_now()
	var respawn: Transform3D = last.respawn_transform()
	_player.global_position = respawn.origin
	_player.yaw = respawn.basis.get_euler().y
	_player.reset_physics_interpolation()
	play_time = _checkpoint_time
	# 拾った物は戻らない。予備の弾は扉を開けた時点の数にし、少なすぎれば最初の数まで足す。
	for path: NodePath in _checkpoint_taken:
		get_node(path).queue_free()
	_taken = _checkpoint_taken.duplicate()
	var weapon: Weapon = _player.weapon
	weapon.state.reserve = maxi(_checkpoint_reserve, weapon.settings.start_reserve)
	_player.skill = _checkpoint_skill
	if _checkpoint_armed:
		for pickup: Node in find_children("*", "WeaponPickup", true, false):
			pickup.queue_free()
		# 拾う前の銃は、置かれた銃が後回しで取り上げるため、その後で持たせる。
		_arm_player.call_deferred()


func _arm_player() -> void:
	_player.weapon.equipped = true


## 一時停止メニューからタイトルへ戻る。再開地点は消す。
func _quit_to_title() -> void:
	phase = Phase.RESTARTING
	_clear_checkpoint()
	Title.go_to(get_tree())


func _restart() -> void:
	phase = Phase.RESTARTING
	# すぐに読み直すと、呼び出し元の処理の途中でこのシーンがなくなるため、後回しにする。
	get_tree().reload_current_scene.call_deferred()


func _set_paused(paused: bool) -> void:
	get_tree().paused = paused
	if paused:
		_pause_menu.open()
	else:
		_pause_menu.close()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED
