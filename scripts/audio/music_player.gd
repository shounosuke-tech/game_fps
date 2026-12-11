class_name MusicPlayer
extends Node
## 探索と戦闘の2曲を同時に流し、音量を入れ替えて切り替える (曲の途中から自然につながる)。
## 戦っているかは fighting に毎フレーム入れる。watch_enemies なら、1人用の敵が気付いているかで決める。

const SETTINGS_PATH: String = "res://config/music_settings.tres"
const SILENT_DB: float = -60.0

@export var settings: MusicSettings
## 1人用: 敵が1体でも気付いていれば戦っているとみなす
@export var watch_enemies: bool = false
## タイトル画面: タイトルの曲だけを流し、戦闘の曲には切り替えない
@export var title_screen: bool = false

## 戦っているか (外から入れる)
var fighting: bool = false
var mood: MusicMood

var _explore: AudioStreamPlayer
var _combat: AudioStreamPlayer
## 戦闘の曲の大きさ (0: 探索の曲だけ、1: 戦闘の曲だけ)
var _blend: float = 0.0


func _ready() -> void:
	# 一時停止中も、曲は止めずに流す。
	process_mode = Node.PROCESS_MODE_ALWAYS
	if settings == null:
		settings = load(SETTINGS_PATH) as MusicSettings
	mood = MusicMood.new(settings.combat_hold_time)
	if title_screen:
		_explore = _player(settings.title if settings.title else settings.explore)
		_combat = _player(null)
	else:
		_explore = _player(settings.explore)
		_combat = _player(settings.combat)
	_apply_volume()


func _process(delta: float) -> void:
	if watch_enemies:
		fighting = _enemies_alert()
	if title_screen:
		fighting = false
	mood.advance(delta, fighting)
	_blend = move_toward(_blend, 1.0 if mood.combat else 0.0, delta / settings.fade_time)
	_apply_volume()


## 2曲とも止める (終了する前など)。
func stop() -> void:
	for player: AudioStreamPlayer in [_explore, _combat]:
		player.stop()
	set_process(false)


## 場面を離れる (ゲームを終える) ときに止める。鳴ったまま終えると、音の再生が残り、終了時に漏れの警告が出る。
func _exit_tree() -> void:
	stop()


## 今大きく鳴っている曲 (テストと確認のため)。
func current() -> AudioStream:
	if title_screen:
		return _explore.stream
	return settings.combat if _blend >= 0.5 else settings.explore


func _player(stream: AudioStream) -> AudioStreamPlayer:
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.stream = stream
	player.bus = &"Music"
	add_child(player)
	if stream:
		player.play()
	return player


func _apply_volume() -> void:
	_explore.volume_db = _db(1.0 - _blend)
	_combat.volume_db = _db(_blend)


func _db(amount: float) -> float:
	return settings.volume_db + linear_to_db(amount) if amount > 0.001 else SILENT_DB


func _enemies_alert() -> bool:
	for node: Node in get_tree().get_nodes_in_group("enemies"):
		var enemy: Enemy = node as Enemy
		if enemy and enemy.health > 0 and enemy.brain and enemy.brain.state != EnemyBrain.State.IDLE:
			return true
	return false
