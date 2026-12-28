shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;
instance uniform float freno = 0.;
instance uniform float reversa = 0.;
instance uniform vec2 ruedas = vec2(0.);
instance uniform float ancho_eje = .85;
instance uniform float usar_tinte = 0.;
instance uniform vec3 tinte_chapa = vec3(1.);
instance uniform float desgaste = 0.;
instance uniform float acabado = .28;
instance uniform float polarizado = 0.;
instance uniform float matricula_seed = 0.;
uniform bool faros = true;
#define NUBE_ESPECULAR
#include "res://rendering/shaders/nube_solar.gdshaderinc"

varying vec3 pos_local;
varying vec3 nrm_mundo;

float hash_px(vec2 p) {
	vec3 h = fract(p.xyx * vec3(.1031, .1030, .0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

// Reflejo analítico económico coherente con la atmósfera de ambiente_rural.gd (sin ReflectionProbe).
vec3 reflejo_cielo_02c(vec3 dir_ref, float factor) {
	float up = clamp(dir_ref.y, -1., 1.);
	vec3 cielo_alto = vec3(.22, .30, .40);
	vec3 horizonte = vec3(.62, .59, .48);
	vec3 suelo = vec3(.16, .17, .13);
	vec3 env = up >= 0. ? mix(horizonte, cielo_alto, pow(up, .55)) : mix(horizonte * .58, suelo, pow(-up, .45));
	return env * factor;
}

void vertex() {
	if (UV.x >= 4.) {
		bool delantera = UV.x >= 6.;
		vec3 centro = vec3(0., UV.x - (delantera ? 6. : 4.), UV.y);
		vec3 desplazamiento = VERTEX - centro;
		float cr = cos(ruedas.x);
		float sr = sin(ruedas.x);
		mat2 rodar = mat2(vec2(cr, sr), vec2(-sr, cr));
		desplazamiento.yz = rodar * desplazamiento.yz;
		NORMAL.yz = rodar * NORMAL.yz;
		if (delantera) {
			float cd = cos(ruedas.y);
			float sd = sin(ruedas.y);
			mat2 orientar = mat2(vec2(cd, sd), vec2(-sd, cd));
			float pivote = sign(VERTEX.x) * ancho_eje;
			desplazamiento.xz = orientar * (desplazamiento.xz - vec2(pivote, 0.)) + vec2(pivote, 0.);
			NORMAL.xz = orientar * NORMAL.xz;
		}
		VERTEX = centro + desplazamiento;
	}
	pos_local = VERTEX;
	nrm_mundo = normalize(mat3(MODEL_MATRIX) * NORMAL);
	posicion_solar = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = c;
	METALLIC = 0.;
	ROUGHNESS = .62;
	float a = COLOR.a;
	vec3 v_mundo = normalize(mat3(INV_VIEW_MATRIX) * VIEW);
	vec3 n_m = normalize(nrm_mundo);
	float ndv = clamp(abs(dot(NORMAL, VIEW)), 0., 1.);
	float fresnel = pow(1. - ndv, 3.2);
	vec3 r_mundo = reflect(-v_mundo, n_m);

	if (a < .14) {
		// Luz trasera / freno (evita saturar rojo antes de frenar y conserva el salto rojo puro)
		ALBEDO = c * .52;
		ROUGHNESS = .48;
		EMISSION = vec3(.19 + freno * .81, .013 + freno * .042, .005);
	} else if (a < .24) {
		// Intermitentes, reflectores y balizas
		ALBEDO = c;
		ROUGHNESS = .30;
		EMISSION = c * (faros ? .48 : .18);
	} else if (a < .34) {
		// Faros delanteros
		ALBEDO = c;
		ROUGHNESS = .16;
		METALLIC = .18;
		EMISSION = faros ? vec3(.82, .75, .48) : vec3(0.);
	} else if (a < .44) {
		// Luz de reversa
		ALBEDO = c;
		ROUGHNESS = .26;
		EMISSION = vec3(.82, .85, .79) * reversa;
	} else if (a < .54) {
		// Cristal opaco estilizado (LOD1 y LOD2) con reflejo analítico 02C controlado (evita quemado GGX solar)
		vec3 base_v = mix(c * .52, vec3(.014, .020, .028), clamp(polarizado, 0., 1.) * .75);
		float f_ref = .05 + fresnel * .16;
		ALBEDO = base_v + reflejo_cielo_02c(r_mundo, f_ref);
		ROUGHNESS = .52;
		METALLIC = .04;
		SPECULAR = .16;
	} else if (a < .62) {
		// Cromados, aleación de llantas, escape metálico, discos de freno
		ALBEDO = c + reflejo_cielo_02c(r_mundo, .08 + fresnel * .18);
		METALLIC = .72;
		ROUGHNESS = .26;
	} else if (a < .68) {
		// Matrícula chilena procedural determinista (UV en [2..3, 0..1])
		vec2 uvp = clamp(vec2(UV.x - 2., UV.y), vec2(0.), vec2(1.));
		vec3 fondo = vec3(.80, .82, .80);
		vec3 tinta = vec3(.04, .045, .055);
		bool borde = uvp.x < .04 || uvp.x > .96 || uvp.y < .10 || uvp.y > .90;
		vec3 col_pl = borde ? vec3(.14, .16, .18) : fondo;
		// Franja superior azulada tenue y 6 bloques estilo glifo deterministas (XXXX·XX)
		if (!borde && uvp.y < .20) {
			col_pl = vec3(.12, .22, .38);
		} else if (!borde && uvp.y > .26 && uvp.y < .82 && uvp.x > .08 && uvp.x < .92) {
			float sx = (uvp.x - .08) / .84 * 7.;
			float slot = floor(sx);
			float fx = fract(sx);
			float fy = (uvp.y - .26) / .56;
			if (slot != 4. && fx > .16 && fx < .84) {
				vec2 cel = vec2(floor(fx * 3.), floor(fy * 4.));
				float bit = hash_px(vec2(slot * 7. + cel.x + matricula_seed * 13., cel.y + matricula_seed * 29.));
				if (bit > .36 || (cel.y == 0. || cel.y == 3.) && cel.x == 1. && bit > .15) {
					col_pl = tinta;
				}
			} else if (slot == 4. && fx > .35 && fx < .65 && fy > .38 && fy < .62) {
				col_pl = vec3(.08, .20, .38);
			}
		}
		ALBEDO = col_pl;
		ROUGHNESS = .54;
		METALLIC = .06;
	} else if (a < .90) {
		// Metal pintado: variable si usar_tinte > 0.5, o fija/institucional
		float sombra = mix(.78, 1.0, smoothstep(.71, .86, a));
		vec3 base = (usar_tinte > .5) ? (pow(tinte_chapa, vec3(2.2)) * sombra) : c;
		float d = clamp(desgaste, 0., 1.);
		// Suciedad localizada pixel-art (más fuerte bajo 0.56 m y levemente mayor atrás)
		vec2 q_pos = floor(pos_local.zy * 9.5) / 9.5;
		float grano = hash_px(q_pos + vec2(3.7, 9.1));
		float zona_baja = 1. - smoothstep(.18, .66, pos_local.y);
		float zona_tras = smoothstep(.6, 2.3, pos_local.z) * .35;
		float suciedad = clamp(d * (.32 + zona_baja * .72 + zona_tras) * (.65 + grano * .55), 0., .72);
		vec3 polvo = vec3(.19, .165, .125);
		// Envejecimiento / oxidación leve de color en vehículos muy desgastados
		float envej = d * .26;
		vec3 base_env = mix(base, vec3(dot(base, vec3(.333))) * .92, envej);
		float lustre = clamp(acabado, 0., 1.) * (1. - d * .65);
		ALBEDO = mix(base_env, polvo, suciedad) + reflejo_cielo_02c(r_mundo, fresnel * lustre * .22);
		ROUGHNESS = clamp(mix(.58 - lustre * .28, .90, max(d * .65, suciedad * .7)), .22, .94);
		METALLIC = mix(.10, .38, lustre) * (1. - suciedad * .8);
	} else if (a < .94) {
		// Plástico / moldura / interior
		float d = clamp(desgaste, 0., 1.);
		float zona_baja = 1. - smoothstep(.18, .50, pos_local.y);
		ALBEDO = mix(c, vec3(.14, .125, .105), d * zona_baja * .38);
		ROUGHNESS = .78;
		METALLIC = .04;
	} else {
		// Caucho / neumático
		float d = clamp(desgaste, 0., 1.);
		ALBEDO = mix(c, vec3(.13, .115, .095), d * .35);
		ROUGHNESS = .92;
		METALLIC = .02;
	}
}
