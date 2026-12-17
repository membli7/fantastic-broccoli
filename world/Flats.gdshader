shader_type spatial;
uniform bool powered = true;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec2 facade;
varying flat float seed;
varying flat float width;
varying flat float wall;
void vertex(){
	bool end = abs(NORMAL.x)>0.5;
	width = end ? 20.0 : 26.0;
	wall = 1.0-abs(NORMAL.y);
	seed = dot(MODEL_MATRIX[3].xz,vec2(0.127,0.231))+dot(NORMAL,vec3(0.71,0.0,0.37));
	facade = vec2((end ? VERTEX.z : VERTEX.x)*width,(MODEL_MATRIX*vec4(VERTEX,1.0)).y);
}
void fragment(){
	vec2 uv = facade;
	float level = floor(uv.y/3.2);
	float h = mod(uv.y,3.2);
	float spacing = width/(width>22.0 ? 6.0 : 5.0);
	float bay = (uv.x+width*0.5)/spacing;
	float x = (fract(bay)-0.5)*spacing;
	float id = fract(sin(floor(bay)*72.26+level*32.74+seed)*1854.31);
	float grainy = texture(grain,uv*0.18).r;
	float sill = level==0.0 ? 0.38 : 0.96;
	float half_w = level==0.0 ? 1.72 : 1.19;
	float shade = 0.6+0.4*smoothstep(0.0,0.46,h);
	vec3 plaster = COLOR.rgb*(0.85+0.21*grainy)*shade;
	if(h>2.99) plaster *= 0.64;
	if(abs(x)>spacing*0.5-0.125) plaster *= 0.72;
	if(level==0.0) plaster = mix(plaster,vec3(0.22,0.23,0.23),0.58);
	ALBEDO = plaster;
	ROUGHNESS = 0.76;
	if(wall>0.5 && abs(x)<half_w+0.10 && h>sill-0.10 && h<2.69) {
		ALBEDO = vec3(0.067,0.079,0.095);
		float frame = min(min(half_w-abs(x),2.57-h),h-sill);
		if(frame>0.0 && abs(x)>0.044 && abs(h-2.22)>0.035){
			ROUGHNESS = 0.21;
			ALBEDO = vec3(0.055,0.088,0.12);
			if(level==0.0 && id<0.37) {
				ALBEDO = vec3(0.19,0.235,0.26)*(0.72+0.28*sin(49.0*h));
			}
			float light = smoothstep(0.43,0.49,id);
			vec3 tint = id>0.85 ? vec3(0.41,0.63,0.78) : vec3(1.0,0.716,0.402);
			float curtain = (abs(x)>half_w*(0.5+0.43*id) ? 0.36+0.13*cos(x*34.0) : 1.0);
			float blind = (h>2.56-fract(id*7.0)*0.76 ? 0.32 : 1.0);
			float falloff = (0.3+0.58*smoothstep(sill,2.3,h))*smoothstep(0.0,0.13,frame);
			EMISSION = vec3(0.062,0.093,0.137)*smoothstep(sill-0.5,2.5,h)+tint*falloff*curtain*blind*(powered ? light : 0.0);
		}
	}
}
