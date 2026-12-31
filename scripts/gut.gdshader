shader_type spatial;
render_mode diffuse_burley;

#include "res://scripts/motility.gdshaderinc"

uniform vec4 tint : source_color;
uniform vec3 center;
uniform vec3 radius;
uniform bool stomach;
uniform float peak = -1.5;

void vertex() {
	vec3 local = (VERTEX - center) / radius;
	float factor = contraction(stomach ? local.z : local.x, peak);
	VERTEX.y = center.y + (VERTEX.y - center.y) * factor;
	NORMAL = normalize(vec3(NORMAL.x, NORMAL.y / factor, NORMAL.z));
}

void fragment() {
	ALBEDO = tint.rgb;
	ROUGHNESS = 0.48;
}
