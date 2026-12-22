shader_type spatial;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
varying vec3 world_pos;
uniform bool powered = true;
uniform bool lightweight = false;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;

}

void fragment() {
	vec2 plane = world_pos.xz;
	float fine = texture(grain, plane * 0.53).r;
	if (lightweight) {
		ALBEDO = vec3(0.145,0.163,0.19)*(0.76+fine*0.4);
		ROUGHNESS = 0.52;
		SPECULAR = 0.34;
	} else {
		float broad = texture(grain, plane * 0.046).r;
		float rain = smoothstep(0.48,0.71,broad + 0.13*(fine-0.5));
		float near_fade = 1.0-smoothstep(9.0,36.0,length(VERTEX));
		rain = mix(0.34,rain,0.3+0.7*near_fade);
		float grit = texture(grain, plane * 2.8).r;
		ALBEDO = vec3(0.145,0.163,0.19) * (0.57 + fine*0.42 + grit*0.41 - rain*0.20);
		ROUGHNESS = mix(0.54,0.245,rain) + 0.13*(fine-0.5);
		NORMAL_MAP = vec3(0.5+(grit-0.5)*0.31,0.5+(fine-0.5)*0.22,1.0);
		NORMAL_MAP_DEPTH = near_fade*(1.0-0.63*rain);
		SPECULAR = 0.65;
		// Glints from the rows of lamps on wet tarmac. Distort along the runoff.
		if (powered) {
			float x = min(abs(plane.x-60.0),abs(plane.x-330.0));
			float z = -plane.y;
			float row = min(min(abs(z-121.0),abs(z-166.0)),min(abs(z-211.0),abs(z-266.0)));
			if(z>=320.0){
				row = abs(mod(z-319.5,25.0)-12.5);
				x -= 3.5;
			}
			float spread = (x-5.0+(fine-0.5)*1.6);
			float glint = 1.0/(1.0+spread*spread*4.0+row*row*0.028);
			EMISSION = vec3(0.39,0.235,0.12)*glint*(0.12+rain)*grit;
		}
	}
}
