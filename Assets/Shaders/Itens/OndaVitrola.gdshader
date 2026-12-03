shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

uniform sampler2D tela : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D profundidade : hint_depth_texture, repeat_disable, filter_nearest;
uniform float raio = 1.0;
uniform float espessura = 0.12;
uniform float tempo_onda = 0.0;
uniform float distorcao = 0.07;
uniform float opacidade = 1.0;
uniform vec4 cor : source_color = vec4(0.4, 0.8, 1.0, 0.6);
uniform vec3 origem = vec3(0.0);
uniform vec2 limites_sala[64];
uniform int quantidade_limites = 0;
varying vec3 posicao_mundo;

void vertex() {
	posicao_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

bool dentro_da_sala(vec2 ponto) {
	if (quantidade_limites < 3) { return true; }
	bool dentro = false;
	int anterior = quantidade_limites - 1;
	for (int i = 0; i < 64; i++) {
		if (i >= quantidade_limites) { break; }
		vec2 a = limites_sala[i];
		vec2 b = limites_sala[anterior];
		if ((a.y > ponto.y) != (b.y > ponto.y)) {
			float x = (b.x - a.x) * (ponto.y - a.y) / (b.y - a.y) + a.x;
			if (ponto.x < x) { dentro = !dentro; }
		}
		anterior = i;
	}
	return dentro;
}

vec3 posicao_da_amostra(vec2 uv, mat4 inversa_vp) {
	float d = textureLod(profundidade, uv, 0.0).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		vec3 ndc = vec3(uv, d) * 2.0 - 1.0;
	#else
		vec3 ndc = vec3(uv * 2.0 - 1.0, d);
	#endif
	vec4 mundo = inversa_vp * vec4(ndc, 1.0);
	return mundo.xyz / mundo.w;
}

void fragment() {
	vec2 p = posicao_mundo.xz - origem.xz;
	if (!dentro_da_sala(posicao_mundo.xz)) { discard; }
	float desvio = length(p) - raio;
	float distancia_borda = abs(desvio);
	float borda = 1.0 - smoothstep(espessura * 0.3, espessura * 0.5, distancia_borda);
	if (borda < 0.01) { discard; }
	float faixa = clamp(desvio / max(espessura * 0.5, 0.001), -1.0, 1.0);
	float ondulacao = 0.88 + 0.12 * sin(atan(p.y, p.x) * 14.0 + tempo_onda * 7.0);
	vec2 radial = p / max(length(p), 0.001);
	vec3 deslocamento = vec3(radial.x, 0.0, radial.y)
		* sin(faixa * 3.14159265) * borda * distorcao * ondulacao;
	vec4 original = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
	vec3 desvio_vista = (VIEW_MATRIX * vec4(deslocamento, 0.0)).xyz;
	vec4 desviada = PROJECTION_MATRIX * vec4(VERTEX + desvio_vista, 1.0);
	vec2 offset_uv = (desviada.xy / desviada.w - original.xy / original.w) * 0.5;
	vec2 margem = vec2(1.5) / VIEWPORT_SIZE;
	vec2 uv = clamp(SCREEN_UV + offset_uv, margem, vec2(1.0) - margem);
	vec3 amostra = posicao_da_amostra(uv, INV_VIEW_MATRIX * INV_PROJECTION_MATRIX);
	if (abs(amostra.y - origem.y) > 0.15) { uv = SCREEN_UV; }
	vec3 imagem = textureLod(tela, uv, 0.0).rgb;
	float filete = 1.0 - smoothstep(espessura * 0.035, espessura * 0.18, distancia_borda);
	ALBEDO = mix(imagem, cor.rgb, filete * 0.65);
	ALPHA = borda * cor.a * opacidade;
}
