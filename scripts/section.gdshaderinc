uniform float half_length;
uniform vec3 chest;
uniform vec3 waist;
uniform vec3 hips;
uniform vec3 centers[6];
uniform vec3 radii[6];
uniform vec3 palette[6];
uniform float depth;
uniform float aperture;
uniform bool linear_array;
uniform float heart_scale = 1.0;

// Negative IDs distinguish abdominal layers from the indexed organ volumes.
int tissue(vec3 point, out float distance_to_center) {
	vec3 ring = mix(chest, waist, smoothstep(-0.55, 0.85, point.x));
	ring = mix(ring, hips, smoothstep(0.85, 1.75, point.x));
	distance_to_center = length(vec3(point.x / half_length, (point.y - ring.x) / ring.y, point.z / ring.z));
	if (distance_to_center > 1.0) return -5;
	for (int i = 0; i < 6; i++) {
		float d = length((point - centers[i]) / radii[i]);
		if (i == 5) d /= heart_scale;
		if (d <= 1.0) {
			distance_to_center = d;
			return i;
		}
	}
	if (distance_to_center > 0.97) return -4;
	if (distance_to_center > 0.90) return -3;
	if (distance_to_center > 0.82) return -2;
	return -1;
}

vec3 layer_color(int id, float d) {
	if (id == -5) return vec3(0.015, 0.033, 0.055);
	if (id == -4) return vec3(1.0, 0.79, 0.64);
	if (id == -3) return vec3(0.97, 0.70, 0.27);
	if (id == -2) return vec3(0.77, 0.32, 0.33);
	if (id == -1) return vec3(0.17, 0.24, 0.32);
	vec3 base = palette[id];
	if (d > 0.92) return mix(base, vec3(1.0), 0.58);
	if (id == 5 && d < 0.68) return vec3(0.29, 0.05, 0.14);
	if (id == 1 || id == 2) {
		if (d < 0.43) return vec3(1.0, 0.89, 0.69);
		if (d < 0.72) return base * 0.61;
	}
	return base * (1.0 - 0.24 * d);
}
