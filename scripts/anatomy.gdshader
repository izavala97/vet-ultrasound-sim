shader_type spatial;
render_mode depth_prepass_alpha, specular_disabled;

uniform sampler2D coat : source_color, filter_linear_mipmap;
uniform vec2 scan_limit;
uniform bool beam_view;
varying vec3 local_position;

void vertex() {
	local_position = VERTEX;
}

void fragment() {
	// The body parts share a common origin. Fade the same window across their seams.
	vec2 span = abs(local_position.xz) / scan_limit;
	vec2 extent = span * vec2(0.94, 0.66);
	float window = 1.0 - smoothstep(1.04, 1.52, length(extent * extent));
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 fur = texture(coat, UV).rgb;
	if (beam_view) window = 1.0;
	ALBEDO = mix(fur, vec3(0.26, 0.58, 0.66), window * 0.74);
	ALPHA = mix(1.0, 0.14 + 0.44 * rim, window);
	if (beam_view) ALPHA *= 1.0 - smoothstep(1.16, 1.76, span.y);
}
