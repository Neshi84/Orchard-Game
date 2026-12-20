shader_type canvas_item;

// Distance the top tread has advanced, as a fraction of the sprite width.
uniform float travel = 0.0;
const vec2 ART_SIZE = vec2(2172.0, 724.0);

void fragment() {
	vec2 pixel = UV * ART_SIZE;
	vec4 paint = texture(TEXTURE, UV);

	// Scroll one leather panel along the straight run, keeping the end caps fixed.
	float tread = smoothstep(175.0, 222.0, pixel.x) * (1.0 - smoothstep(1945.0, 1996.0, pixel.x));
	tread *= smoothstep(214.0, 221.0, pixel.y) * (1.0 - smoothstep(272.0, 279.0, pixel.y));
	if (tread > 0.0) {
		float sample_x = 805.0 + mod(pixel.x - 805.0 - travel * ART_SIZE.x, 260.0);
		paint = mix(paint, texture(TEXTURE, vec2(sample_x / ART_SIZE.x, UV.y)), tread);
	}

	// Rotate the ring of rivets on each roller, leaving the axle and rim in place.
	vec2 center = vec2(pixel.x < ART_SIZE.x * 0.5 ? 154.0 : 2017.0, 414.0);
	vec2 spoke = pixel - center;
	float radius = length(spoke);
	float ring = smoothstep(53.0, 62.0, radius) * (1.0 - smoothstep(102.0, 110.0, radius));
	if (ring > 0.0) {
		float angle = -travel * ART_SIZE.x / 145.0;
		mat2 turn = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
		paint = mix(paint, texture(TEXTURE, (center + turn * spoke) / ART_SIZE), ring);
	}
	COLOR = paint;
}
