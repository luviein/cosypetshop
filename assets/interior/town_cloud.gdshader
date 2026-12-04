shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform vec4 cloud_top : source_color = vec4(0.96, 0.93, 0.87, 1.0);
uniform vec4 cloud_base : source_color = vec4(0.80, 0.85, 0.86, 1.0);
varying float shade;

void vertex() {
	shade = smoothstep(-0.52, 0.58, VERTEX.y + NORMAL.y * 0.30);
}

void fragment() {
	ALBEDO = mix(cloud_base.rgb, cloud_top.rgb, shade);
}
