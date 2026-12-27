shader_type canvas_item;

// Clip the square backing outside the curved copper rim. The artwork stretches
// with the panel, so keep the radii in texture coordinates.
void fragment() {
	vec2 edge = min(UV, 1.0 - UV);
	vec2 corner = max(1.0 - edge / vec2(0.060, 0.089), vec2(0.0));
	float radius = length(corner);
	float feather = max(fwidth(radius), 0.001);
	COLOR.a *= 1.0 - smoothstep(1.0 - feather, 1.0, radius);
}
