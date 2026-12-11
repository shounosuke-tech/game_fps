extends SceneTree
## 音楽 (チップチューン風) を3曲作る。どれも約1分で、いくつかの部分 (A、B など) を順に流し、継ぎ目なく繰り返せる。
## - 探索 (96 BPM、24小節): A (分散した旋律) → A' (旋律が上がり、対旋律が付く) → B (別の和音で、長くのびる旋律)
## - 戦闘 (150 BPM、36小節): A (分散和音と太鼓) → A2 (主旋律が付く) → B (太鼓が半分の速さ、長い音の旋律) → 間奏 (ベースと太鼓だけ) → A3 (1オクターブ上の分散和音と主旋律)
## - タイトル (110 BPM、28小節): 前奏 (和音の分散だけ) → A (旋律) → B (別の和音) → 後奏
## 音は矩形波、三角波、ノイズだけで作る (昔のゲーム機の音源のように)。
## 曲は config/music_settings.tres から指しているので、後で別の曲のファイルに差し替えられる。
## 実行: GODOT --headless --path . -s tools/generate_music.gd

const RATE: int = 22050
const OUT: String = "res://assets/music/"

## 和音 (MIDI の音の番号)。根音、3度、5度
const CHORDS: Dictionary[String, Array] = {
	"Am": [57, 60, 64],
	"F": [53, 57, 60],
	"Dm": [50, 53, 57],
	"E": [52, 56, 59],
	"Em": [52, 55, 59],
	"G": [55, 59, 62],
	"C": [48, 52, 55],
}

var _buffer: PackedFloat32Array = PackedFloat32Array()
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
## 1歩 (16分音符) の長さ (秒)
var _step: float = 0.1


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	_explore()
	_save("music_explore")
	_combat()
	_save("music_combat")
	_title()
	_save("music_title")
	quit()


# --- 探索 ---------------------------------------------------------------


func _explore() -> void:
	_begin(96, 24)
	var a: Array[String] = ["Am", "Am", "F", "F", "Dm", "Dm", "E", "E"]
	var b: Array[String] = ["F", "G", "Em", "Am", "Dm", "Em", "F", "E"]
	# 1小節 (16歩) の中で旋律を鳴らす位置と、和音の何番目の音か (3 なら1つ上の根音)
	var motif: Array[Array] = [[0, 0], [3, 2], [6, 1], [10, 3], [12, 2]]
	var motif_b: Array[Array] = [[0, 2], [4, 1], [8, 0], [11, 1], [14, 2]]
	for bar: int in 24:
		var section: int = bar / 8
		var chord: Array = CHORDS[(b if section == 2 else a)[bar % 8]]
		var at: float = _bar(bar)
		# ベース: 根音を長く、3拍目で1オクターブ上
		_tone(at, 8 * _step, _hz(chord[0] - 24), "triangle", 0.5, 0.32, 0.6)
		_tone(at + 8 * _step, 8 * _step, _hz(chord[0] - 12), "triangle", 0.5, 0.26, 0.6)
		# 刻み: とても小さなノイズを裏拍に。B では2拍目と4拍目に小さな締まった音も
		for hat: int in [2, 6, 10, 14]:
			_noise(at + hat * _step, 0.04, 0.05, 60.0, 1)
		if section == 2:
			for snare: int in [4, 12]:
				_noise(at + snare * _step, 0.08, 0.07, 30.0, 2)
		if section < 2:
			# A、A': 分散した細い旋律に、こだま。A' は1オクターブ上
			var lift: int = 12 if section == 0 else 24
			for note: Array in (motif if bar % 2 == 0 else motif_b):
				var pitch: int = chord[note[1]] if note[1] < 3 else chord[0] + 12
				var when: float = at + note[0] * _step
				_tone(when, 2.5 * _step, _hz(pitch + lift), "pulse", 0.125, 0.15, 5.0)
				_tone(when + 3 * _step, 2.5 * _step, _hz(pitch + lift), "pulse", 0.125, 0.055, 5.0)
			if section == 1:
				# 対旋律: 和音の3度を長くのばす
				_tone(at, 15 * _step, _hz(chord[1]), "pulse", 0.25, 0.07, 0.8, 5.0)
	# B: 長くのびる旋律 (2小節ずつ)
	_melody(_bar(16), [[0, 6, 72], [6, 2, 74], [8, 8, 76], [16, 6, 74], [22, 2, 72], [24, 8, 71]], 0.25, 0.13)
	_melody(_bar(18), [[0, 6, 71], [6, 2, 72], [8, 8, 74], [16, 14, 69]], 0.25, 0.13)
	_melody(_bar(20), [[0, 6, 77], [6, 2, 76], [8, 8, 74], [16, 6, 72], [22, 2, 71], [24, 8, 71]], 0.25, 0.13)
	_melody(_bar(22), [[0, 8, 72], [8, 8, 71], [16, 14, 68]], 0.25, 0.13)


# --- 戦闘 ---------------------------------------------------------------


func _combat() -> void:
	_begin(150, 36)
	var a: Array[String] = ["Am", "Am", "F", "G", "Am", "Am", "F", "E"]
	var b: Array[String] = ["Dm", "Dm", "Am", "Am", "F", "G", "E", "E"]
	var brk: Array[String] = ["Am", "Am", "F", "E"]
	for bar: int in 36:
		var chord: Array
		var part: String
		if bar < 16:
			chord = CHORDS[a[bar % 8]]
			part = "A"
		elif bar < 24:
			chord = CHORDS[b[bar - 16]]
			part = "B"
		elif bar < 28:
			chord = CHORDS[brk[bar - 24]]
			part = "break"
		else:
			chord = CHORDS[a[bar - 28]]
			part = "A3"
		var at: float = _bar(bar)
		# 8分のベース (オクターブを行き来する)
		for eighth: int in 8:
			var octave: int = -24 if eighth % 2 == 0 else -12
			_tone(at + eighth * 2 * _step, 1.8 * _step, _hz(chord[0] + octave), "pulse", 0.25, 0.22, 6.0)
		# 分散和音: 根音、3度、5度、上の根音を上がる。間奏では鳴らさない
		if part != "break":
			var lift: int = 12 if part == "A3" or (part == "A" and bar % 8 >= 4) else 0
			var arpeggio: Array[int] = [chord[0], chord[1], chord[2], chord[0] + 12]
			for sixteenth: int in 16:
				_tone(at + sixteenth * _step, 0.9 * _step, _hz(arpeggio[sixteenth % 4] + lift), "pulse", 0.5, 0.08, 10.0)
		# 太鼓: B は半分の速さ (1拍目に低い音、3拍目に締まった音)。他は4つ打ち
		if part == "B":
			_kick(at)
			_kick(at + 10 * _step)
			_noise(at + 8 * _step, 0.16, 0.3, 16.0, 2)
		else:
			for beat: int in 4:
				_kick(at + beat * 4 * _step)
			for snare: int in [4, 12]:
				_noise(at + snare * _step, 0.12, 0.28, 22.0, 2)
		for hat: int in [2, 6, 10, 14]:
			_noise(at + hat * _step, 0.03, 0.08, 80.0, 1)
		# 間奏の最後の小節は、締まった音を細かく打って盛り上げる
		if bar == 27:
			for roll: int in range(8, 16):
				_noise(at + roll * _step, 0.06, 0.12 + roll * 0.015, 30.0, 2)
	# 主旋律 (A2 と A3): 2小節ずつ
	for start: int in [8, 28]:
		_melody(_bar(start), [[0, 3, 81], [3, 3, 79], [6, 2, 76], [8, 4, 79], [12, 4, 76], [16, 3, 74], [19, 3, 76], [22, 2, 72], [24, 8, 69]], 0.25, 0.14)
		_melody(_bar(start + 2), [[0, 3, 77], [3, 3, 76], [6, 2, 72], [8, 8, 74], [16, 3, 79], [19, 3, 77], [22, 2, 74], [24, 8, 79]], 0.25, 0.14)
		_melody(_bar(start + 4), [[0, 3, 81], [3, 3, 79], [6, 2, 76], [8, 4, 79], [12, 4, 76], [16, 3, 74], [19, 3, 76], [22, 2, 72], [24, 8, 69]], 0.25, 0.14)
		_melody(_bar(start + 6), [[0, 3, 77], [3, 3, 76], [6, 2, 72], [8, 8, 71], [16, 14, 68]], 0.25, 0.14)
	# B の旋律: 長い音
	_melody(_bar(16), [[0, 16, 74], [16, 8, 77], [24, 8, 76]], 0.125, 0.14)
	_melody(_bar(18), [[0, 24, 76], [24, 8, 72]], 0.125, 0.14)
	_melody(_bar(20), [[0, 16, 72], [16, 16, 74]], 0.125, 0.14)
	_melody(_bar(22), [[0, 16, 71], [16, 14, 68]], 0.125, 0.14)


# --- タイトル -----------------------------------------------------------


func _title() -> void:
	_begin(110, 28)
	var a: Array[String] = ["Am", "F", "C", "G"]
	var b: Array[String] = ["Dm", "Am", "F", "E"]
	for bar: int in 28:
		var in_b: bool = bar >= 16 and bar < 24
		var chord: Array = CHORDS[(b if in_b else a)[bar % 4]]
		var at: float = _bar(bar)
		# ベース: 三角波で、1拍目と、3拍目の裏
		_tone(at, 6 * _step, _hz(chord[0] - 24), "triangle", 0.5, 0.34, 0.8)
		_tone(at + 10 * _step, 6 * _step, _hz(chord[0] - 12), "triangle", 0.5, 0.26, 0.8)
		# ゆっくりした分散和音 (8分)。こだまを小さく重ねる
		var arpeggio: Array[int] = [chord[0], chord[2], chord[1] + 12, chord[2]]
		for eighth: int in 8:
			var when: float = at + eighth * 2 * _step
			_tone(when, 1.8 * _step, _hz(arpeggio[eighth % 4] + 12), "pulse", 0.25, 0.08, 4.0)
			_tone(when + 3 * _step, 1.8 * _step, _hz(arpeggio[eighth % 4] + 12), "pulse", 0.25, 0.03, 4.0)
		# 太鼓: 前奏と後奏は鳴らさない。A と B は1拍目と3拍目に低い音、3拍目に締まった音
		if bar >= 8 and bar < 24:
			_kick(at)
			_kick(at + 8 * _step)
			_noise(at + 8 * _step, 0.12, 0.16, 18.0, 2)
			for hat: int in [4, 12]:
				_noise(at + hat * _step, 0.03, 0.05, 70.0, 1)
	var line_a: Array[Array] = [
		[[0, 6, 76], [6, 2, 74], [8, 8, 72]],
		[[0, 6, 72], [6, 2, 74], [8, 8, 69]],
		[[0, 6, 67], [6, 2, 69], [8, 8, 72]],
		[[0, 8, 74], [8, 8, 71]],
	]
	var line_b: Array[Array] = [
		[[0, 8, 77], [8, 8, 74]],
		[[0, 8, 76], [8, 8, 72]],
		[[0, 6, 72], [6, 2, 74], [8, 8, 77]],
		[[0, 14, 76]],
	]
	for bar: int in range(8, 16):
		_melody(_bar(bar), line_a[bar % 4], 0.25, 0.13)
	for bar: int in range(16, 24):
		_melody(_bar(bar), line_b[bar % 4], 0.25, 0.13)


# --- 部品 ---------------------------------------------------------------


## 曲を始める。tempo は 1分の拍の数、bars は小節の数 (1小節は4拍、16歩)。
func _begin(tempo: float, bars: int) -> void:
	_random.seed = 3
	_step = 60.0 / tempo / 4.0
	_buffer = PackedFloat32Array()
	_buffer.resize(int(bars * 16 * _step * RATE))


## bar 小節目の始まり (秒)。
func _bar(bar: int) -> float:
	return bar * 16 * _step


func _hz(note: int) -> float:
	return 440.0 * pow(2.0, (note - 69) / 12.0)


## 旋律を足す。notes は [始まり (歩), 長さ (歩), 音の番号]。長い音には揺れ (ビブラート) を付ける。
func _melody(at: float, notes: Array, duty: float, volume: float) -> void:
	for note: Array in notes:
		var length: float = note[1] * _step
		_tone(at + note[0] * _step, length * 0.95, _hz(note[2]), "pulse", duty, volume, 1.2, 5.5 if note[1] >= 6 else 0.0)


## 1音を足す。曲の終わりを越えた分は頭に回し、継ぎ目なく繰り返せるようにする。
## vibrato は揺れの速さ (Hz)。0 なら揺らさない。揺れは鳴り始めて少したってから付ける。
func _tone(at: float, length: float, frequency: float, wave: String, duty: float, volume: float, decay: float, vibrato: float = 0.0) -> void:
	var start: int = int(at * RATE)
	var count: int = int(length * RATE)
	var phase: float = 0.0
	for i: int in count:
		var time: float = float(i) / RATE
		var bend: float = 1.0
		if vibrato > 0.0 and time > 0.15:
			bend += sin((time - 0.15) * vibrato * TAU) * 0.006
		phase = fmod(phase + frequency * bend / RATE, 1.0)
		var value: float
		if wave == "triangle":
			value = 1.0 - 4.0 * absf(phase - 0.5)
		else:
			value = 1.0 if phase < duty else -1.0
		var envelope: float = minf(time / 0.003, 1.0) * exp(-time * decay) * minf(1.0, (count - i) / 200.0)
		_add(start + i, value * volume * envelope)


## ノイズを足す。hold は同じ値を続ける回数 (大きいほど低くこもる)。
func _noise(at: float, length: float, volume: float, decay: float, hold: int) -> void:
	var start: int = int(at * RATE)
	var value: float = 0.0
	for i: int in int(length * RATE):
		if i % hold == 0:
			value = _random.randf_range(-1.0, 1.0)
		_add(start + i, value * volume * exp(-float(i) / RATE * decay))


## 低い太鼓: 音の高さを素早く下げる三角波。
func _kick(at: float) -> void:
	var start: int = int(at * RATE)
	var phase: float = 0.0
	for i: int in int(0.14 * RATE):
		var time: float = float(i) / RATE
		phase += lerpf(150.0, 40.0, minf(time / 0.1, 1.0)) / RATE
		var value: float = 1.0 - 4.0 * absf(fmod(phase, 1.0) - 0.5)
		_add(start + i, value * 0.45 * exp(-time * 18.0))


func _add(index: int, value: float) -> void:
	var at: int = index % _buffer.size()
	_buffer[at] += value


func _save(file: String) -> void:
	var peak: float = 0.0
	for value: float in _buffer:
		peak = maxf(peak, absf(value))
	var gain: float = 0.8 / maxf(peak, 0.001)
	var data: PackedByteArray = PackedByteArray()
	data.resize(_buffer.size() * 2)
	for i: int in _buffer.size():
		data.encode_s16(i * 2, int(clampf(_buffer[i] * gain, -1.0, 1.0) * 32767.0))
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	stream.save_to_wav(OUT + file + ".wav")
	print("%s: %.1f 秒" % [file, float(_buffer.size()) / RATE])
