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
	## マネキン人形の肌
	"mannequin": ["5e5850", "9a9282", "ccc4b0", "f4f0e0"],
	## 作業服
	"workwear": ["2e3a1e", "4a5a2a", "6e7e3a", "96a04e"],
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
