shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
void fragment() {
	vec2 p = abs(UV*2.0-1.0);
	float shadow = (1.0-smoothstep(0.47,1.0,p.x))*(1.0-smoothstep(0.59,1.0,p.y));
	float streak = exp(-70.0*pow(abs(p.x-0.51),2.0))*smoothstep(0.56,0.65,UV.y)*(1.0-smoothstep(0.68,1.0,UV.y));
	ALBEDO = mix(vec3(0.004,0.006,0.012),vec3(0.86,0.045,0.023),streak);
	ALPHA = shadow*0.69;
}
