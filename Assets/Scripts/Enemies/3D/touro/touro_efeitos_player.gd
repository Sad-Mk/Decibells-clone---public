extends Node
## Controle temporario de arremesso. Criado pelo Touro no proprio jogador.
## Nao substitui nem altera o arquivo sonata3d-geral.gd.

var _player: CharacterBody3D
var _ativo: bool = false
var _processava_fisica: bool = true
var _podia_esquivar: bool = true
var _direcao: Vector3 = Vector3.ZERO
var _velocidade: float = 0.0
var _tempo_impulso: float = 0.0
var _tempo_stun: float = 0.0
var _velocidade_y: float = 0.0
var _aguardar_pouso: bool = false
var _limite_voo: float = 0.0
var _volumes: Array[Dictionary] = []
var _raio: float = 0.3
var _camadas_adicionadas: int = 0
var _origem: PhysicsBody3D
var _excecao_adicionada: bool = false


func _ready() -> void:
	_player = get_parent() as CharacterBody3D
	set_physics_process(false)


func aplicar(
	origem: PhysicsBody3D,
	direcao: Vector3,
	velocidade: float,
	duracao: float,
	atordoamento: float,
	impulso_vertical: float,
	volumes: Array[Dictionary],
	camadas_mundo: int
) -> void:
	if not is_instance_valid(_player) or _player.get("morto") == true:
		return
	if _player.get("_preso_pelo_carcereiro") == true:
		return
	if not _ativo:
		_processava_fisica = _player.is_physics_processing()
		_podia_esquivar = _player.get("pode_esquivar") == true
		_camadas_adicionadas = camadas_mundo & ~_player.collision_mask
		_player.collision_mask |= camadas_mundo
		_origem = origem
		_excecao_adicionada = (
			is_instance_valid(origem) and not _player.get_collision_exceptions().has(origem)
		)
		if _excecao_adicionada:
			_player.add_collision_exception_with(origem)
	_ativo = true
	_direcao = Vector3(direcao.x, 0.0, direcao.z).normalized()
	_velocidade = maxf(0.0, velocidade)
	_tempo_impulso = maxf(0.0, duracao)
	_tempo_stun = maxf(_tempo_stun, atordoamento)
	_velocidade_y = impulso_vertical
	_aguardar_pouso = impulso_vertical > 0.0
	_limite_voo = 5.0
	_volumes = volumes.duplicate()
	_raio = raio_horizontal(_player)
	_player.set_physics_process(false)
	_player.set("pode_esquivar", false)
	_player.velocity = Vector3.ZERO
	if _player.has_method("_animacao_movimento"):
		_player.call("_animacao_movimento", Vector3.ZERO)
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_player) or _player.get("morto") == true:
		_finalizar()
		return
	# O cooldown de esquiva e outros efeitos do player continuam correndo.
	if _player.get("pode_esquivar") == true:
		_podia_esquivar = true
		_player.set("pode_esquivar", false)
	if _player.has_method("_atualizar_efeitos_carcereiro"):
		_player.call("_atualizar_efeitos_carcereiro", delta)
	var em_impulso: bool = _tempo_impulso > 0.0
	if em_impulso:
		var passo: float = minf(delta, _tempo_impulso)
		var deslocamento: Vector3 = _direcao * _velocidade * passo
		var fracao: float = fracao_segura(_player.global_position, deslocamento, _volumes, _raio)
		var colisao: KinematicCollision3D = _player.move_and_collide(
			deslocamento * fracao, false, 0.001
		)
		_tempo_impulso = maxf(0.0, _tempo_impulso - delta)
		if colisao != null or fracao < 0.999:
			_tempo_impulso = 0.0
	_velocidade_y += _player.get_gravity().y * delta
	var vertical: KinematicCollision3D = _player.move_and_collide(
		Vector3.UP * _velocidade_y * delta, false, 0.001
	)
	if vertical != null:
		if vertical.get_normal().y > 0.5 and _velocidade_y <= 0.0:
			_aguardar_pouso = false
		_velocidade_y = 0.0
	_limite_voo -= delta
	if _limite_voo <= 0.0:
		_aguardar_pouso = false
	if not em_impulso and not _aguardar_pouso:
		_tempo_stun = maxf(0.0, _tempo_stun - delta)
	_player.velocity = Vector3(0.0, _velocidade_y, 0.0)
	if _tempo_impulso <= 0.0 and not _aguardar_pouso and _tempo_stun <= 0.0:
		_finalizar()


func _finalizar() -> void:
	set_physics_process(false)
	if not _ativo:
		return
	_ativo = false
	if not is_instance_valid(_player):
		return
	_player.collision_mask &= ~_camadas_adicionadas
	if _excecao_adicionada and is_instance_valid(_origem):
		_player.remove_collision_exception_with(_origem)
	_excecao_adicionada = false
	_origem = null
	if _player.get("morto") != true and _player.is_inside_tree():
		_player.set("pode_esquivar", _podia_esquivar)
		_player.set_physics_process(_processava_fisica)


func _exit_tree() -> void:
	_finalizar()


static func raio_horizontal(corpo: PhysicsBody3D) -> float:
	var raio: float = 0.25
	for dono in corpo.get_shape_owners():
		if corpo.is_shape_owner_disabled(dono):
			continue
		var t: Transform3D = corpo.global_transform * corpo.shape_owner_get_transform(dono)
		for indice in range(corpo.shape_owner_get_shape_count(dono)):
			var forma: Shape3D = corpo.shape_owner_get_shape(dono, indice)
			var tamanho: float = 0.0
			if forma is BoxShape3D:
				var metade: Vector3 = (forma as BoxShape3D).size * 0.5
				tamanho = Vector2(metade.x, metade.z).length()
			elif forma is CylinderShape3D or forma is CapsuleShape3D or forma is SphereShape3D:
				tamanho = float(forma.get("radius"))
			var escala: float = maxf(t.basis.x.length(), t.basis.z.length())
			var deslocamento: Vector3 = t.origin - corpo.global_position
			raio = maxf(raio, tamanho * escala + Vector2(deslocamento.x, deslocamento.z).length())
	return raio


static func volumes_da_area(area: Area3D) -> Array[Dictionary]:
	var resultado: Array[Dictionary] = []
	if not is_instance_valid(area):
		return resultado
	for dono in area.get_shape_owners():
		if area.is_shape_owner_disabled(dono):
			continue
		var t: Transform3D = area.global_transform * area.shape_owner_get_transform(dono)
		for indice in range(area.shape_owner_get_shape_count(dono)):
			var forma: Shape3D = area.shape_owner_get_shape(dono, indice)
			if (
				forma is BoxShape3D
				or forma is CylinderShape3D
				or forma is CapsuleShape3D
				or forma is SphereShape3D
			):
				resultado.append(
					{
						"forma": forma,
						"inversa": t.affine_inverse(),
						"escala": minf(t.basis.x.length(), t.basis.z.length())
					}
				)
	return resultado


static func ponto_dentro(posicao: Vector3, volumes: Array[Dictionary], margem: float = 0.0) -> bool:
	if volumes.is_empty():
		return true
	for volume in volumes:
		var local: Vector3 = (volume["inversa"] as Transform3D) * posicao
		var m: float = margem / maxf(0.001, float(volume["escala"]))
		var forma: Shape3D = volume["forma"] as Shape3D
		if forma is BoxShape3D:
			var metade: Vector3 = (forma as BoxShape3D).size * 0.5
			if absf(local.x) <= metade.x - m and absf(local.z) <= metade.z - m:
				return true
		else:
			var r: float = float(forma.get("radius")) - m
			if r >= 0.0 and Vector2(local.x, local.z).length_squared() <= r * r:
				return true
	return false


static func fracao_segura(
	posicao: Vector3, deslocamento: Vector3, volumes: Array[Dictionary], raio: float
) -> float:
	if volumes.is_empty() or deslocamento.length_squared() < 0.00000001:
		return 1.0
	if not ponto_dentro(posicao, volumes):
		return 0.0
	var margem: float = raio + 0.02
	if not ponto_dentro(posicao, volumes, margem):
		margem = 0.0
	# Varre tambem o trajeto para nao atravessar uma abertura entre volumes.
	var passos: int = maxi(1, int(ceil(deslocamento.length() / 0.1)))
	var segura: float = 0.0
	for passo in range(1, passos + 1):
		var tentativa: float = float(passo) / float(passos)
		if ponto_dentro(posicao + deslocamento * tentativa, volumes, margem):
			segura = tentativa
			continue
		var bloqueada: float = tentativa
		for iteracao in range(10):
			var meio: float = (segura + bloqueada) * 0.5
			if ponto_dentro(posicao + deslocamento * meio, volumes, margem):
				segura = meio
			else:
				bloqueada = meio
		return segura
	return 1.0
