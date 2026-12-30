shader_type spatial;
render_mode diffuse_burley, specular_disabled;

uniform bool abdomen;
varying vec3 local;

void vertex() {
	local = VERTEX;
}

float grain(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	vec2 coat = vec2(local.x, local.z + 0.47 * local.y);
	coat.y += 0.04 * sin(8.0 * coat.x + 4.0 * coat.y);
	float hair = grain(floor(coat * vec2(12.0, 180.0))) - 0.5;
	vec3 paint = pow(max(COLOR.rgb, vec3(0.001)), vec3(0.58));
	if (abdomen) {
		float bib = -1.37 + 0.56 * local.y - local.x;
		float belly = min(local.y - 0.18, 0.33 - abs(local.z) - 0.105 * local.x);
		float edge = max(bib, belly) + 0.045 * hair + 0.022 * sin(coat.y * 36.0);
		paint = mix(vec3(0.135, 0.16, 0.21), vec3(0.92, 0.9, 0.84), smoothstep(-0.09, 0.09, edge));
	}
	ALBEDO = paint * (0.81 + 0.095 * hair);
	ROUGHNESS = 0.92;
}
