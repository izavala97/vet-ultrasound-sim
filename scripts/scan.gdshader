shader_type canvas_item;
render_mode unshaded;

uniform vec3 contact;
uniform vec3 beam;
uniform vec3 lateral;
#include "res://scripts/section.gdshaderinc"

uniform float gain;
uniform float focus;
uniform float dynamic_range;
uniform bool smooth_image;
uniform bool layers;
uniform bool flip;
uniform float tgc[8];
uniform float near_radius;
uniform float linear_width;

float speckle(vec3 cell) {
	vec3 p = fract(cell * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float b_mode(int id, float d, vec3 point, float range) {
	float echo = 0.34 + 0.05 * sin(point.y * 75.0 + 2.0 * sin(point.x * 15.0));
	if (id == -4) echo = 0.86;
	if (id == -3) echo = 0.47;
	if (id == -2) echo *= 0.65;
	if (id >= 0) {
		echo = id == 0 ? 0.28 : 0.43;
		if (id == 1 || id == 2) echo = d < 0.43 ? 0.85 : (d < 0.72 ? 0.16 : 0.31);
		if (fluid_space(id)) echo = 0.025;
		if (digestive_tract(id)) {
			int layer = gut_layer(d);
			echo = layer == 0 ? 0.13 : (layer % 2 == 1 ? 0.80 : 0.25);
		}
		if (id == 13 || id == 14 || id == 21 || id == 22) echo = 0.23;
		if (id == 23 || id == 24 || id == 27) echo = 0.05;
		if (id == 25) echo = 0.87;
		if (id == 5) echo = d < 0.68 ? 0.045 : 0.54;
		if (d > 0.92) echo = 0.84;
	}
	float band = range * 7.0;
	int lower = int(band);
	float compensation = mix(tgc[lower], tgc[min(lower + 1, 7)], fract(band));
	float detail = exp(-32.0 * (range - focus) * (range - focus));
	float grain = speckle(floor(point * 185.0)) + 0.55 * speckle(floor(point * 76.0));
	float texture_gain = mix(0.92, 0.14 + grain, smooth_image ? 0.33 : 0.85);
	float value = echo * texture_gain * (1.0 - range * 0.25);
	return (0.32 + (value - 0.32) * (1.0 + 0.24 * detail) * 60.0 / dynamic_range) * gain * compensation;
}

void fragment() {
	vec2 plane = vec2((UV.x - 0.5) * 1.6, UV.y - 0.06 + near_radius);
	float radius = linear_array ? plane.y : length(plane);
	float range = (radius - near_radius) / 0.86;
	vec3 color = vec3(0.012, 0.025, 0.04);
	if (flip) plane.x = -plane.x;
	float edge = linear_array ? 0.43 * linear_width / depth : plane.y * aperture;
	if (range >= 0.0 && range <= 1.0 && abs(plane.x) < edge) {
		vec3 point = linear_array
			? contact + (beam * range + lateral * plane.x / 0.86) * depth
			: contact + (beam * plane.y + lateral * plane.x) / radius * range * depth;
		float d;
		int id = tissue(point, d);
		if (id != -5) {
			if (layers) color = layer_color(id, d);
			else color = vec3(max(b_mode(id, d, point, range), 0.0));
		}
	}
	COLOR = vec4(color, 1.0);
}
