shader_type canvas_item;

uniform bool sleeping = false;
uniform float clock;
uniform float fold;

void vertex() {
	// Animate in pose-local coordinates before selecting that pose on the sheet.
	float upper = 1.0 - smoothstep(0.28, 0.86, UV.y);
	if (sleeping) {
		VERTEX.y -= upper * (sin(clock * 2.4) * 2.6 + fold * 4.0);
		VERTEX.x += sin(clock * 2.4) * (UV.x - 0.5) * 1.6;
		VERTEX.y += smoothstep(0.6, 0.94, UV.x) * sin(clock * 4.2) * 1.4;
		UV = (vec2(957.0, 200.0) + UV * vec2(817.0, 640.0)) / vec2(1774.0, 887.0);
	} else {
		float tips = 1.0 - smoothstep(0.12, 0.37, UV.y);
		float twitch = pow(max(0.0, cos(clock * 5.0)), 8.0);
		VERTEX.x += upper * (sin(clock * 3.2) * 3.0 + fold * 10.0);
		VERTEX.x += tips * twitch * (UV.x < 0.68 ? -4.0 : 3.0);
		VERTEX.y += upper * (fold * 17.0 - cos(clock * 3.2) * 1.7);
		UV = UV * vec2(930.0, 840.0) / vec2(1774.0, 887.0);
	}
}
