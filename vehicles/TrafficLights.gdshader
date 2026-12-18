shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
uniform float half_length;
uniform bool braking;
varying vec2 road;
void vertex(){
	road = VERTEX.xz;
}
void fragment(){
	float side = abs(road.x);
	float streak = exp(-8.0*pow(abs(side-0.72),2.0));
	float shadow = (1.0-smoothstep(0.71,1.32,side))*(1.0-smoothstep(half_length-0.5,half_length+0.4,abs(road.y)));
	float ahead = -road.y-half_length;
	float behind = road.y-half_length;
	float head = smoothstep(-0.2,0.6,ahead)*(1.0-smoothstep(0.6,9.0,ahead));
	head *= (1.0-smoothstep(0.8,1.65+0.19*max(ahead,0.0),side))*(0.19+0.19*streak);
	float tail = smoothstep(-0.15,0.2,behind)*(1.0-smoothstep(0.2,3.1,behind))*streak;
	ALBEDO = head>0.0 ? vec3(0.54,0.73,0.94) : vec3(0.94,0.025,0.008)*tail;
	ALPHA = max(shadow*0.72, max(head,tail*(braking ? 0.83 : 0.42)));
}
