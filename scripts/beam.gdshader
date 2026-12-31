shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;

#include "res://scripts/section.gdshaderinc"

uniform bool frozen;
uniform int isolated_target = -1;
uniform mat4 scan_plane;
varying vec3 patient_point;

void vertex() {
	patient_point = (scan_plane * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 ray = vec2(UV.x * 2.0 - 1.0, UV.y);
	float r = linear_array ? ray.y : length(ray);
	float edge = (linear_array ? 1.0 : ray.y * aperture) - abs(ray.x);
	if (edge < 0.0 || r > 1.0) discard;
	float d;
	int id = tissue(patient_point, d);
	vec3 tint = layer_color(id, d);
	float line = min(min(edge, 1.0 - r), abs(ray.x));
	bool border = line < 0.012;
	float pulse = frozen ? 0.0 : 1.0 - smoothstep(0.0, 0.035, abs(r - fract(TIME * 0.72)));
	ALBEDO = border ? vec3(0.10, 1.0, 0.86) : mix(tint, vec3(0.62, 1.0, 1.0), pulse);
	ALPHA = border ? 1.0 : min(1.0, (id >= 0 ? 0.94 : 0.44) + pulse);
	if (isolated_target >= 0 && isolated_target != id) {
		ALPHA = border ? 0.38 : 0.06;
	}
}
