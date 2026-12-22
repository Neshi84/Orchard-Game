shader_type canvas_item;

// Each piece has a separate subdivided mesh. Use atlas pixels for the
// painted joint pivots and world pixels for the solved leg positions.
uniform vec4 region;
uniform int piece; // head, tail, foreleg, hind shin
uniform float clock;
uniform float wind;
uniform float blink;
uniform float flick;
uniform vec2 knee;
uniform vec2 wrist;
uniform float toe_angle;

vec2 rotate_point(vec2 v, float angle) {
	float c = cos(angle);
	float s = sin(angle);
	return vec2(v.x * c - v.y * s, v.x * s + v.y * c);
}

vec2 bone(vec2 v, vec2 source, vec2 target, float width) {
	vec2 axis = normalize(source);
	float along = dot(v, axis) / length(source);
	vec2 cross_axis = normalize(vec2(target.y, -target.x));
	return target * along + cross_axis * dot(v, vec2(axis.y, -axis.x)) * width;
}

void vertex() {
	vec2 p = region.xy + UV * region.zw;
	if (piece == 0) {
		// The two ear bases sit at different heights on the skull.
		float back = 1.0 - smoothstep(195.0, 243.0, p.x);
		float ear = 1.0 - smoothstep(115.0, mix(175.0, 265.0, back), p.y);
		VERTEX.x -= ear * (wind * 4.2 + flick * mix(-1.8, 4.5, back));
		VERTEX.y += ear * back * flick * 2.0;
		float eye = (1.0 - smoothstep(35.0, 65.0, abs(p.x - 329.0)))
			* (1.0 - smoothstep(40.0, 80.0, abs(p.y - 292.0)));
		VERTEX.y -= eye * blink * (p.y - 292.0) * 0.107;
	} else if (piece == 1) {
		float tip = 1.0 - UV.x;
		VERTEX.y += smoothstep(0.0, 1.0, tip) *
			(3.0 * sin(clock * 3.2 - 4.0 * tip) + wind * 3.5 * sin(clock * 12.0 - 3.0 * tip));
	} else {
		bool fore = piece == 2;
		vec2 joint = fore ? vec2(715.0, 777.0) : vec2(1325.0, 654.0);
		vec2 pad = fore ? vec2(729.0, 918.0) : vec2(1242.0, 918.0);
		float scale = fore ? 0.087 : 0.077;
		vec2 lower = knee + bone(p - joint, pad - joint, wrist - knee, scale);
		if (fore) {
			vec2 shoulder = vec2(748.0, 620.0);
			vec2 upper = bone(p - shoulder, joint - shoulder, knee, scale);
			lower = mix(upper, lower, smoothstep(719.0, 830.0, p.y));
		}
		vec2 paw = wrist + rotate_point((p - pad) * scale, toe_angle);
		VERTEX = mix(lower, paw, smoothstep(860.0, 918.0, p.y));
	}
	UV = p / vec2(1536.0, 1024.0);
}
