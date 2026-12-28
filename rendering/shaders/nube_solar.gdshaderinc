// Campo de sombra compartido por los receptores del entorno rural.
#include "res://rendering/shaders/campo_nubes.gdshaderinc"

uniform vec3 nube_solar = vec3(0.0);
varying vec3 posicion_solar;

float transmision_solar(vec3 direccion) {
	if (nube_solar.z <= .001) return 1.0;
	vec2 uv = coordenada_nube(posicion_solar, direccion, nube_solar.xy);
	float cubierta = densidad_nube(texture(campo_nubes, uv).r);
	return 1.0 - cubierta * nube_solar.z;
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
