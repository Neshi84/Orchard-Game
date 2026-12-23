shader_type canvas_item;

uniform vec2 gaze = vec2(0.7, 0.0);
uniform float blink : hint_range(0.0, 1.0) = 0.0;
uniform float smile : hint_range(0.0, 1.0) = 0.0;

// Work in the original dome's atlas coordinates. Each socket has a different
// angle and width because the kettle is painted in three-quarter view.
void fragment() {
	vec2 p = UV / TEXTURE_PIXEL_SIZE;
	bool near_eye = p.x < 766.0;
	vec2 eye = p - (near_eye ? vec2(675.0, 324.0) : vec2(841.0, 300.0));
	float angle = near_eye ? 0.16 : 0.44;
	eye = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle))) * eye;
	eye /= near_eye ? vec2(59.0, 71.0) : vec2(39.0, 67.0);
	float r = length(eye);
	if (r < 1.16) {
		vec3 ink = vec3(0.19, 0.065, 0.018);
		vec3 enamel = mix(vec3(1.0, 0.55, 0.22), vec3(0.85, 0.35, 0.10), UV.x);
		vec3 cream = mix(vec3(1.0, 0.99, 0.9), vec3(1.0, 0.86, 0.64), eye.y * 0.5 + 0.5);
		vec2 pupil = eye - gaze * vec2(0.38, 0.33);
		float d = length(pupil * vec2(2.04, 1.83));
		vec3 paint = mix(ink, cream, smoothstep(0.88, 1.05, d));
		paint = mix(paint, vec3(1.0), 1.0 - smoothstep(0.1, 0.2, length(pupil + vec2(0.14, 0.21))));
		paint = mix(paint, vec3(0.52, 0.22, 0.06), smoothstep(0.88, 0.99, r));
		float crease = eye.y - 0.08 - mix(-0.23, 0.68, smile) * eye.x * eye.x;
		float shut = max(blink, smile);
		paint = mix(paint, enamel, smoothstep(1.12, 1.26, abs(crease) + shut * 1.28));
		float arc = length(vec2(eye.x * 1.42, crease * 5.0));
		paint = mix(paint, ink, (1.0 - smoothstep(0.8, 1.15, arc)) * smoothstep(0.44, 0.81, shut));
		COLOR.rgb = mix(paint, COLOR.rgb, smoothstep(1.0, 1.16, r));
	}
}
