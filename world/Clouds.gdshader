shader_type spatial;
render_mode unshaded, fog_disabled, cull_front, depth_draw_never, shadows_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
void fragment() {
	vec3 ray = normalize((INV_VIEW_MATRIX * vec4(VERTEX,0.0)).xyz);
	float height = max(ray.y,0.0);
	vec2 uv = ray.xz*0.15/(height+0.14);
	float clouds = texture(grain,uv+vec2(TIME*0.001,0.0)).r;
	float detail = texture(grain,uv*3.0).r;
	vec3 sky = mix(vec3(0.015,0.031,0.084),vec3(0.255,0.316,0.43),exp(-height*6.5));
	ALBEDO = sky*(0.68+0.45*clouds+0.18*detail);
}
