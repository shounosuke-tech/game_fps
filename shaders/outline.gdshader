shader_type spatial;
// 立体の輪郭線。裏面を画面の上で外へ1ドット広げて、暗い色で塗る。
// 部品 (箱、円柱、球) は中心が原点なので、中心から頂点への向きに広げると角が割れない。
render_mode unshaded, cull_front;

uniform vec4 color : source_color = vec4(0.039, 0.039, 0.071, 1.0);
// 線の太さ (画面のドット)
uniform float width = 1.0;

void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 outward = mat3(MODELVIEW_MATRIX) * VERTEX;
	vec2 screen = (PROJECTION_MATRIX * vec4(outward, 0.0)).xy;
	if (length(screen) > 0.0001) {
		clip.xy += normalize(screen) / VIEWPORT_SIZE * 2.0 * width * clip.w;
	}
	POSITION = clip;
}

void fragment() {
	ALBEDO = color.rgb;
}
