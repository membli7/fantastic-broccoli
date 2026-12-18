shader_type spatial;
uniform bool striped = false;
uniform bool coupe = false;
uniform vec4 paint : source_color;
varying vec3 local;
void vertex(){ local = VERTEX; }
void fragment(){
	vec3 p = abs(local);
	float arch = length(vec2(p.z-1.25,local.y+0.302));
	if(p.x>0.62 && arch<0.367) discard;
	vec3 r = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
	float rim = pow(1.0-max(dot(NORMAL,VIEW),0.0),3.0);
	float horizon = smoothstep(-0.04,0.22,r.y);
	float highlight = exp(-abs(r.y-0.25)*18.0);
	float seam = coupe ? min(abs(local.z-0.59),abs(local.z+0.68)) : min(abs(local.z-0.24),abs(local.z+0.87));
	float gap = (1.0-smoothstep(0.003,0.009,seam))*step(0.80,p.x)*step(0.395,arch);
	ALBEDO = paint.rgb*(0.76+local.y*0.23)*(1.0-0.86*gap);
	if(striped && local.y>(coupe ? 0.67 : 0.8) && abs(p.x-0.161)<0.079) ALBEDO = vec3(0.04,0.81,0.72);
	ROUGHNESS = 0.225;
	METALLIC = 0.24;
	SPECULAR = 0.72;
	EMISSION = (vec3(0.11,0.15,0.20)*(0.2*horizon+0.76*rim+0.75*highlight)+paint.rgb*(0.08+0.11*horizon))*(1.0-gap);
}
