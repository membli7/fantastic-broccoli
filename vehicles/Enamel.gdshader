shader_type spatial;
uniform int livery = 0;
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
	// Mirrored graphics in body space. The roof upgrade stays independent.
	if(livery != 0) {
		vec3 ink = vec3(0.012,0.019,0.043);
		vec3 pearl = vec3(0.98,0.91,0.72);
		float u = local.z;
		float v = local.y;
		bool flank = p.x>0.72 && v<0.33 && v> -0.24;
		bool deck = p.z>0.94 && p.x<0.65 && v>0.14 && v<0.57;
		if(livery==1) {
			float edge = flank ? v-0.12*u : p.x-0.32;
			if((flank || deck) && abs(edge)<0.105)
				ALBEDO = abs(edge)<0.072 ? ink : vec3(0.16,0.95,0.76);
		} else if(livery==2) {
			vec2 uv = flank ? vec2(u,v-0.08*u) : vec2(u,local.x);
			if((flank && abs(uv.y)<0.14) || (deck && abs(uv.y)<0.28))
				ALBEDO = mix(ink,pearl,mod(floor(uv.x/0.14)+floor(uv.y/0.14),2.0));
		} else if(livery==3) {
			float band = flank ? v-0.18*abs(u+0.35)+0.12 : abs(local.x+0.16)-0.17;
			if((flank || deck) && abs(band)<0.13)
				ALBEDO = band>0.045 ? vec3(1.0,0.65,0.05) : (band> -0.045 ? vec3(1.0,0.15,0.025) : vec3(0.66,0.02,0.16));
		} else {
			float bolt = flank ? v-0.16*u : local.x;
			float slash = mod(u-1.35*bolt,0.45);
			if((flank || deck) && abs(bolt)<0.18 && slash<0.34)
				ALBEDO = slash<0.24 ? ink : vec3(0.65,1.0,0.075);
		}
	}
	if(striped && local.y>(coupe ? 0.67 : 0.8) && abs(p.x-0.161)<0.079) ALBEDO = vec3(0.04,0.81,0.72);
	ROUGHNESS = 0.225;
	METALLIC = 0.24;
	SPECULAR = 0.72;
	EMISSION = (vec3(0.11,0.15,0.20)*(0.2*horizon+0.76*rim+0.75*highlight)+paint.rgb*(0.08+0.11*horizon))*(1.0-gap);
}
