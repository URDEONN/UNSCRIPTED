// Campo de sombra compartido por los receptores del entorno rural.
uniform vec3 nube_solar = vec3(0.0);
varying vec3 posicion_solar;

float semilla_nube(vec2 celda) {
	vec3 h = fract(celda.xyx * vec3(.1031, .1030, .0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

float campo_nube(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(semilla_nube(i), semilla_nube(i + vec2(1.0, 0.0)), f.x),
		mix(semilla_nube(i + vec2(0.0, 1.0)), semilla_nube(i + 1.0), f.x), f.y);
}

float transmision_solar(vec3 direccion) {
	if (nube_solar.z <= .001) return 1.0;
	vec2 p = posicion_solar.xz + nube_solar.xy;
	// Proyectar los receptores a la misma capa conserva la continuidad en altura.
	p -= posicion_solar.y * direccion.xz / max(.27, direccion.y);
	p *= .012;
	float cobertura = campo_nube(p) * .77 + campo_nube(p * 2.07 + vec2(8.1, 2.7)) * .23;
	return 1.0 - smoothstep(.43, .69, cobertura) * nube_solar.z;
}

void light() {
	float intensidad_solar = 1.0;
	if (LIGHT_IS_DIRECTIONAL) {
		vec3 direccion_solar = mat3(INV_VIEW_MATRIX) * LIGHT;
		intensidad_solar = transmision_solar(direccion_solar);
	}
	vec3 energia = ATTENUATION * LIGHT_COLOR * intensidad_solar;
	if (LIGHT_IS_AREA) {
		DIFFUSE_LIGHT += LIGHT_AREA_DIFFUSE_MULTIPLIER * energia;
#ifdef NUBE_ESPECULAR
		SPECULAR_LIGHT += LIGHT_AREA_SPECULAR_MULTIPLIER * energia * SPECULAR_AMOUNT;
#endif
	} else {
		float foco = max(dot(NORMAL, LIGHT), 0.0);
		DIFFUSE_LIGHT += foco * energia / PI;
#ifdef NUBE_ESPECULAR
		if (foco > 0.0) {
			// Schlick-GGX para mantener el reflejo de materiales minerales y metálicos.
			vec3 medio = normalize(VIEW + LIGHT);
			float nv = max(dot(NORMAL, VIEW), .001);
			float nh = max(dot(NORMAL, medio), 0.0);
			float vh = clamp(dot(VIEW, medio), 0.0, 1.0);
			float a2 = max(pow(ROUGHNESS, 4.0), .000004);
			float d = nh * nh * (a2 - 1.0) + 1.0;
			float distribucion = a2 / (PI * d * d);
			float visibilidad = .5 / max(foco * sqrt(nv * nv * (1.0 - a2) + a2)
				+ nv * sqrt(foco * foco * (1.0 - a2) + a2), .001);
			vec3 f0 = mix(vec3(.04), ALBEDO, METALLIC);
			vec3 fresnel = mix(f0, vec3(1.0), pow(1.0 - vh, 5.0));
			SPECULAR_LIGHT += fresnel * (distribucion * visibilidad) * energia * foco * SPECULAR_AMOUNT;
		}
#endif
	}
}
