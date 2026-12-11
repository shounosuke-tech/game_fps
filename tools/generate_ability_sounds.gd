extends SceneTree
## 対戦のスキルと ULT の効果音を作る (assets/sounds/abilities/)。音の重ね方は tools/generate_guns.gd と同じ。
## 実行: GODOT --headless --path . -s tools/generate_ability_sounds.gd
##
## 作る音: 突進 (dash)、体当たり (ram)、斬る (slash)、探知 (pulse)、回復 (heal)、壁 (wall)、ULT (ult)、砲台の発射 (turret_shot)、置いた物が壊れる (break)

const SOUND_DIR: String = "res://assets/sounds/abilities/"
const RATE: int = 22050


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(SOUND_DIR)
	# 突進: 空気を切る「しゅっ」
	_mix("dash", [
		[0.0, 0.25, 0.0, 0.0, 1.0, 0.5, 9.0, 0.6],
		[0.0, 0.2, 900.0, 300.0, 0.3, 0.4, 12.0, 0.4],
	])
	# 体当たり: 低く重い踏み込み
	_mix("ram", [
		[0.0, 0.3, 0.0, 0.0, 1.0, 0.2, 7.0, 0.5],
		[0.0, 0.35, 110.0, 50.0, 0.4, 0.15, 9.0, 1.0],
	])
	# 斬る: 高い風切り音と、金属の短い響き
	_mix("slash", [
		[0.0, 0.18, 0.0, 0.0, 1.0, 0.8, 14.0, 0.55],
		[0.05, 0.3, 3400.0, 3000.0, 0.05, 0.5, 14.0, 0.35],
	])
	# 探知: 広がっていく「ぴん」を2回
	_mix("pulse", [
		[0.0, 0.5, 1400.0, 1500.0, 0.0, 0.5, 7.0, 0.5],
		[0.18, 0.6, 1400.0, 1500.0, 0.0, 0.5, 6.0, 0.3],
	], [0.12, 0.3])
	# 回復: 上がっていく明るい和音
	_mix("heal", [
		[0.0, 0.4, 660.0, 990.0, 0.0, 0.5, 6.0, 0.4],
		[0.06, 0.4, 990.0, 1320.0, 0.0, 0.5, 6.0, 0.3],
		[0.12, 0.45, 1320.0, 1760.0, 0.0, 0.5, 6.0, 0.25],
	])
	# 壁: 金属の板が下りて「がしゃん」
	_mix("wall", [
		[0.0, 0.2, 400.0, 150.0, 0.5, 0.3, 10.0, 0.6],
		[0.15, 0.3, 180.0, 70.0, 0.6, 0.2, 12.0, 1.0],
		[0.15, 0.05, 2400.0, 2200.0, 0.7, 0.7, 80.0, 0.5],
	])
	# ULT: 低い音から上がっていく、強い起動音
	_mix("ult", [
		[0.0, 0.7, 80.0, 320.0, 0.2, 0.3, 2.5, 0.8],
		[0.1, 0.6, 400.0, 1600.0, 0.05, 0.5, 3.0, 0.35],
		[0.0, 0.7, 0.0, 0.0, 1.0, 0.25, 4.0, 0.3],
	], [0.15, 0.3])
	# 砲台の発射: 短く乾いた発射音
	_mix("turret_shot", [
		[0.0, 0.01, 3400.0, 3400.0, 1.0, 0.9, 220.0, 0.6],
		[0.0, 0.09, 260.0, 120.0, 0.6, 0.35, 40.0, 0.7],
	])
	# 置いた物が壊れる: 金属が割れて崩れる「ばしゃっ」
	_mix("break", [
		[0.0, 0.25, 0.0, 0.0, 1.0, 0.7, 9.0, 0.7],
		[0.0, 0.08, 1800.0, 900.0, 0.6, 0.8, 30.0, 0.5],
		[0.04, 0.3, 150.0, 60.0, 0.5, 0.2, 10.0, 0.8],
	])
	print("abilities: sounds written to ", SOUND_DIR)
	quit()


## 層を重ねた音を作る。層は [始まり (秒), 長さ, 始めの高さ (Hz), 終わりの高さ, 雑音の割合, 雑音のこもり (0〜1、小さいほどこもる), 減衰の速さ, 音量]。
## echo は [遅れ (秒), 音量] (残響のこだま)。
func _mix(file: String, layers: Array, echo: Array = []) -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = file.hash()
	var length: float = 0.0
	for layer: Array in layers:
		length = maxf(length, layer[0] + layer[1])
	if not echo.is_empty():
		length += echo[0]
	var count: int = int(length * RATE) + 1
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(count)
	for layer: Array in layers:
		var start: int = int(layer[0] * RATE)
		var size: int = int(layer[1] * RATE)
		var phase: float = 0.0
		var filtered: float = 0.0
		for i: int in size:
			var t: float = float(i) / RATE
			var progress: float = float(i) / size
			phase += lerpf(layer[2], layer[3], progress) / RATE
			filtered += layer[5] * (random.randf_range(-1.0, 1.0) - filtered)
			var tone: float = sin(phase * TAU)
			var envelope: float = exp(-t * layer[6]) * minf(1.0, i / 30.0) * minf(1.0, (size - i) / 60.0)
			samples[start + i] += lerpf(tone, filtered * 2.0, layer[4]) * envelope * layer[7]
	if not echo.is_empty():
		var delay: int = int(echo[0] * RATE)
		for i: int in range(count - 1, delay - 1, -1):
			samples[i] += samples[i - delay] * echo[1]
	var data: PackedByteArray = PackedByteArray()
	data.resize(count * 2)
	for i: int in count:
		data.encode_s16(i * 2, int(tanh(samples[i] * 1.2) * 30000.0))
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	stream.save_to_wav(SOUND_DIR + file + ".wav")
