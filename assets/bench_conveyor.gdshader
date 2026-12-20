shader_type canvas_item;

// Pixels advanced along the tread. Both parts use the same per-bench material.
uniform float travel = 0.0;

// Fold the circle into one tooth, then join its rounded tip to the wheel.
float gear_distance(vec2 delta, float pitch, float teeth, float angle) {
	float step_angle = TAU / teeth;
	float phase = mod(atan(delta.y, delta.x) - angle + 0.5 * step_angle, step_angle) - 0.5 * step_angle;
	float radius = length(delta);
	vec2 tooth = abs(vec2(sin(phase), cos(phase)) * radius - vec2(0.0, pitch - 10.0));
	float width = 11.6 - clamp(0.21 * (radius - pitch), -4.0, 3.0);
	vec2 edge = tooth - vec2(width, 18.0);
	float tip = length(max(edge, vec2(0.0))) + min(max(edge.x, edge.y), 0.0) - 6.0;
	return min(radius - pitch + 16.0, tip);
}

vec4 clockwork(vec2 p, vec4 paint, vec4 rail) {
	// The painted wheels share an outline. Keep their hubs and link and rebuild
	// only the moving brass rims, with equal tooth spacing at the contact point.
	vec2 left = p - vec2(704.0, 529.0);
	vec2 right = p - vec2(956.0, 542.0);
	float phase = travel / 27.0;
	float large = gear_distance(left, 137.64, 12.0, 0.052 - phase / 12.0);
	float small = gear_distance(right, 114.70, 10.0, 0.052 + (phase + PI) / 10.0);
	float d = min(large, small);
	vec2 local = large < small ? left / 138.0 : right / 115.0;

	float light = clamp(0.55 - dot(local, vec2(0.28, 0.35)), 0.0, 1.0);
	vec3 brass = mix(vec3(0.66, 0.29, 0.02), vec3(1.0, 0.76, 0.16), light);
	float bevel = smoothstep(-13.0, -7.0, d);
	brass = mix(brass, vec3(1.0, 0.87, 0.43), bevel * (0.36 + 0.64 * light));
	brass = mix(brass, vec3(0.13, 0.055, 0.018), smoothstep(-7.0, -4.0, d));

	float hub = min(length(left) - 95.0, length(right) - 76.0);
	float arm = abs(p.x - 836.0);
	float link = max(arm - 117.0, abs(p.y - 531.0) - 27.0 - 0.00065 * arm * arm);
	brass = mix(paint.rgb, brass, smoothstep(-1.0, 4.0, min(hub, link)));
	d = min(d, link);

	float feather = max(1.0, 0.5 * fwidth(d));
	float coverage = 1.0 - smoothstep(-feather, feather, d);
	return vec4(mix(rail.rgb, brass, coverage), max(rail.a, coverage));
}

void fragment() {
	vec2 texel = TEXTURE_PIXEL_SIZE;
	vec2 p = UV / texel;
	if (p.y < 350.0) {
		// Tile one riveted panel between the rounded ends.
		vec4 paint = texture(TEXTURE, UV);
		float tread = smoothstep(202.0, 250.0, p.x) * (1.0 - smoothstep(1435.0, 1480.0, p.x));
		tread *= smoothstep(113.0, 122.0, p.y) * (1.0 - smoothstep(189.0, 199.0, p.y));
		vec2 panel = vec2(843.0 + mod(p.x - 843.0 - travel, 172.0), p.y);
		paint = mix(paint, textureGrad(TEXTURE, panel * texel, dFdx(UV), dFdy(UV)), tread);

		// Turn the brass rivets around fixed axles.
		vec2 center = vec2(p.x < 800.0 ? 178.0 : 1510.0, 249.0);
		vec2 spoke = p - center;
		float ring = smoothstep(30.0, 34.0, length(spoke)) * (1.0 - smoothstep(54.0, 58.0, length(spoke)));
		float angle = -travel / 108.0;
		mat2 turn = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
		COLOR = mix(paint, texture(TEXTURE, (center + turn * spoke) * texel), ring);
	} else {
		// Keep the mounting bolts round on the taller iron supports.
		vec2 frame = p;
		vec2 bolt = p - vec2(p.x < 800.0 ? 253.0 : 1349.0, 433.0);
		frame.x -= 0.25 * bolt.x * (1.0 - smoothstep(33.0, 62.0, length(bolt)));

		// Continue a clear section of iron through the old painted gear area.
		bool between = p.x > 540.0 && p.x < 1090.0;
		if (between) {
			frame.x = 535.0;
		}
		vec4 support = textureGrad(TEXTURE, frame * texel, dFdx(UV), dFdy(UV));
		if (between && p.y > 450.0) {
			support.a = 0.0;
		}

		// Compensate for the narrower frame so that the wheels stay round.
		vec2 gear = vec2(815.0 + (p.x - 805.0) * 0.78, p.y);
		COLOR = clockwork(gear, texture(TEXTURE, gear * texel), support);
	}
}
