#include "res://scripts/motility.gdshaderinc"

uniform sampler3D fields : filter_linear, repeat_disable;
uniform vec3 box_centers[31];
uniform vec3 radii[31];
uniform vec3 palette[30];
uniform vec3 waves;
uniform int candidates[30];
uniform int candidate_count;
uniform float depth;
uniform float aperture;
uniform bool linear_array;

// Scan order matches models/targets.json. The wall occupies the final two cells.
const int WALL = 30;
const int STOMACH = 7;
const int DUODENUM = 9;
const int SMALL_INTESTINE = 10;

float field_distance(int index, vec3 point) {
	vec3 local = (point - box_centers[index]) / radii[index];
	if (any(greaterThan(abs(local), vec3(1.0)))) return 2.0;
	// Undo the same traveling contraction used by the visible gut surface.
	if (index == STOMACH) local.y /= contraction(local.z, waves.x);
	if (index == DUODENUM) local.y /= contraction(local.x, waves.y);
	if (index == SMALL_INTESTINE) local.y /= contraction(local.x, waves.z);
	if (abs(local.y) > 1.0) return 2.0;
	vec3 span = vec3(index == WALL ? 127.0 : 63.0, 63.0, 63.0);
	vec3 offset = 64.0 * vec3(float(index & 3), float((index >> 2) & 3), float(index >> 4));
	vec3 pixel = offset + (local + 1.0) * 0.5 * span;
	return 2.0 * textureLod(fields, (pixel + 0.5) / vec3(256.0, 256.0, 128.0), 0.0).r;
}

// Negative IDs distinguish abdominal layers from the indexed organ volumes.
int tissue(vec3 point, out float distance_to_center) {
	distance_to_center = field_distance(WALL, point);
	if (distance_to_center > 1.0) return -5;
	for (int slot = 0; slot < candidate_count; slot++) {
		int i = candidates[slot];
		float d = field_distance(i, point);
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

bool digestive_tract(int id) {
	return id == STOMACH || (id >= DUODENUM && id <= 12) || id == 26;
}

bool fluid_space(int id) {
	return id == 4 || id == 6 || (id >= 15 && id <= 20);
}

// Lumen, mucosal surface, mucosa, submucosa, muscle, serosa.
int gut_layer(float d) {
	if (d < 0.52) return 0;
	if (d < 0.58) return 1;
	if (d < 0.73) return 2;
	if (d < 0.80) return 3;
	if (d < 0.92) return 4;
	return 5;
}

vec3 layer_color(int id, float d) {
	if (id == -5) return vec3(0.015, 0.033, 0.055);
	if (id == -4) return vec3(1.0, 0.79, 0.64);
	if (id == -3) return vec3(0.97, 0.70, 0.27);
	if (id == -2) return vec3(0.77, 0.32, 0.33);
	if (id == -1) return vec3(0.17, 0.24, 0.32);
	vec3 base = palette[id];
	if (digestive_tract(id)) {
		int layer = gut_layer(d);
		if (layer == 0) return base * 0.26;
		if (layer == 2) return base;
		if (layer == 4) return base * 0.62;
		return mix(base, vec3(1.0), 0.52);
	}
	if (d > 0.92) return mix(base, vec3(1.0), 0.58);
	if (fluid_space(id)) return base * 0.68;
	if (id == 5 && d < 0.68) return vec3(0.29, 0.05, 0.14);
	if (id == 1 || id == 2) {
		if (d < 0.43) return vec3(1.0, 0.89, 0.69);
		if (d < 0.72) return base * 0.61;
	}
	return base * (1.0 - 0.24 * d);
}
