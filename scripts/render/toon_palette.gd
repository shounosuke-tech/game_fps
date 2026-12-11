class_name ToonPalette
extends RefCounted
## 立体の敵や相手に使う色の段階。1つの素材を、暗い順の4色で塗り分ける (docs/GDD.md 3章の立体のパレット)。
## 銃の絵 (tools/gun_model.gd) と同じ色を使う。

const TOON_SHADER: Shader = preload("res://shaders/toon.gdshader")
const OUTLINE_SHADER: Shader = preload("res://shaders/outline.gdshader")

const RAMPS: Dictionary = {
	"metal": ["16141c", "2a2734", "45414f", "6e6a7a"],
	"black": ["0a0a12", "16141c", "2a2734", "45414f"],
	"wood": ["3e2418", "5e3622", "8a5532", "b07a48"],
	"glove": ["0a0a12", "2b2440", "544a78", "7a70a0"],
	"red": ["4a1010", "8a2020", "e8433f", "f08070"],
	"teal": ["123a38", "1f6660", "4fb8a8", "8fe0d0"],
	"navy": ["0e1428", "1c2848", "2e4270", "4a64a0"],
	"magenta": ["3a1238", "6e1f68", "b0309c", "f05ad0"],
	"white": ["545064", "8a8698", "c8c4d4", "f4f0e0"],
	"chrome": ["2a2734", "6e6a7a", "b0acbc", "f4f0e0"],
	## 肌 (明るい、暗い)
	"skin": ["4a2c22", "7a4a36", "b07a5a", "e0b090"],
	"skin_dark": ["2a1810", "4a2c1e", "7a4a30", "a8704a"],
	## 光る所 (バイザー、ネオン)。陰でも暗くならないよう、明るい2色だけで塗る
	"glow_red": ["e8433f", "e8433f", "f08070", "f08070"],
	"glow_cyan": ["3fd0d8", "3fd0d8", "b0f4f4", "b0f4f4"],
	"glow_yellow": ["f2c14e", "f2c14e", "f8e08a", "f8e08a"],
	"glow_teal": ["4fb8a8", "4fb8a8", "8fe0d0", "8fe0d0"],
	"glow_orange": ["e07a2a", "e07a2a", "f4b060", "f4b060"],
	"glow_magenta": ["f05ad0", "f05ad0", "f8a8e8", "f8a8e8"],
}


## 素材の名前から、塗りの材質を新しく作る。輪郭線の材質を次の描画につなぐ。
## 撃たれた瞬間の色 (flash) を体ごとに変えるので、体ごとに作る。
static func make_material(ramp: String) -> ShaderMaterial:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = TOON_SHADER
	var colors: Array = RAMPS[ramp]
	for i: int in 4:
		material.set_shader_parameter("ramp_%d" % i, Color(colors[i]))
	var outline: ShaderMaterial = ShaderMaterial.new()
	outline.shader = OUTLINE_SHADER
	material.next_pass = outline
	return material
