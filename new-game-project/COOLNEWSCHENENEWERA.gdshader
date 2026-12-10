shader_type spatial;

varying float f;

void vertex() {
	VERTEX.y += sin(TIME * 2.0 + VERTEX.z) * 0.5;
	f = VERTEX.x;
} 

void fragment() {
	
	// Called for every pixel the material is visible on.
}

void light() {
	float NdotL = max(0.0, dot(NORMAL, LIGHT));
	vec3 half_vec = normalize(VIEW + LIGHT);
	float phongExp = 128.0f;
	float specularAmount = pow(max(dot(NORMAL, half_vec), 0.0), phongExp);
	
	DIFFUSE_LIGHT += ALBEDO * NdotL;
	SPECULAR_LIGHT += specularAmount;
}
