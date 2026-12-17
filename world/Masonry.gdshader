shader_type spatial;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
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
	float ao = mix(0.48,1.0,smoothstep(0.0,2.0,world_pos.y));
	if (face.y>0.7) { ao = 1.0; }
	ALBEDO = COLOR.rgb * (0.78 + 0.21*fine + 0.23*broad) * ao;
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
