shader_type canvas_item;

uniform float noise_scale : hint_range(40.0, 600.0) = 240.0;
uniform float flicker_rate : hint_range(5.0, 60.0) = 30.0;

float rand(vec2 co) {
	return fract(sin(dot(co, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float band_y = floor(uv.y * noise_scale);
	float frame = floor(TIME * flicker_rate);
	float n = rand(vec2(band_y, frame));
	float n2 = rand(vec2(floor(uv.x * 90.0), frame + band_y * 0.13));
	float grain = mix(n, n2, 0.35);
	float band = 0.85 + 0.15 * rand(vec2(frame, 7.0));
	float scan = 0.82 + 0.18 * sin(uv.y * 900.0 + TIME * 42.0);
	float v = grain * band * scan;
	COLOR = vec4(vec3(v), 1.0);
}
