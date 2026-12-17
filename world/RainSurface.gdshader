shader_type spatial;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform bool asphalt;
uniform bool powered = true;
varying vec3 world_pos;
varying vec3 face;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec2 plane = abs(face.y)>0.7 ? world_pos.xz : vec2(abs(face.x)>0.7 ? world_pos.z : world_pos.x, world_pos.y);
	float fine = texture(grain, plane * 0.53).r;
	float broad = texture(grain, plane * 0.046).r;
	vec3 tint = COLOR.rgb;
	if (asphalt) {
		float rain = smoothstep(0.48,0.71,broad + 0.13*(fine-0.5));
		float near_fade = 1.0-smoothstep(9.0,36.0,length(VERTEX));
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
			float spread = (x-5.0+(fine-0.5)*1.6);
			float glint = 1.0/(1.0+spread*spread*4.0+row*row*0.028);
			EMISSION = vec3(0.39,0.235,0.12)*glint*(0.12+rain)*grit;
		}
	} else {
		float ao = mix(0.48,1.0,smoothstep(0.0,2.0,world_pos.y));
		if (face.y>0.7) { ao = 1.0; }
		ALBEDO = tint * (0.78 + 0.21*fine + 0.23*broad) * ao;
		ROUGHNESS = 0.69;
		if (abs(face.y)<0.2 && world_pos.y>5.0 && (plane.x>400.0 || plane.x< -400.0 ||
				world_pos.x<0.0 || world_pos.x>400.0 || world_pos.z>0.0 || world_pos.z< -400.0)) {
			vec2 cell = plane / vec2(2.4,3.25);
			vec2 pane = abs(fract(cell)-0.5);
			float lit = fract(sin(dot(floor(cell),vec2(14.51,31.13)))*1531.0);
			float mask = (1.0-smoothstep(0.23,0.33,pane.x))*(1.0-smoothstep(0.13,0.24,pane.y));
			EMISSION = mix(vec3(0.16,0.26,0.4),vec3(0.63,0.42,0.22),step(0.88,lit))*mask*step(0.63,lit);
		}
	}
}
