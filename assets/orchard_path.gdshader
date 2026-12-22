shader_type canvas_item;

uniform sampler2D atlas : source_color, filter_linear, repeat_disable;
varying float camera_left;

void vertex() {
	camera_left = -CANVAS_MATRIX[3].x / CANVAS_MATRIX[0].x;
}

// Atlas rows have different painted heights. Align their verges before
// blending so the track stays under the characters across both joins.
vec2 strip_uv(vec2 pixel, float center, vec4 edges, float width) {
	float x = (pixel.x - center) / 2172.0 + 0.5;
	float top = 71.0 - width * 0.5;
	float bottom = top + width;
	float y = mix(edges.x, edges.y, min(pixel.y / top, 1.0));
	y += (edges.z - edges.y) * clamp((pixel.y - top) / width, 0.0, 1.0);
	y += (edges.w - edges.z) * max((pixel.y - bottom) / (160.0 - bottom), 0.0);
	return vec2(x, y / 724.0);
}

vec3 terrain(vec2 p) {
	float bend = 3.0 * sin(p.x * 0.009) + 1.6 * sin(p.x * 0.021);
	p.y += bend * (1.0 - smoothstep(3650.0, 4400.0, p.x)) * (1.0 - smoothstep(103.0, 121.0, p.y));

	// Overlap on plain patches of grass, away from flowers and stepping stones.
	vec3 trail = texture(atlas, strip_uv(p, 1018.0, vec4(3.0, 70.0, 137.0, 241.0), 44.0)).rgb;
	vec3 lane = texture(atlas, strip_uv(p, 2935.0, vec4(247.0, 298.0, 393.0, 480.0), 59.0)).rgb;
	vec3 paving = texture(atlas, strip_uv(p, 4765.0, vec4(485.0, 540.0, 634.0, 721.0), 59.0)).rgb;
	vec3 ground = mix(trail, lane, smoothstep(1855.0, 1900.0, p.x));
	return mix(ground, paving, smoothstep(3890.0, 3918.0, p.x));
}

void fragment() {
	// The sprite covers world y = 920..1080. Roots sit at 964 and feet at 988.
	vec2 p = UV * vec2(5760.0, 160.0);
	vec3 ground = terrain(p);
	if (p.y > 104.0) {
		vec3 grass = terrain(p + vec2(0.025 * camera_left, 0.0));
		ground = mix(ground, grass, smoothstep(104.0, 113.0, p.y));
	}
	COLOR = vec4(ground, smoothstep(2.0, 31.0, p.y));
}
