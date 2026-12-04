shader_type sky;

uniform vec4 zenith : source_color = vec4(0.514, 0.698, 0.8, 1.0);
uniform vec4 lower_sky : source_color = vec4(0.702, 0.831, 0.859, 1.0);
uniform vec4 horizon : source_color = vec4(0.918, 0.863, 0.769, 1.0);
uniform vec4 moon_color : source_color = vec4(0.99, 0.94, 0.80, 1.0);
uniform float night_amount = 0.0;

float star_hash(vec3 cell) {
	return fract(sin(dot(cell, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

void sky() {
	float altitude = max(EYEDIR.y, 0.0);
	vec3 color = mix(horizon.rgb, lower_sky.rgb, smoothstep(0.0, 0.28, altitude));
	color = mix(color, zenith.rgb, smoothstep(0.12, 0.88, altitude));
	if (night_amount > 0.001) {
		vec3 grid = EYEDIR * 94.0;
		vec3 cell = floor(grid);
		float seed = star_hash(cell);
		float radius = mix(0.09, 0.18, star_hash(cell + 11.0));
		float star = step(0.955, seed) * (1.0 - smoothstep(radius * 0.4, radius, length(fract(grid) - 0.5)));
		color += vec3(0.55, 0.63, 0.76) * star * night_amount * smoothstep(0.08, 0.32, altitude);

		vec3 moon_direction = normalize(vec3(0.55, 0.49, 0.68));
		float distance_to_moon = length(EYEDIR - moon_direction);
		float disc = 1.0 - smoothstep(0.029, 0.030, distance_to_moon);
		float cutout = 1.0 - smoothstep(0.025, 0.026, length(EYEDIR - normalize(moon_direction + vec3(0.016, 0.014, -0.02))));
		float glow = (1.0 - smoothstep(0.025, 0.13, distance_to_moon)) * 0.09;
		color = mix(color, moon_color.rgb, (disc * (1.0 - cutout) * 0.92 + glow) * night_amount);
	}
	COLOR = color;
}
