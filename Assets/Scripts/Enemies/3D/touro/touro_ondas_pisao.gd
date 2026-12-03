extends Node3D
## Ondas visuais e teste de dano matematico. Nao cria corpos nem bloqueia o Sonata.
## O relogio e avancado pelo moveset, respeitando pausa e interrupcoes do Pisao.

# Um evento por nascimento, usando o mesmo relogio das ondas visuais.
signal onda_iniciada(indice: int, ponto: Vector3)

const EFEITOS = preload("res://Assets/Scripts/Enemies/3D/touro/touro_efeitos_player.gd")
const SEGMENTOS_ONDA: int = 128
const CODIGO_ONDA: String = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform float raio = 0.0;
uniform float espessura = 0.65;
uniform float aberturas = 3.0;
uniform float largura = 0.785398;
uniform float orientacao = 0.0;
uniform sampler2D tela : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D profundidade : hint_depth_texture, repeat_disable, filter_nearest;
uniform float forca_distorcao = 0.16;
uniform float intensidade_contorno = 0.22;
uniform vec3 cor_contorno : source_color = vec3(0.9, 0.97, 1.0);
uniform float tempo_onda = 0.0;
uniform vec3 origem = vec3(0.0);
uniform mat4 limite_inversa;
uniform vec3 limite = vec3(0.0);

varying vec2 ponto_onda;

void vertex() {
	// Expande apenas a faixa visivel do anel. Antes, cada onda desenhava
	// um quadrado do tamanho da arena e descartava quase todos os pixels.
	float margem = espessura * 0.5 + 0.06;
	float raio_visual = max(0.0, raio + mix(-margem, margem, UV.y));
	VERTEX.xz = normalize(VERTEX.xz) * raio_visual;
	ponto_onda = VERTEX.xz;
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
	vec2 p = ponto_onda;
	vec3 local = (limite_inversa * vec4(origem + vec3(p.x, 0.0, p.y), 1.0)).xyz;
	if (limite.z > 0.5 && limite.z < 1.5 &&
		(abs(local.x) > limite.x || abs(local.z) > limite.y)) { discard; }
	if (limite.z > 1.5 && length(local.xz) > limite.x) { discard; }
	float periodo = 6.28318530718 / aberturas;
	float angulo = atan(p.y, p.x) - orientacao;
	float distancia_gap = abs(mod(angulo + periodo * 0.5, periodo) - periodo * 0.5);
	if (distancia_gap < largura * 0.5) { discard; }
	float desvio = length(p) - raio;
	float distancia_borda = abs(desvio);
	float borda = 1.0 - smoothstep(espessura * 0.30, espessura * 0.5, distancia_borda);
	if (borda < 0.01) { discard; }
	// Duas deflexoes opostas comprimem e expandem a imagem como ar em movimento.
	float faixa = clamp(desvio / max(espessura * 0.5, 0.001), -1.0, 1.0);
	float ondulacao = 0.88 + 0.12 * sin(atan(p.y, p.x) * 14.0 + tempo_onda * 7.0);
	vec2 radial = p / max(length(p), 0.001);
	vec3 deslocamento = vec3(radial.x, 0.0, radial.y)
		* sin(faixa * 3.14159265) * borda * forca_distorcao * ondulacao;
	vec4 original = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
	vec3 desvio_vista = (VIEW_MATRIX * vec4(deslocamento, 0.0)).xyz;
	vec4 desviada = PROJECTION_MATRIX * vec4(VERTEX + desvio_vista, 1.0);
	vec2 offset_uv = (desviada.xy / desviada.w - original.xy / original.w) * 0.5;
	vec2 margem_tela = vec2(1.5) / VIEWPORT_SIZE;
	vec2 uv = clamp(SCREEN_UV + offset_uv, margem_tela, vec2(1.0) - margem_tela);
	// Evita puxar a silhueta de um personagem ou parede para dentro da onda.
	vec3 amostra = posicao_da_amostra(uv, INV_VIEW_MATRIX * INV_PROJECTION_MATRIX);
	if (abs(amostra.y - origem.y) > 0.12) { uv = SCREEN_UV; }
	vec3 imagem = textureLod(tela, uv, 0.0).rgb;
	float filete = 1.0 - smoothstep(espessura * 0.035, espessura * 0.18, distancia_borda);
	ALBEDO = mix(imagem, cor_contorno, filete * intensidade_contorno);
	ALPHA = borda;
}
"""

static var _shader: Shader
static var _malha_onda: ArrayMesh

var terminou: bool = false
var _chefe: WeakRef
var _tempo: float = 0.0
var _quantidade: int = 3
var _intervalo: float = 0.85
var _velocidade: float = 8.0
var _espessura: float = 0.65
var _alcance: float = 20.0
var _aberturas: int = 3
var _largura: float = PI / 4.0
var _alternancia: float = PI / 10.0
var _orientacao: float = 0.0
var _altura: float = 0.45
var _dano: float = 37.5
var _ponto: Vector3
var _posicao_anterior: Vector3
var _volumes: Array[Dictionary] = []
var _combate: Array[Dictionary] = []
var _ondas: Array[Dictionary] = []


func iniciar(chefe: CharacterBody3D, dados: Dictionary) -> void:
	_chefe = weakref(chefe)
	_ponto = dados["posicao"]
	_quantidade = int(dados["quantidade"])
	_intervalo = float(dados["intervalo"])
	_velocidade = float(dados["velocidade"])
	_espessura = float(dados["espessura"])
	_alcance = float(dados["alcance"])
	_aberturas = int(dados["aberturas"])
	_largura = clampf(float(dados["largura"]), 0.05, TAU / _aberturas * 0.8)
	_alternancia = float(dados["alternancia"])
	_altura = float(dados["altura"])
	_dano = float(dados["dano"])
	_volumes = dados["volumes"]
	_combate = dados["combate"]
	_orientacao = randf() * TAU
	_posicao_anterior = chefe.player.global_position
	top_level = true
	global_transform = Transform3D(Basis.IDENTITY, _ponto + Vector3.UP * 0.045)
	add_to_group("ondas_pisao_touro")
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CODIGO_ONDA
	if _malha_onda == null:
		_malha_onda = _criar_malha_onda()
	var extensao: float = _alcance + _espessura * 1.5 + 0.06
	# O shader expande a malha: a caixa deve abranger o maior raio
	# para que a camera nao descarte a onda antes da hora.
	var limites_visual := AABB(
		Vector3(-extensao, -0.05, -extensao), Vector3(extensao * 2.0, 0.1, extensao * 2.0)
	)
	for indice in range(_quantidade):
		var material: ShaderMaterial = ShaderMaterial.new()
		material.shader = _shader
		material.set_shader_parameter("espessura", _espessura)
		material.set_shader_parameter("aberturas", float(_aberturas))
		material.set_shader_parameter("largura", _largura)
		material.set_shader_parameter("orientacao", orientacao_onda(indice))
		material.set_shader_parameter("origem", _ponto)
		material.set_shader_parameter(
			"forca_distorcao", maxf(0.0, float(dados.get("distorcao", 0.16)))
		)
		material.set_shader_parameter(
			"intensidade_contorno", clampf(float(dados.get("contorno", 0.22)), 0.0, 1.0)
		)
		material.set_shader_parameter(
			"cor_contorno", dados.get("cor_contorno", Color(0.9, 0.97, 1.0))
		)
		# Desenha antes das transparencias comuns do Sonata e da arma.
		material.render_priority = -10
		# A BossRoom usa um unico Floor. O recorte visual acompanha esse piso.
		# Com volumes separados, a verificacao de dano continua usando a uniao.
		if _volumes.size() == 1:
			var forma: Shape3D = _volumes[0]["forma"] as Shape3D
			var limite: Vector3
			if forma is BoxShape3D:
				limite = Vector3(forma.size.x * 0.5, forma.size.z * 0.5, 1.0)
			else:
				limite = Vector3(float(forma.get("radius")), 0.0, 2.0)
			material.set_shader_parameter("limite_inversa", _volumes[0]["inversa"])
			material.set_shader_parameter("limite", limite)
		var visual: MeshInstance3D = MeshInstance3D.new()
		visual.name = "Onda%d" % (indice + 1)
		visual.mesh = _malha_onda
		visual.custom_aabb = limites_visual
		visual.material_override = material
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual.visible = indice == 0
		add_child(visual)
		_ondas.append({
			"visual": visual, "material": material, "acertou": false, "raio": 0.0,
			"iniciada": indice == 0
		})
	if not _ondas.is_empty():
		onda_iniciada.emit(1, _ponto)


static func _criar_malha_onda() -> ArrayMesh:
	# Dois vertices por segmento da circunferencia. UV.y identifica a
	# borda interna/externa; cada onda usa os mesmos vertices e indices.
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for segmento in range(SEGMENTOS_ONDA + 1):
		var fracao: float = float(segmento) / float(SEGMENTOS_ONDA)
		var angulo: float = fracao * TAU
		var direcao := Vector3(cos(angulo), 0.0, sin(angulo))
		vertices.append(direcao * 0.5)
		vertices.append(direcao)
		uvs.append(Vector2(fracao, 0.0))
		uvs.append(Vector2(fracao, 1.0))
		if segmento < SEGMENTOS_ONDA:
			var i: int = segmento * 2
			indices.append_array(PackedInt32Array([i, i + 1, i + 2, i + 1, i + 3, i + 2]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var malha := ArrayMesh.new()
	malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return malha


func orientacao_onda(indice: int) -> float:
	return _orientacao + (_alternancia if indice % 2 == 1 else 0.0)


func avancar(delta: float) -> void:
	if terminou:
		return
	var chefe: Node = _chefe.get_ref() if _chefe != null else null
	if not is_instance_valid(chefe) or not chefe.is_inside_tree() or chefe.get("morto") == true:
		encerrar()
		return
	var alvo: CharacterBody3D = chefe.get("player") as CharacterBody3D
	if not is_instance_valid(alvo) or not alvo.is_inside_tree() or alvo.get("morto") == true:
		encerrar()
		return
	var anterior: float = _tempo
	_tempo += maxf(0.0, delta)
	var perfil: Dictionary = _perfil_corpo(alvo)
	var atual: Vector3 = alvo.global_position
	var duracao_onda: float = (_alcance + _espessura) / _velocidade
	for indice in range(_ondas.size()):
		var onda: Dictionary = _ondas[indice]
		var nascimento: float = indice * _intervalo
		if not bool(onda["iniciada"]) and _tempo >= nascimento:
			onda["iniciada"] = true
			onda_iniciada.emit(indice + 1, _ponto)
		var inicio: float = maxf(anterior, nascimento)
		var fim: float = minf(_tempo, nascimento + duracao_onda)
		var visual: MeshInstance3D = onda["visual"]
		var ativa: bool = _tempo >= nascimento and _tempo <= nascimento + duracao_onda
		if visual.visible != ativa:
			visual.visible = ativa
		var raio: float = maxf(0.0, (_tempo - nascimento) * _velocidade)
		onda["raio"] = raio
		if ativa:
			(onda["material"] as ShaderMaterial).set_shader_parameter("raio", raio)
			# Usa o mesmo relogio do ataque: a ondulacao tambem congela na pausa.
			(onda["material"] as ShaderMaterial).set_shader_parameter(
				"tempo_onda", maxf(0.0, _tempo - nascimento)
			)
		if fim < inicio or onda["acertou"] or perfil.is_empty():
			continue
		# Varre tambem o movimento relativo; a borda nao pula o player entre ticks.
		var movimento: float = _posicao_anterior.distance_to(atual) + (fim - inicio) * _velocidade
		var passo: float = maxf(0.05, _espessura * 0.25 + float(perfil["raio"]) * 0.5)
		var passos: int = maxi(1, int(ceil(movimento / passo)))
		for amostra in range(passos + 1):
			var instante: float = lerpf(inicio, fim, float(amostra) / passos)
			var fracao: float = clampf((instante - anterior) / maxf(0.000001, delta), 0.0, 1.0)
			var posicao: Vector3 = _posicao_anterior.lerp(atual, fracao)
			if _toca_borda(posicao, perfil, (instante - nascimento) * _velocidade, indice):
				if chefe.call("_receber_dano_onda_pisao", _dano, indice + 1):
					onda["acertou"] = true
					break
		if not is_inside_tree() or not chefe.is_inside_tree() or alvo.get("morto") == true:
			encerrar()
			return
	_posicao_anterior = atual
	if _tempo >= (_quantidade - 1) * _intervalo + duracao_onda:
		encerrar()


func _toca_borda(posicao: Vector3, perfil: Dictionary, raio: float, indice: int) -> bool:
	var baixo: float = posicao.y + float(perfil["baixo"])
	var alto: float = posicao.y + float(perfil["alto"])
	if baixo > _ponto.y + _altura or alto < _ponto.y - 0.05:
		return false
	if not EFEITOS.ponto_dentro(posicao, _volumes) or not EFEITOS.ponto_dentro(posicao, _combate):
		return false
	var p: Vector2 = Vector2(posicao.x - _ponto.x, posicao.z - _ponto.z)
	var distancia: float = p.length()
	var corpo: float = float(perfil["raio"])
	if absf(distancia - raio) > _espessura * 0.5 + corpo:
		return false
	var periodo: float = TAU / _aberturas
	var angulo: float = wrapf(p.angle() - orientacao_onda(indice) + periodo * 0.5, 0.0, periodo)
	var distancia_gap: float = absf(angulo - periodo * 0.5)
	# O corpo inteiro precisa caber na abertura, nao apenas seu ponto central.
	var folga: float = asin(clampf(corpo / maxf(0.001, distancia), 0.0, 1.0))
	return distancia_gap + folga >= _largura * 0.5


func _perfil_corpo(corpo: PhysicsBody3D) -> Dictionary:
	var baixo: float = INF
	var alto: float = -INF
	var raio: float = 0.0
	for dono in corpo.get_shape_owners():
		if corpo.is_shape_owner_disabled(dono):
			continue
		var t: Transform3D = corpo.global_transform * corpo.shape_owner_get_transform(dono)
		for indice in range(corpo.shape_owner_get_shape_count(dono)):
			var forma: Shape3D = corpo.shape_owner_get_shape(dono, indice)
			var metade: Vector3
			if forma is BoxShape3D:
				metade = forma.size * 0.5
			elif forma is SphereShape3D:
				metade = Vector3.ONE * forma.radius
			elif forma is CylinderShape3D or forma is CapsuleShape3D:
				metade = Vector3(forma.radius, forma.height * 0.5, forma.radius)
			else:
				continue
			var caixa: AABB = t * AABB(-metade, metade * 2.0)
			baixo = minf(baixo, caixa.position.y - corpo.global_position.y)
			alto = maxf(alto, caixa.end.y - corpo.global_position.y)
			var horizontal: float = (
				Vector2(metade.x, metade.z).length() if forma is BoxShape3D else metade.x
			)
			var deslocamento: Vector3 = t.origin - corpo.global_position
			raio = maxf(
				raio,
				(
					horizontal * maxf(t.basis.x.length(), t.basis.z.length())
					+ Vector2(deslocamento.x, deslocamento.z).length()
				)
			)
	return {} if baixo == INF else {"baixo": baixo, "alto": alto, "raio": raio}


func encerrar() -> void:
	terminou = true
	visible = false
