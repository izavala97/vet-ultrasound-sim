float contraction(float along, float peak) {
	return mix(0.86, 1.0, smoothstep(0.0, 0.5, abs(along - peak)));
}
