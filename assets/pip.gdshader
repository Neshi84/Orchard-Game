shader_type canvas_item;

uniform float blink : hint_range(0.0, 1.0) = 0.0;
uniform float fill : hint_range(0.0, 1.0) = 0.0;
uniform vec4 fruit_color : source_color = vec4(1.0, 0.12, 0.08, 1.0);
uniform float tilt = 0.0;

void fragment() {
	vec2 pixel = UV / TEXTURE_PIXEL_SIZE;
	vec4 paint = texture(TEXTURE, UV);

	// Close the enamel eyelids over each of the two painted eyes.
	vec2 eye = pixel.x < 550.0 ? (pixel - vec2(458.0, 340.0)) / vec2(82.0, 96.0)
		: (pixel - vec2(617.0, 319.0)) / vec2(51.0, 84.0);
	eye.x -= (pixel.x < 550.0 ? 0.05 : 0.21) * eye.y;
	if (blink > 0.0 && length(eye) < 1.04) {
		float crease = eye.y - 0.14 + 0.26 * eye.x * eye.x;
		float lid = smoothstep(1.05 - blink * 1.2, 1.18 - blink * 1.2, abs(crease));
		vec3 enamel = mix(vec3(0.0, 0.46, 0.44), vec3(0.06, 0.68, 0.65), 0.6 - 0.4 * eye.y);
		enamel *= mix(0.2, 1.0, smoothstep(0.045, 0.13, abs(crease)));
		paint.rgb = mix(paint.rgb, enamel, lid * smoothstep(0.0, 0.25, blink));
	}

	// Keep the liquid level in world space while the chassis banks.
	vec2 glass = (pixel - vec2(494.0, 746.0)) / vec2(139.0, 143.0);
	if (fill > 0.0 && length(glass) < 1.0) {
		float surface = dot(glass, vec2(sin(tilt), cos(tilt))) - 1.04 + 1.94 * fill;
		float liquid = smoothstep(-0.04, 0.04, surface);
		vec3 juice = fruit_color.rgb * (1.0 - 0.42 * dot(glass, glass));
		juice += vec3(0.32) * (1.0 - smoothstep(0.0, 0.13, surface));
		float reflection = smoothstep(0.78, 1.0, paint.b);
		paint.rgb = mix(paint.rgb, juice, liquid * (1.0 - 0.88 * reflection));
	}
	COLOR = paint;
}
