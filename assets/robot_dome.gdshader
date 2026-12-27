shader_type canvas_item;

// Animate only the painted eyes. All coordinates are in the original sheet.
uniform vec4 left_eye;
uniform vec4 right_eye;
uniform vec2 focus;
uniform float opening = 1.0;
uniform bool smiling;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 p = UV / TEXTURE_PIXEL_SIZE;
	bool near_eye = p.x < (left_eye.x + right_eye.x) * 0.5;
	vec4 eye = near_eye ? left_eye : right_eye;
	vec2 d = (p - eye.xy) / eye.zw;
	d.x -= d.y * (near_eye ? 0.19 : 0.48);
	float r = length(d);
	if (r < 1.13) {
		vec2 printed = p - focus * (1.0 - smoothstep(0.5, 0.88, r));
		vec3 paint = texture(TEXTURE, printed * TEXTURE_PIXEL_SIZE).rgb;
		if (opening < 1.0) {
			// Slide copper eyelids across the eyes without scaling the pupils.
			float curve = (smiling ? -0.38 : 0.38) * (0.75 - d.x*d.x);
			float lid = abs(d.y - curve * (1.0 - opening));
			float mask = smoothstep(opening*1.24 - 0.05, opening*1.24 + 0.015, lid);
			float line = (1.0 - smoothstep(0.035, 0.15, lid)) * (1.0 - smoothstep(0.62, 0.82, abs(d.x)));
			vec2 copper = vec2(721.0 + 10.0*d.x, 344.0 + 35.0*d.y);
			vec3 metal = texture(TEXTURE, copper * TEXTURE_PIXEL_SIZE).rgb;
			vec3 shut = mix(metal, vec3(0.195,0.069,0.024), line * (1.0 - smoothstep(0.13,0.4,opening)));
			paint = mix(paint, shut, mask);
		}
		COLOR.rgb = mix(COLOR.rgb, paint * tint.rgb, 1.0 - smoothstep(1.01, 1.13, r));
	}
}
