shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec3 coat : source_color;
uniform int profile;
varying vec3 p;

void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 cell = fract(floor(p * vec3(38.0, 120.0, 135.0)) * vec3(0.123, 0.132, 0.148));
	cell += dot(cell, cell.yzx + 19.19);
	float hair = fract((cell.x + cell.y) * cell.z);
	float edge = sin(p.x * 12.0 + sin(p.z * 17.0)) * 0.022 + hair * 0.042;
	float bib = length(vec2((p.x + 1.64) * 0.63, p.z)) + edge;
	vec3 color = coat;
	if (profile == 1) {
		float stripe = abs(p.z) + edge + max(0.0, p.x + 2.2);
		if (stripe < 0.15 || bib < 0.59) color = vec3(0.89, 0.86, 0.78);
	} else if (profile == 2) {
		color *= 1.0 - 0.77 * smoothstep(0.35, 0.59, abs(p.z) - p.y * 0.27 + edge);
	} else if (profile == 3) {
		float stripe = sin(p.x * 15.0 + sin(p.z * 6.0) + edge);
		color *= 1.0 - 0.46 * smoothstep(0.35, 0.88, stripe);
		if (abs(p.z) + edge < 0.39 && p.y > 0.45) color = vec3(0.74, 0.73, 0.69);
	} else if (bib < 0.47) {
		color = vec3(0.97, 0.79, 0.57);
	}
	ALBEDO = color * (0.82 + 0.29 * hair);
	ROUGHNESS = 0.93;
	RIM = 0.35;
	RIM_TINT = 0.6;
}
