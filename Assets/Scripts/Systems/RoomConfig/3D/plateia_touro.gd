@tool
extends MultiMeshInstance3D
## Plateia puramente visual: um MultiMesh de placas com imagens dos inimigos.
## Não instancia cenas de inimigos, esqueletos, navegação ou colisões.

const SHADER = preload("res://Assets/Shaders/Enemies/plateia_touro.gdshader")
# Mesmas medidas do enquadramento ortográfico usado para assar o atlas.
const TAMANHO_PLACA: float = 2.4
const ALTURA_CENTRO: float = 0.85

@export_group("Distribuição")
## Posições dos assentos nas fileiras do modelo Sala Chefe, relativas à arena.
@export var posicoes_espectadores: PackedVector3Array = PackedVector3Array():
	set(valor):
		posicoes_espectadores = valor
		_agendar_reconstrucao()
## Zero oculta a plateia. A quantidade máxima real é a de posições disponíveis.
@export_range(0, 300, 1) var quantidade: int = 190:
	set(valor):
		quantidade = maxi(0, valor)
		_agendar_reconstrucao()
@export var semente: int = 1737:
	set(valor):
		semente = valor
		_agendar_reconstrucao()

@export_group("Visual")
@export var atlas: Texture2D:
	set(valor):
		atlas = valor
		_agendar_reconstrucao()
@export_range(0.30, 1.50, 0.05) var escala_espectadores: float = 0.90:
	set(valor):
		escala_espectadores = maxf(0.01, valor)
		_agendar_reconstrucao()
@export var cor_plateia: Color = Color(0.82, 0.79, 0.74, 1.0):
	set(valor):
		cor_plateia = valor
		_agendar_reconstrucao()

@export_group("Aplausos")
@export var reagir_aplausos: bool = true
@export_range(0.0, 10.0, 0.1) var altura_salto: float = 0.45:
	set(valor):
		altura_salto = maxf(0.0, valor)
		_agendar_reconstrucao()
@export_range(0.15, 2.0, 0.05) var duracao_salto: float = 0.65:
	set(valor):
		duracao_salto = maxf(0.001, valor)
		_agendar_reconstrucao()
@export_range(0.0, 1.0, 0.05) var atraso_maximo: float = 0.20:
	set(valor):
		atraso_maximo = maxf(0.0, valor)
		_agendar_reconstrucao()

var _material: ShaderMaterial
var _tempo_reacao: float = -1.0
var _reconstrucao_pendente: bool = false


func _validate_property(propriedade: Dictionary) -> void:
	# Os buffers da prévia são derivados das posições e do atlas. Não os
	# duplica na cena ao salvar no editor.
	if propriedade["name"] in ["multimesh", "material_override"]:
		propriedade["usage"] = int(propriedade["usage"]) & ~PROPERTY_USAGE_STORAGE


func _ready() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	set_process(false)
	_reconstruir()
	if Engine.is_editor_hint():
		return
	process_mode = Node.PROCESS_MODE_PAUSABLE

	# O AudioManager confirma a reprodução das palmas e já controla o seu
	# intervalo, então não é preciso duplicar o cooldown na plateia.
	var audio: Node = get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_signal(&"aplausos_touro_iniciados"):
		if not audio.is_connected(&"aplausos_touro_iniciados", _on_aplausos_touro):
			audio.connect(&"aplausos_touro_iniciados", _on_aplausos_touro)


func _agendar_reconstrucao() -> void:
	if not is_node_ready() or not is_inside_tree() or _reconstrucao_pendente:
		return
	_reconstrucao_pendente = true
	_reconstruir.call_deferred()


func _reconstruir() -> void:
	_reconstrucao_pendente = false
	if not is_inside_tree():
		return
	_finalizar_reacao()
	var total: int = mini(quantidade, posicoes_espectadores.size())
	if total <= 0 or atlas == null:
		multimesh = null
		material_override = null
		_material = null
		return

	var dados: Dictionary = _gerar_instancias(total)
	var transformacoes: Array[Transform3D] = dados["transformacoes"]
	var personalizados: PackedColorArray = dados["personalizados"]
	var placa := QuadMesh.new()
	placa.size = Vector2(TAMANHO_PLACA, TAMANHO_PLACA)
	var lote := MultiMesh.new()
	lote.transform_format = MultiMesh.TRANSFORM_3D
	lote.use_custom_data = true
	lote.mesh = placa
	lote.instance_count = total
	for i in range(total):
		lote.set_instance_transform(i, transformacoes[i])
		lote.set_instance_custom_data(i, personalizados[i])
	lote.custom_aabb = dados["limites"]

	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter(&"atlas", atlas)
	_material.set_shader_parameter(&"cor_plateia", cor_plateia)
	_material.set_shader_parameter(&"altura_salto", altura_salto)
	_material.set_shader_parameter(&"duracao_salto", duracao_salto)
	_material.set_shader_parameter(&"atraso_maximo", atraso_maximo)
	_material.set_shader_parameter(&"tempo_reacao", -1.0)
	multimesh = lote
	material_override = _material


func _gerar_instancias(total: int) -> Dictionary:
	# Escolha determinística e local: nunca altera o RNG das salas ou do combate.
	var rng := RandomNumberGenerator.new()
	rng.seed = semente
	var indices: Array[int] = []
	for indice in range(posicoes_espectadores.size()):
		indices.append(indice)
	for i in range(indices.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var aux: int = indices[i]
		indices[i] = indices[j]
		indices[j] = aux

	var transformacoes: Array[Transform3D] = []
	var personalizados := PackedColorArray()
	var limites := AABB()
	for i in range(total):
		var posicao: Vector3 = posicoes_espectadores[indices[i]]
		var escala: float = escala_espectadores * rng.randf_range(0.85, 1.12)
		# O +Z de cada instância aponta para o centro da arena. O shader usa
		# essa direção para selecionar o ângulo da imagem.
		var frente := Vector3(-posicao.x, 0.0, -posicao.z)
		var angulo: float = atan2(frente.x, frente.z)
		var base := Basis(Vector3.UP, angulo).scaled(Vector3.ONE * escala)
		var centro := posicao + Vector3.UP * ALTURA_CENTRO * escala
		transformacoes.append(Transform3D(base, centro))
		var especie: int = rng.randi_range(0, 3)
		personalizados.append(Color(
			(float(especie) + 0.5) / 4.0,
			rng.randf(), rng.randf(), rng.randf()
		))
		# A placa gira no shader e pode saltar acima da arquibancada.
		var margem: float = TAMANHO_PLACA * escala * 0.71 + altura_salto + 0.1
		var caixa := AABB(centro - Vector3.ONE * margem, Vector3.ONE * margem * 2.0)
		limites = caixa if i == 0 else limites.merge(caixa)

	return {
		"transformacoes": transformacoes,
		"personalizados": personalizados,
		"limites": limites
	}


func _on_aplausos_touro(sala_id: int) -> void:
	var sala: Node = get_parent()
	if is_instance_valid(sala) and sala.get_instance_id() == sala_id:
		reagir()


func reagir() -> void:
	if Engine.is_editor_hint() or not is_inside_tree() or get_tree().paused:
		return
	if not reagir_aplausos or _material == null or altura_salto <= 0.0:
		return
	_tempo_reacao = 0.0
	_material.set_shader_parameter(&"tempo_reacao", _tempo_reacao)
	set_process(true)


func _process(delta: float) -> void:
	if get_tree().paused:
		return
	_tempo_reacao += maxf(0.0, delta)
	if (
		not reagir_aplausos or _material == null
		or _tempo_reacao >= duracao_salto + atraso_maximo
	):
		_finalizar_reacao()
		return
	# Um único parâmetro anima todas as instâncias na GPU.
	_material.set_shader_parameter(&"tempo_reacao", _tempo_reacao)


func _finalizar_reacao() -> void:
	_tempo_reacao = -1.0
	if _material != null:
		_material.set_shader_parameter(&"tempo_reacao", -1.0)
	set_process(false)
