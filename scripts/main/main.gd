extends Node
## ステージの進行（プレイ中、死亡、クリア、再開）と、簡易ポーズを管理する。

enum Phase { PLAYING, DEAD, CLEARED, RESTARTING }

@export var settings: StageSettings

var phase: Phase = Phase.PLAYING
## 開始からの時間 (秒)。ポーズ中は進まない。
var play_time: float = 0.0

var _dead_time: float = 0.0
var _enemies_left: int = 0
var _hint_left: float = 0.0

@onready var _pause_overlay: CanvasLayer = $PauseOverlay
@onready var _hint_layer: CanvasLayer = $HintLayer
@onready var _hint_label: Label = $HintLayer/Label
@onready var _result: ResultScreen = $ResultScreen
@onready var _player: Player = $World/Player
@onready var _exit: StageExit = $World/StageExit


func _ready() -> void:
	_player.died.connect(_on_player_died)
	_exit.reached.connect(_on_exit_reached)
	_exit.blocked.connect(_show_hint.bind("HINT_EXIT_CLOSED"))
	for zone: Node in get_tree().get_nodes_in_group("hint_zones"):
		(zone as HintZone).entered.connect(_show_hint)
	for door: Node in get_tree().get_nodes_in_group("stage_doors"):
		(door as StageDoor).opened.connect(_on_door_opened)
	for node: Node in get_tree().get_nodes_in_group("enemies"):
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
			if event.is_action_pressed("pause"):
				_set_paused(true)
			elif clicked and get_tree().paused:
				_set_paused(false)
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
	_result.show_death()


func _on_enemy_died() -> void:
	_enemies_left -= 1
	if _enemies_left == 0:
		_exit.open()


func _show_hint(key: String) -> void:
	_hint_label.text = key
	_hint_left = settings.hint_time


func _on_door_opened() -> void:
	# 仮の処理。回復の仕組みを作ったら（段階5-3）なくす。
	_player.health = _player.settings.max_health


func _on_exit_reached() -> void:
	if phase != Phase.PLAYING:
		return
	phase = Phase.CLEARED
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_result.show_clear(play_time)


func _restart() -> void:
	phase = Phase.RESTARTING
	# すぐに読み直すと、呼び出し元の処理の途中でこのシーンがなくなるため、後回しにする。
	get_tree().reload_current_scene.call_deferred()


func _set_paused(paused: bool) -> void:
	get_tree().paused = paused
	_pause_overlay.visible = paused
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED
