shader_type spatial;
// 立体の敵や相手の色。陰影を4段階に区切り、パレットの4色 (暗い順) のどれかで塗る。
// 光は決まった向きから当て (場所ごとの明かりは使わない)、銃の絵 (tools/gun_model.gd) と同じ区切りにする。
render_mode unshaded, cull_back;

uniform vec4 ramp_0 : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 ramp_1 : source_color = vec4(0.25, 0.25, 0.25, 1.0);
uniform vec4 ramp_2 : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform vec4 ramp_3 : source_color = vec4(1.0, 1.0, 1.0, 1.0);
// 光の向き (世界の向き、光が来る側)
uniform vec3 light_direction = vec3(-0.45, 0.8, 0.4);
// 撃たれた瞬間などに、この色へ塗りつぶす割合 (0〜1)
uniform vec4 flash_color : source_color = vec4(0.91, 0.263, 0.247, 1.0);
uniform float flash = 0.0;

void fragment() {
	vec3 light = normalize((VIEW_MATRIX * vec4(normalize(light_direction), 0.0)).xyz);
	float lit = dot(normalize(NORMAL), light) * 0.7 + 0.42;
	vec4 color = ramp_3;
	if (lit < 0.3) {
		color = ramp_0;
	} else if (lit < 0.55) {
		color = ramp_1;
	} else if (lit < 0.85) {
		color = ramp_2;
	}
	ALBEDO = mix(color.rgb, flash_color.rgb, flash);
}
