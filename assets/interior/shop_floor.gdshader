shader_type spatial;

uniform vec4 base_tone : source_color = vec4(0.96, 0.86, 0.73, 1.0);
uniform vec4 accent_tone : source_color = vec4(0.77, 0.85, 0.77, 1.0);
uniform vec4 seam_tone : source_color = vec4(0.84, 0.75, 0.67, 1.0);
uniform vec2 unit_size = vec2(0.6);
uniform bool plank_layout = false;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 grid = world_position.xz / unit_size;
	if (plank_layout) {
		grid.x += 0.5 * mod(floor(grid.y), 2.0);
	}
	vec2 tile = floor(grid);
	vec2 uv = fract(grid);
	vec2 edge = min(uv, 1.0 - uv);
	float seam_distance = min(edge.x * unit_size.x, edge.y * unit_size.y);
	float aa = max(fwidth(seam_distance), 0.0005);
	float tile_face = smoothstep(0.004 - aa, 0.004 + aa, seam_distance);
	float color_weight = mod(tile.x + tile.y, 2.0);
	if (plank_layout) {
		color_weight = fract(sin(dot(tile, vec2(57.2, 13.6))) * 1427.3);
	}
	vec3 surface_color = mix(base_tone.rgb, accent_tone.rgb, color_weight);
	ALBEDO = mix(seam_tone.rgb, surface_color, tile_face);
	ROUGHNESS = 0.88;
}
