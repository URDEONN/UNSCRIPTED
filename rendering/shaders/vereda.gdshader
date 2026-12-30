shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

instance uniform int modo_preview = 0;
instance uniform vec4 region_preview = vec4(0.0);

varying vec3 mundo_v;
varying float mat_id_v;

float hash21(vec2 p) {
	vec3 a = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

float juntas(vec2 metros, float paso, float ancho, float pixel) {
	vec2 distancia=abs(fract(metros/paso+.5)-.5)*paso;
	return 1.-smoothstep(ancho,max(ancho+.004,ancho+pixel*.45),min(distancia.x,distancia.y));
}

void vertex() {
	mundo_v = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	mat_id_v = COLOR.a;
}

void fragment() {
	// Coordenadas de mundo XZ consistentes en ambos lados de la calle (sin oscurecimiento por local.y).
	vec2 xz = mundo_v.xz;
	if (modo_preview != 0) {
		bool dentro = all(greaterThanEqual(xz, region_preview.xy)) && all(lessThan(xz, region_preview.zw));
		if ((modo_preview == 1 && dentro) || (modo_preview == 2 && !dentro)) discard;
	}
	vec2 losa = UV.x >= 0.0 ? UV : xz;
	vec2 p = floor(xz * 5.0) / 5.0;
	float grano = hash21(floor(xz * 10.0));
	float mancha = ruido(p * 1.15) - 0.5;
	float pixel = length(fwidth(xz));
	float escala = 1.0 - smoothstep(0.10, 0.42, pixel);
	grano = mix(.5,grano,escala);
	int mid = int(round(mat_id_v * 10.0));
	vec3 col = COLOR.rgb;
	ROUGHNESS = 0.92;
	EMISSION = vec3(0.0);

	if (mid == 1) {
		// Hormigón urbano con juntas cada 1.5 m.
		float junta = juntas(losa,1.5,.014,pixel)*escala;
		float tono = (hash21(floor(losa / 1.5)) - 0.5) * 0.095;
		col *= (0.94 + 0.075 * grano + 0.07 * mancha + tono - 0.15 * junta);
	} else if (mid == 2) {
		// Adoquín gris/cálido en traba.
		vec2 q = losa * vec2(2.6, 3.4);
		q.x += 0.5 * mod(floor(q.y), 2.0);
		float junta = (1.0 - step(0.09, min(fract(q.x), fract(q.y)))) * escala;
		float var_b = hash21(floor(q));
		col = mix(vec3(0.47, 0.44, 0.39), vec3(0.56, 0.52, 0.46), var_b);
		col *= (0.95 + 0.07 * grano - 0.22 * junta);
	} else if (mid == 3) {
		// Baldosa chilena de acera (cuadros 0.45 m con relieve sutil).
		vec2 b = fract(losa / 0.45);
		float junta = step(0.91, max(b.x, b.y)) * escala;
		float damero = mod(floor(losa.x / 0.45) + floor(losa.y / 0.45), 2.0);
		col = mix(vec3(0.68, 0.65, 0.58), vec3(0.61, 0.58, 0.52), damero * 0.45);
		col *= (0.96 + 0.06 * grano + 0.04 * mancha - 0.14 * junta);
	} else if (mid == 4) {
		// Tierra compactada / maicillo.
		float grava = ruido(p * 2.8) + 0.35 * grano;
		col = vec3(0.58, 0.51, 0.38) * (0.90 + 0.14 * grava + 0.05 * mancha);
	} else if (mid == 5) {
		// Solera y faldón exterior.
		float cara = abs((INV_VIEW_MATRIX * vec4(normalize(NORMAL),0.)).y);
		float filo = smoothstep(.20,.8,cara);
		col *= (.85 + .18 * filo + .05 * grano + .055 * mancha);
	} else if (mid == 6) {
		// Rampa / rebaje vehicular accesible (tono cemento suave sin amarillo chillón).
		float junta = juntas(losa,1.2,.012,pixel)*escala;
		col *= (0.96 + 0.06 * grano - 0.09 * junta);
	} else if (mid == 7) {
		// Franja verde lateral.
		col = mix(vec3(0.38, 0.45, 0.25), vec3(0.45, 0.51, 0.29), clamp(mancha + 0.5, 0.0, 1.0));
		col *= (0.95 + 0.08 * grano);
	} else if (mid == 8) {
		col *= (.97 + .06 * grano + .06 * mancha);
	}

	ALBEDO = pow(clamp(col, vec3(0.01), vec3(1.0)), vec3(2.2));
}
