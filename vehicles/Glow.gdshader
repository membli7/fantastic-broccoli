shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never;
uniform vec4 tint : source_color;

void fragment() {
	vec2 d = abs(UV * 2.0 - 1.0);
	float fade = 1.0 - smoothstep(0.36, 1.0, length(d * d));
	ALBEDO = tint.rgb;
	ALPHA = fade * 0.55;
}
