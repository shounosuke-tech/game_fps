extends SceneTree
## 仮の音楽 (チップチューン風) を2曲作る。どちらも継ぎ目なく繰り返せる長さで作る。
## 探索: ゆっくり (96 BPM)、薄い伴奏と、こだまの付いた細い旋律。戦闘: 速く (150 BPM)、刻むベース、分散和音、太鼓。
## 音は矩形波、三角波、ノイズだけで作る (昔のゲーム機の音源のように)。
## 実行: GODOT --headless --path . -s tools/generate_music.gd

const RATE: int = 22050
const OUT: String = "res://assets/music/"

## 和音 (MIDI の音の番号)。根音、3度、5度
const CHORDS: Dictionary[String, Array] = {
	"Am": [57, 60, 64],
	"F": [53, 57, 60],
	"Dm": [50, 53, 57],
	"E": [52, 56, 59],
	"G": [55, 59, 62],
	"C": [48, 52, 55],
}

var _buffer: PackedFloat32Array = PackedFloat32Array()
var _random: RandomNumberGenerator = RandomNumberGenerator.new()


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	_explore()
	_save("music_explore")
	_combat()
	_save("music_combat")
	quit()


## 探索の曲: 2小節ずつ Am、F、Dm、E。三角波のベースと、16分の1拍の音を間引いた旋律に、こだま。
func _explore() -> void:
	var step: float = 60.0 / 96.0 / 4.0
	_start(128 * step)
	var progression: Array[String] = ["Am", "F", "Dm", "E"]
	# 1小節 (16歩) の中で旋律を鳴らす位置と、和音の何番目の音か (3 なら1つ上の根音)
	var motif: Array[Array] = [[0, 0], [3, 2], [6, 1], [10, 3], [12, 2]]
	var motif_b: Array[Array] = [[0, 2], [4, 1], [8, 0], [11, 1], [14, 2]]
	for bar: int in 8:
		var chord: Array = CHORDS[progression[bar / 2]]
		var bar_start: float = bar * 16 * step
		# ベース: 根音を長く、3拍目で1オクターブ上
		_tone(bar_start, 8 * step, _hz(chord[0] - 24), "triangle", 0.5, 0.32, 0.6)
		_tone(bar_start + 8 * step, 8 * step, _hz(chord[0] - 12), "triangle", 0.5, 0.26, 0.6)
		# 旋律: 細い矩形波。こだまを3歩後ろに小さく重ねる
		for note: Array in (motif if bar % 2 == 0 else motif_b):
			var pitch: int = chord[note[1]] if note[1] < 3 else chord[0] + 12
			var at: float = bar_start + note[0] * step
			_tone(at, 2.5 * step, _hz(pitch + 12), "pulse", 0.125, 0.16, 5.0)
			_tone(at + 3 * step, 2.5 * step, _hz(pitch + 12), "pulse", 0.125, 0.06, 5.0)
		# 刻み: とても小さなノイズを裏拍に
		for hat: int in [2, 6, 10, 14]:
			_noise(bar_start + hat * step, 0.04, 0.05, 60.0, 1)


## 戦闘の曲: 1小節ずつ Am、Am、F、G、Am、Am、F、E。8分のベース、16分の分散和音、4つ打ちの太鼓。
func _combat() -> void:
	var step: float = 60.0 / 150.0 / 4.0
	_start(128 * step)
	var progression: Array[String] = ["Am", "Am", "F", "G", "Am", "Am", "F", "E"]
	for bar: int in 8:
		var chord: Array = CHORDS[progression[bar]]
		var bar_start: float = bar * 16 * step
		for eighth: int in 8:
			var at: float = bar_start + eighth * 2 * step
			var octave: int = -24 if eighth % 2 == 0 else -12
			_tone(at, 1.8 * step, _hz(chord[0] + octave), "pulse", 0.25, 0.22, 6.0)
		# 分散和音: 根音、3度、5度、上の根音を上がる。後半の4小節は1オクターブ上
		var lift: int = 12 if bar >= 4 else 0
		var arpeggio: Array[int] = [chord[0], chord[1], chord[2], chord[0] + 12]
		for sixteenth: int in 16:
			_tone(bar_start + sixteenth * step, 0.9 * step, _hz(arpeggio[sixteenth % 4] + lift), "pulse", 0.5, 0.09, 10.0)
		# 太鼓: 4つ打ちの低い音、2拍目と4拍目に締まった音、裏の8分に刻み
		for beat: int in 4:
			_kick(bar_start + beat * 4 * step)
		for snare: int in [4, 12]:
			_noise(bar_start + snare * step, 0.12, 0.28, 22.0, 2)
		for hat: int in [2, 6, 10, 14]:
			_noise(bar_start + hat * step, 0.03, 0.08, 80.0, 1)


func _start(length: float) -> void:
	_random.seed = 3
	_buffer = PackedFloat32Array()
	_buffer.resize(int(length * RATE))


func _hz(note: int) -> float:
	return 440.0 * pow(2.0, (note - 69) / 12.0)


## 1音を足す。曲の終わりを越えた分は頭に回し、継ぎ目なく繰り返せるようにする。
func _tone(at: float, length: float, frequency: float, wave: String, duty: float, volume: float, decay: float) -> void:
	var start: int = int(at * RATE)
	var count: int = int(length * RATE)
	for i: int in count:
		var phase: float = fmod(frequency * i / RATE, 1.0)
		var value: float
		if wave == "triangle":
			value = 1.0 - 4.0 * absf(phase - 0.5)
		else:
			value = 1.0 if phase < duty else -1.0
		var time: float = float(i) / RATE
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
