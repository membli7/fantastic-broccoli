shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float phase;

void fragment(){
	float x = UV.x;
	float y = UV.y*2.0-1.0;
	float wave = sin(19.0*x-phase*31.0)+0.52*sin(37.0*x-phase*48.0);
	float d = abs(y+0.12*x*wave);
	float radius = (0.32+0.25*sin(4.0*x)+0.10*x*wave)*(1.0-x*x);
	float jet = 1.0-smoothstep(radius*0.55,radius+0.08,d);
	float core = 1.0-smoothstep(0.02,0.37,d+0.36*x);
	vec3 hot = mix(vec3(0.08,0.29,1.0),vec3(1.0,0.19,0.025),smoothstep(0.16,0.63,x));
	ALBEDO = mix(hot,vec3(0.72,0.97,1.0),core);
	ALPHA = (jet+0.24*exp(-5.0*d*d))*(1.0-smoothstep(0.54,0.98,x));
}
