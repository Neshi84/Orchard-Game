shader_type canvas_item;

// Refinish only the painted tank. Keep the brass, glass dial, ink and highlights.
uniform vec4 enamel : source_color = vec4(0.0);

void fragment() {
	vec2 p = UV / TEXTURE_PIXEL_SIZE;
	bool tank = (p.x > 208.0 && p.x < 759.0 && p.y > 12.0 && p.y < 496.0);
	if (tank && enamel.a > 0.0) {
		vec3 c = COLOR.rgb;
		vec2 dial = (p - vec2(562, 237)) / vec2(110, 110);
		float mask = smoothstep(0.065, 0.24, c.r - c.g) * smoothstep(0.15, 0.36, c.r);
		mask *= smoothstep(0.78, 0.93, length(dial));
		float shine = min(c.g, c.b);
		vec3 coated = enamel.rgb * (c.r - shine) + vec3(shine);
		COLOR.rgb = mix(c, coated, mask);
	}
}
