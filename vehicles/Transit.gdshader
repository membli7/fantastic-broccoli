shader_type spatial;
varying vec3 p;
varying vec3 face;
varying flat vec3 size;
void vertex() {
	size = vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	p = VERTEX*size;
	face = NORMAL;
	// Rake the windscreen and tuck the roof in along the rails.
	if(size.y>0.9 && size.y<1.0) {
		VERTEX.z += max(0.0,-VERTEX.z)*0.082*(VERTEX.y+0.5);
		VERTEX.x *= 1.0-0.035*(VERTEX.y+0.5);
	}
}
void fragment(){
	vec3 tint = COLOR.rgb;
	ALBEDO = tint;
	ROUGHNESS = 0.39;
	if (size.y>1.3) {
		float edge = min(abs(p.y-0.12),abs(p.y+0.386));
		float trim = smoothstep(0.008,0.02,edge);
		if(abs(face.x)>0.65) {
			float door = min(abs(p.z+1.08),abs(p.z-0.86));
			trim *= smoothstep(0.004,0.019,door);
			if(abs(p.z+0.98)<0.044 && abs(p.y-0.012)<0.135) trim = 0.04;
			float hub = length(vec2(abs(p.z)-1.75,p.y+0.62));
			trim *= smoothstep(0.39,0.439,hub);
			float slash = fract((p.z-1.8*p.y)*1.5);
			if(p.z>0.7 && p.y>-0.19 && p.y<0.18 && slash<0.53) ALBEDO=mix(tint,vec3(0.98,0.81,0.45),0.8);
		}
		if(face.z< -0.7 && abs(p.x)<0.47 && abs(p.y+0.031)<0.172) {
			ALBEDO = vec3(0.032+0.25*step(0.75,fract(p.y*14.0)));
		}
		ALBEDO *= (0.23+trim*0.77)*(0.82+0.22*p.y);
		EMISSION = ALBEDO*(0.047+0.11*smoothstep(-0.28,0.28,p.y));
	} else if(size.y>0.91 && size.y<0.97){
		vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL);
		EMISSION = vec3(0.1,0.16,0.22)*(0.23+smoothstep(-0.2,0.32,ray.y)+0.46*p.y);
		ROUGHNESS = 0.16;
	} else if(abs(size.y-0.24)<0.004) {
		float bulb = length(vec2(abs(p.x)-0.084,p.y));
		EMISSION = tint*(0.24+1.32*(1.0-smoothstep(0.056,0.083,bulb)));
	}
}
