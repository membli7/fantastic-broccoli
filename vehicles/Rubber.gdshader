shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float clock_seconds;
varying float opacity;

void vertex(){
	opacity = 1.0-smoothstep(7.0,12.0,clock_seconds-INSTANCE_CUSTOM.x);
}

void fragment(){
	float edge = 1.0-smoothstep(0.39,0.5,abs(UV.x-0.5));
	float grooves = smoothstep(0.04,0.15,abs(fract(UV.x*4.0)-0.5));
	ALBEDO = vec3(0.005,0.004,0.009);
	ALPHA = opacity*edge*mix(0.49,0.87,grooves);
}
