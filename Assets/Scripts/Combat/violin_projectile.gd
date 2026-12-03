
extends Area3D

@export var velocidade: float = 18.0
@export var alcance: float = 15.0

# Limite de giro em graus por segundo, configurado pela Resina no disparo.
@export var velocidade_perseguicao: float = 90.0
@export var distancia_busca_alvo: float = 30.0

# A Resina ativa a perseguição temporariamente; Finesse não a concede.
var habilidade_teleguiada_ativa: bool = false
var _tempo_perseguicao_restante: float = 0.0
var _atingiu: bool = false

var direcao: Vector3 = Vector3.ZERO
var dano: float = 0.0
var atacante: Node3D
var weapon_data: Dictionary = {}
var distancia_percorrida: float = 0.0
var alvo: Node3D = null

@onready var sprite_flecha: AnimatedSprite3D = $animacao


func configurar_resina(efeito: Dictionary) -> void:
	_tempo_perseguicao_restante = maxf(0.0, float(efeito.get("duracao", 0.0)))
	velocidade_perseguicao = maxf(0.0, float(efeito.get("curva_graus_por_segundo", 0.0)))
	habilidade_teleguiada_ativa = _tempo_perseguicao_restante > 0.0 and velocidade_perseguicao > 0.0
	alvo = null


func _physics_process(delta: float) -> void:
	if direcao.length_squared() < 0.001:
		return

	# O prazo começa no disparo, mesmo sem inimigos disponíveis.
	var perseguindo: bool = habilidade_teleguiada_ativa
	if perseguindo:
		_atualizar_alvo()
		_perseguir_alvo(minf(delta, _tempo_perseguicao_restante))
		_tempo_perseguicao_restante = maxf(0.0, _tempo_perseguicao_restante - delta)
		if _tempo_perseguicao_restante <= 0.0:
			habilidade_teleguiada_ativa = false
			alvo = null

	# Mantém o movimento e o alcance originais.
	var deslocamento: Vector3 = direcao.normalized() * velocidade * delta

	global_position += deslocamento
	distancia_percorrida += deslocamento.length()

	if perseguindo:
		orientar_sprite()

	if distancia_percorrida >= alcance:
		queue_free()


func _atualizar_alvo() -> void:
	# Reavalia o mais próximo em cada passo, inclusive se o anterior morreu.
	alvo = null

	var menor_distancia_quadrada: float = (
		distancia_busca_alvo * distancia_busca_alvo
	)

	# Procura o inimigo mais próximo dentro do alcance de busca.
	for inimigo in get_tree().get_nodes_in_group("inimigos"):
		if not is_instance_valid(inimigo) or not inimigo is Node3D:
			continue

		var inimigo_3d: Node3D = inimigo as Node3D

		if inimigo_3d == atacante:
			continue

		if not inimigo_3d.is_inside_tree() or inimigo_3d.is_queued_for_deletion() or inimigo_3d.get("morto") == true:
			continue
		var vida: Variant = inimigo_3d.get("vida")
		if (vida is float or vida is int) and float(vida) <= 0.0:
			continue

		var diferenca: Vector3 = inimigo_3d.global_position - global_position
		diferenca.y = 0.0
		var distancia_quadrada: float = diferenca.length_squared()

		if distancia_quadrada < menor_distancia_quadrada:
			menor_distancia_quadrada = distancia_quadrada
			alvo = inimigo_3d


func _perseguir_alvo(delta: float) -> void:
	if not is_instance_valid(alvo):
		return

	# Mantém o projétil no plano horizontal do jogo.
	var direcao_atual: Vector3 = direcao.normalized()
	direcao_atual.y = 0.0

	var destino: Vector3 = alvo.global_position - global_position
	destino.y = 0.0

	if destino.length_squared() < 0.001:
		return

	var direcao_destino: Vector3 = destino.normalized()

	# Limita o ângulo por tempo, sem virar instantaneamente nem perder velocidade.
	var angulo: float = atan2(direcao_atual.cross(direcao_destino).y, direcao_atual.dot(direcao_destino))
	var limite: float = deg_to_rad(velocidade_perseguicao) * maxf(0.0, delta)
	direcao = direcao_atual.rotated(Vector3.UP, clampf(angulo, -limite, limite)).normalized()


func orientar_sprite() -> void:
	var camera_atual = get_viewport().get_camera_3d()

	if camera_atual == null or direcao.length_squared() < 0.001:
		return

	var inicio = camera_atual.unproject_position(global_position)
	var fim = camera_atual.unproject_position(
		global_position + direcao
	)

	var direcao_tela = fim - inicio
	var angulo = atan2(-direcao_tela.y, direcao_tela.x)

	var rotacao = Basis(
		Vector3(0, 0, 1),
		angulo - PI / 2.0
	)

	var escala_visual: Vector3 = sprite_flecha.global_basis.get_scale()
	sprite_flecha.global_basis = (camera_atual.global_transform.basis * rotacao).scaled(escala_visual)

func _on_area_entered(area: Area3D) -> void:
	if _atingiu:
		return
	# Ignora todas as áreas que pertencem ao próprio player.
	if is_instance_valid(atacante):
		if area == atacante or atacante.is_ancestor_of(area):
			return

	if not area.is_in_group("hurtbox"):
		return

	if not area.has_meta("owner"):
		return
	var enemy: Node = area.get_meta("owner") as Node

	if not is_instance_valid(enemy):
		return

	# Impede que o projétil acerte o próprio atacante.
	if enemy == atacante:
		return

	# Ignora nós pertencentes ao player.
	if enemy is Node and is_instance_valid(atacante):
		if atacante.is_ancestor_of(enemy):
			return

	if enemy.has_method("receive_damage"):
		_atingiu = true
		enemy.receive_damage(dano, atacante, weapon_data)
		queue_free()

func _on_body_entered(body: Node3D) -> void:
	print("PROJÉTIL TOCOU CORPO: ", body.get_path())

	if body == atacante:
		print("É o próprio player; ignorando.")
		return

	print("PROJÉTIL DESTRUÍDO POR COLISÃO COM: ", body.name)
	queue_free()
