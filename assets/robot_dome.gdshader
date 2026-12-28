shader_type canvas_item;

// Focus is the head rig's unit direction. The resting claw sits below eye level.
uniform vec2 focus = vec2(0.9, 0.46);
uniform float opening = 1.0;
uniform bool smiling;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	// Match the two lens ellipses in rivet_goggles.svg, independent of import scale.
	vec2 p = UV * vec2(280.0, 176.0);
	bool near_eye = p.x < 155.0;
	vec4 lens = near_eye ? vec4(94.0, 88.0, 43.0, 46.0) : vec4(207.0, 78.0, 30.0, 40.0);
	vec2 d = (p - lens.xy) / lens.zw;
	float aa = max(0.01, 0.5 * length(fwidth(p) / lens.zw));
	float radius = length(d);
	if (radius < 1.0 + aa) {
		vec2 aim = focus * vec2(0.45, 0.38) - vec2(0.0, 0.19);
		aim /= max(1.0, length(aim) / 0.45);
		vec2 pupil = (d - aim) * vec2(1.13, 1.0);
		float iris = 1.0 - smoothstep(0.5 - aa, 0.5 + aa, length(pupil));
		float shine = 1.0 - smoothstep(0.15 - aa, 0.15 + aa, length(pupil + vec2(0.13, 0.2)));
		vec3 ink = mix(vec3(0.052, 0.026, 0.017), vec3(0.19, 0.10, 0.052), pupil.y + 0.5);
		ink *= 1.0 - 0.55 * smoothstep(0.38, 0.48, length(pupil));
		vec3 paint = mix(COLOR.rgb, mix(ink, vec3(1.0), shine) * tint.rgb, iris);

		// Copper shutters close inside the rims. Reverse the seam for a happy squint.
		if (opening < 1.0) {
			float curve = (smiling ? -0.46 : 0.46) * (0.62 - d.x * d.x);
			float lid = abs(d.y - curve * (1.0 - opening));
			float mask = smoothstep(opening * 1.2 - aa, opening * 1.2 + aa, lid);
			float end = max(0.0, abs(d.x) - 0.64);
			float seam = 1.0 - smoothstep(0.12 - aa, 0.12 + aa, length(vec2(end, lid)));
			vec3 metal = mix(vec3(1.0, 0.65, 0.23), vec3(0.65, 0.21, 0.06), 0.55 + 0.45 * d.y);
			metal *= 1.0 - 0.35 * smoothstep(0.74, 1.0, radius);
			metal = mix(metal, vec3(0.15, 0.05, 0.02), seam);
			paint = mix(paint, metal * tint.rgb, max(mask, 1.0 - smoothstep(0.08, 0.25, opening)));
		}
		COLOR.rgb = mix(COLOR.rgb, paint, 1.0 - smoothstep(1.0 - aa, 1.0 + aa, radius));
	}
}
