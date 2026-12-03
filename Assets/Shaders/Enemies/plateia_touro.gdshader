shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

// Atlas 4 x 4: linhas = inimigos, colunas = frente, direita, costas, esquerda.
// As imagens são assadas dos modelos reais, sem Skin ou AnimationPlayer em jogo.
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 cor_plateia : source_color = vec4(0.82, 0.79, 0.74, 1.0);
uniform float tempo_reacao = -1.0;
uniform float duracao_salto = 0.65;
uniform float atraso_maximo = 0.20;
uniform float altura_salto = 0.45;

varying float tom;

void vertex() {
	// Usa a direção original de cada assento para escolher a vista do inimigo
	// e alinha a placa à câmera, inclusive se a câmera mudar de rotação.
	vec2 frente = normalize(MODEL_MATRIX[2].xz);
	vec2 direcao_camera = INV_VIEW_MATRIX[2].xz;
	if (length(direcao_camera) < 0.001) {
		direcao_camera = vec2(0.0, 1.0);
	}
	direcao_camera = normalize(direcao_camera);
	vec2 direita = vec2(frente.y, -frente.x);
	float angulo = atan(dot(direcao_camera, direita), dot(direcao_camera, frente));
	float vista = floor(mod(angulo + PI * 0.25 + TAU, TAU) / (PI * 0.5));
	float especie = clamp(floor(INSTANCE_CUSTOM.x * 4.0), 0.0, 3.0);
	vec2 margem = vec2(0.5 / 128.0);
	UV = (vec2(vista, especie) + mix(margem, vec2(1.0) - margem, UV)) * 0.25;
	tom = mix(0.86, 1.05, INSTANCE_CUSTOM.z);

	vec4 centro = MODEL_MATRIX[3];
	// Um salto curto e ligeiramente fora de sincronia entre os espectadores.
	// O relógio vem da cena e congela na pausa; não usa TIME.
	if (tempo_reacao >= 0.0) {
		float atraso = INSTANCE_CUSTOM.y * atraso_maximo;
		float t = (tempo_reacao - atraso) / max(duracao_salto, 0.001);
		if (t > 0.0 && t < 1.0) {
			centro.y += sin(PI * t) * altura_salto * mix(0.65, 1.0, INSTANCE_CUSTOM.w);
		}
	}

	// Billboard em lote: preserva o tamanho da instância, sem nós por inimigo.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(normalize(INV_VIEW_MATRIX[0].xyz) * length(MODEL_MATRIX[0].xyz), 0.0),
		vec4(normalize(INV_VIEW_MATRIX[1].xyz) * length(MODEL_MATRIX[1].xyz), 0.0),
		vec4(normalize(INV_VIEW_MATRIX[2].xyz) * length(MODEL_MATRIX[2].xyz), 0.0),
		centro
	);
}

void fragment() {
	vec4 pixel = texture(atlas, UV);
	// Recorte opaco com profundidade. Não usa ALPHA, nem o pipeline de
	// transparência/sort por espectador.
	if (pixel.a < 0.40) {
		discard;
	}
	ALBEDO = pixel.rgb * cor_plateia.rgb * tom;
}
