shader_type spatial;
void fragment() {
	vec3 reflected = mat3(INV_VIEW_MATRIX) * reflect(-VIEW,NORMAL);
	float edge = pow(1.0-clamp(dot(NORMAL, VIEW),0.0,1.0),3.0);
	float sky = smoothstep(-0.06,0.55,reflected.y);
	ALBEDO = vec3(0.017,0.045,0.066);
	EMISSION = mix(vec3(0.022,0.049,0.065),vec3(0.166,0.241,0.318),sky) + edge*vec3(0.12,0.2,0.26);
	float line = 1.0-smoothstep(0.008,0.021,abs(reflected.y-0.73));
	EMISSION += vec3(0.07,0.095,0.13)*line;
	ROUGHNESS = 0.175;
	SPECULAR = 0.6;
}
