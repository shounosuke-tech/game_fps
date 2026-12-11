class_name MusicSettings
extends Resource
## 音楽の調整値。曲、音量、切り替えの速さ。
## 曲は差し替えてよい (同じ長さでなくてよい。繰り返す設定にした wav か ogg を指す)。

@export var explore: AudioStream
@export var combat: AudioStream
## タイトル画面の曲。空なら探索の曲を使う
@export var title: AudioStream
## 音楽の音量 (dB)。効果音より控えめにする
@export_range(-40.0, 0.0, 0.5) var volume_db: float = -14.0
## 曲を切り替えるときに、前の曲を消して次の曲を上げる時間 (秒)
@export_range(0.1, 5.0, 0.1) var fade_time: float = 1.0
## 戦いが終わってから、探索の曲に戻るまで待つ時間 (秒)。すぐ戻ると落ち着かないため
@export_range(0.0, 20.0, 0.5) var combat_hold_time: float = 4.0
