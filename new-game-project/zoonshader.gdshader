shader_type spatial;

varying float f;
uniform vec3 albedo : source_color = vec3(1.0,1.0,1.0);

void vertex() {
	VERTEX.y += sin(TIME * 2.0 + VERTEX.x) * 0.5;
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
	
	float toon_diffuse = 1.0;
	if (NdotL > .9) {
		toon_diffuse = .75;
	}
	else if (NdotL > .6) {
		toon_diffuse = .5;
	}
	else if (NdotL > .2) {
		toon_diffuse = .25;
	}
	else {
		toon_diffuse = 0.0;
	}

	float linemult = 1.0;
	if (abs(dot(VIEW, NORMAL)) < 0.2) { 
		linemult = 0.0;
	}

	DIFFUSE_LIGHT += NdotL * albedo * toon_diffuse * linemult;
	SPECULAR_LIGHT += specularAmount;
}
