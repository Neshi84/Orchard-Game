shader_type canvas_item;

// Distance in game pixels, driven by the same eased step as the bottle.
uniform float travel = 0.0;

void fragment() {
	vec2 texel = TEXTURE_PIXEL_SIZE;
	vec2 p = UV / texel;
	// Solid-color drawing commands share the material but use a 1 px texture.
	if (texel.x < 0.01 && p.y < 32.0) {
		// Repeat the two inner slate plates. Explicit gradients prevent a blurry
		// seam as the sampling position wraps to the first plate.
		vec2 tread = vec2(788.0 + mod((p.x - travel) * 7.75, 248.0), 782.0 + p.y * 7.5);
		COLOR = textureGrad(TEXTURE, tread * texel, dFdx(UV) * 7.75, dFdy(UV) * 7.5);
	} else if (p.y < 400.0 && p.x > 1100.0) {
		// Spin the four inset bolt holes. Keep the polished rim and center
		// highlight facing the sun rather than rotating the entire painting.
		vec2 axle = vec2(1277.5, 246.5);
		vec2 v = p - axle;
		float radius = length(v);
		float ring = smoothstep(65.0, 70.0, radius) * (1.0 - smoothstep(117.0, 122.0, radius));
		float angle = -travel / 18.0;
		mat2 turn = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
		COLOR = mix(COLOR, texture(TEXTURE, (axle + turn * v) * texel), ring);
	}
}
