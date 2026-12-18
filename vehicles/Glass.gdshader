shader_type spatial;
uniform vec4 paint : source_color;
uniform bool coupe = false;
varying vec3 p;
void vertex(){ p=VERTEX; }
void fragment() {
	vec3 reflected = mat3(INV_VIEW_MATRIX) * reflect(-VIEW,NORMAL);
	float edge = pow(1.0-clamp(dot(NORMAL, VIEW),0.0,1.0),3.0);
	float sky = smoothstep(-0.06,0.55,reflected.y);
	ALBEDO = vec3(0.017,0.045,0.066);
	EMISSION = mix(vec3(0.022,0.049,0.065),vec3(0.166,0.241,0.318),sky) + edge*vec3(0.12,0.2,0.26);
	float line = 1.0-smoothstep(0.008,0.021,abs(reflected.y-0.73));
	EMISSION += vec3(0.07,0.095,0.13)*line;
	float t = clamp((p.y-0.304)/0.511,0.0,1.0);
	float across = abs(p.x)-mix(0.808,0.686,t);
	float front = p.z-mix(-1.048,-0.454,t);
	float rear = mix(1.79,1.428,t)-p.z;
	if(coupe){
		t = clamp((p.y-0.28)/0.407,0.0,1.0);
		across = abs(p.x)-mix(0.826,0.652,t);
		front = p.z-mix(-0.82,-0.127,t);
		rear = mix(1.72,0.825,t)-p.z;
	}
	if(across>-0.124 && (front<0.137 || rear<0.238)){
		ALBEDO = paint.rgb;
		EMISSION = paint.rgb*0.13;
	} else if(abs(p.z-(coupe ? 0.59 : 0.24))<0.046 || t<0.04 || t>0.926 || (across>-0.055 && p.z>1.12)){
		ALBEDO = vec3(0.025);
		EMISSION = vec3(0.02);
	} else if(rear<0.07){
		EMISSION *= 1.0-0.25*step(0.94,fract(p.y*18.0));
	}
	ROUGHNESS = 0.175;
	SPECULAR = 0.6;
}
