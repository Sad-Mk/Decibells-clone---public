class_name ParcheAltaQualidade
extends Node3D
## Uma repetição por ataque. Cada onda possui colisão e animação independentes.

var _atacante: Node3D
var _onda: Area3D
var _visual: AnimatedSprite3D
var _arma: Dictionary
var _dano: float = 0.0
var _espera: float = 0.0
var _tempo_visual: float = 0.0
var _emitida: bool = false
var _quadros_fisicos: int = 0
var _responsavel: Node3D
var _consultar_formas: bool = false


static func agendar(atacante: Node3D, modelo: Area3D, visual: AnimatedSprite3D, arma: Dictionary, timing: Dictionary, dano_fixo: float = -1.0, responsavel: Node3D = null, consultar_formas: bool = false) -> ParcheAltaQualidade:
	if str(arma.get("tipo", "")) != "ritmo":
		return null
	if not is_instance_valid(atacante) or not is_instance_valid(modelo) or not is_instance_valid(visual):
		return null
	if not atacante.is_inside_tree() or atacante.is_queued_for_deletion() or atacante.get("morto") == true:
		return null
	var efeito: Dictionary = InventarioManager.obter_efeito_parche()
	if float(efeito["multiplicador_dano"]) <= 0.0:
		return null
	var repeticao: ParcheAltaQualidade = ParcheAltaQualidade.new()
	repeticao.name = "OndaParche"
	repeticao._atacante = atacante
	repeticao._responsavel = responsavel if is_instance_valid(responsavel) else atacante
	repeticao._consultar_formas = consultar_formas
	repeticao._arma = arma.duplicate(true)
	var dano_original: float = dano_fixo if dano_fixo >= 0.0 else CombatManager._calcular_dano(arma, timing)
	repeticao._dano = dano_original * float(efeito["multiplicador_dano"])
	repeticao._espera = float(efeito["intervalo"])
	repeticao._onda = modelo.duplicate(0) as Area3D
	repeticao._onda.transform = atacante.global_transform.affine_inverse() * modelo.global_transform
	# Escala colisão e sprite juntos; o centro e a primeira onda são preservados.
	# Em Espelhos, multiplica o alcance já reduzido do ataque espelhado.
	repeticao._onda.scale *= float(efeito["multiplicador_raio"])
	repeticao._onda.collision_layer = 0
	repeticao._onda.monitorable = false
	repeticao._onda.monitoring = true
	# Guarda o alcance deste ataque, mesmo se uma melhoria mudar depois.
	for no in repeticao._onda.find_children("*", "CollisionShape3D", true, false):
		var colisao: CollisionShape3D = no as CollisionShape3D
		if colisao.shape != null:
			colisao.shape = colisao.shape.duplicate()
	repeticao._visual = repeticao._onda.get_node(modelo.get_path_to(visual)) as AnimatedSprite3D
	repeticao._visual.stop()
	repeticao._visual.hide()
	repeticao._tempo_visual = repeticao._obter_duracao_visual()
	repeticao.add_child(repeticao._onda)
	atacante.add_child(repeticao)
	return repeticao


func _physics_process(_delta: float) -> void:
	_quadros_fisicos += 1
	if _quadros_fisicos >= 2:
		set_physics_process(false)


func _process(delta: float) -> void:
	if not is_instance_valid(_atacante) or _atacante.is_queued_for_deletion() or _atacante.get("morto") == true or not is_instance_valid(_responsavel) or _responsavel.get("morto") == true:
		queue_free()
		return
	if _emitida:
		_tempo_visual -= delta
		if _tempo_visual <= 0.0:
			queue_free()
		return
	_espera -= delta
	# Mesmo com intervalo zero, a física precisa registrar a nova área.
	if _espera > 0.0 or _quadros_fisicos < 2:
		return
	_emitida = true
	_visual.set_frame_and_progress(0, 0.0)
	_visual.show()
	_visual.play(&"atacando")
	CombatManager.aplicar_dano_area(_responsavel, _onda, _arma, _dano, _atacante, _consultar_formas)
	_onda.monitoring = false


func _obter_duracao_visual() -> float:
	var quadros: SpriteFrames = _visual.sprite_frames
	if quadros == null or not quadros.has_animation(&"atacando"):
		return 0.05
	var velocidade: float = quadros.get_animation_speed(&"atacando") * absf(_visual.speed_scale)
	if velocidade <= 0.0:
		return 0.05
	var duracao: float = 0.0
	for indice in range(quadros.get_frame_count(&"atacando")):
		duracao += quadros.get_frame_duration(&"atacando", indice) / velocidade
	return maxf(0.05, duracao)
