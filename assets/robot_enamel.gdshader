shader_type canvas_item;

// Refinish only the painted tank. Keep the brass, glass dial, ink and highlights.
uniform vec4 enamel : source_color = vec4(0.0);
uniform bool rivet;
uniform bool turning;
uniform float yaw;

// The source tanks have a painted-on gauge. During a swivel, sample a
// clean enamel panel beneath the moving hardware, stopping at the waist.
vec4 shell(float x, float y) {
	float u = asin(clamp(x, -1.0, 1.0)) + yaw;
	float panel = fract(u / 1.57 + 0.52);
	vec2 sample_at = rivet ? vec2(385.0 + panel * 60.0, 167.0 + y * 145.0)
	                       : vec2(486.0 + panel * 112.0, 608.0 + y * 188.0);
	float seam = smoothstep(0.006, 0.027, min(panel, 1.0 - panel));
	float light = 0.97 - 0.48 * x * x - 0.07 * x;
	float gleam = 1.0 - smoothstep(0.02, 0.22, length(vec2(x + 0.52, y - 0.18)));
	return vec4(sample_at, light * mix(0.58, 1.0, seam), gleam);
}

void fragment() {
	vec2 p = UV / TEXTURE_PIXEL_SIZE;
	bool tank = !rivet || (p.x > 208.0 && p.x < 759.0 && p.y > 12.0 && p.y < 496.0);
	if (tank && turning) {
		float x = rivet ? (p.x - 483.0) / 268.0 : (p.x - 656.0) / 353.0;
		float top = rivet ? 152.0 - 27.0*x*x : 595.0 - 34.0*x*x;
		float bottom = rivet ? 340.0 - 36.0*x*x : 825.0 - 46.0*x*x;
		float width = 0.99 - 0.13 * smoothstep(0.0, 122.0, top - p.y);
		if (p.y < bottom && abs(x) > width) {
			discard;
		}
		if (p.y > top && p.y < bottom) {
			float y = (p.y - top) / (bottom - top);
			vec4 panel = shell(x, y);
			COLOR.rgb = texture(TEXTURE, panel.xy * TEXTURE_PIXEL_SIZE).rgb * panel.z + vec3(0.19, 0.14, 0.08) * panel.w;
			if (abs(x) > 0.96 || p.y > bottom - 6.0) {
				COLOR.rgb = vec3(0.19, 0.065, 0.02);
			}
		} else if (p.y <= top && p.y > top - (rivet ? 76.0 : 94.0)) {
			float y = (top - p.y) / (rivet ? 76.0 : 94.0);
			vec2 band = rivet ? vec2(462.0, 151.0 - 76.0*y) : vec2(617.0, 595.0 - 94.0*y);
			COLOR.rgb = texture(TEXTURE, band * TEXTURE_PIXEL_SIZE).rgb * (1.0 - 0.48*x*x);
			if (abs(x) > width - 0.04 || top - p.y < 6.0) {
				COLOR.rgb = vec3(0.19, 0.065, 0.02);
			}
		}
	}
	if (tank && enamel.a > 0.0) {
		vec3 c = COLOR.rgb;
		vec2 dial = rivet ? (p - vec2(562, 237)) / vec2(110, 110) : (p - vec2(747, 717)) / vec2(128, 128);
		float mask = smoothstep(0.065, 0.24, c.r - c.g) * smoothstep(0.15, 0.36, c.r);
		if (!turning) {
			mask *= smoothstep(0.78, 0.93, length(dial));
		}
		float shine = min(c.g, c.b);
		vec3 coated = enamel.rgb * (c.r - shine) + vec3(shine);
		COLOR.rgb = mix(c, coated, mask);
	}
}
