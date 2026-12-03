extends Node3D
## Rajada em cone, sem corpos solidos. Varre todo o percurso de cada rocha.

signal passou(ponto: Vector3, indice: int)
signal colidiu(ponto: Vector3, indice: int)

const EFEITOS = preload("res://Assets/Scripts/Enemies/3D/touro/touro_efeitos_player.gd")
static var _malha: ArrayMesh

var terminou: bool = false
var _chefe: WeakRef
var _pedras: Array[Dictionary] = []
var _volumes: Array[Dictionary] = []
var _combate: Array[Dictionary] = []
var _base: Vector3
var _origem: Vector3
var _velocidade: float = 14.0
var _alcance: float = 18.0
var _raio: float = 0.18
var _dano: float = 15
var _camadas: int = 3
var _verificou_origem: bool = false
var _excluir: Array[RID] = []
var _sonda: PhysicsShapeQueryParameters3D


func iniciar(chefe: CharacterBody3D, dados: Dictionary) -> void:
	_chefe = weakref(chefe)
	_base = dados["base"]
	_origem = dados["origem"]
	_velocidade = float(dados["velocidade"])
	_alcance = float(dados["alcance"])
	_raio = float(dados["raio"])
	_dano = float(dados["dano"])
	_camadas = int(dados["camadas"])
	_volumes = dados["volumes"]
	_combate = dados["combate"]
	top_level = true
	global_transform = Transform3D.IDENTITY
	add_to_group("rochas_touro")
	_coletar_corpos(chefe)
	if is_instance_valid(chefe.player):
		_excluir.append(chefe.player.get_rid())
	_sonda = PhysicsShapeQueryParameters3D.new()
	_sonda.shape = SphereShape3D.new()
	_sonda.collision_mask = _camadas
	_sonda.exclude = _excluir
	_sonda.margin = 0.001
	if _malha == null:
		_malha = _criar_malha()
	var quantidade: int = int(dados["quantidade"])
	var abertura: float = float(dados["abertura"])
	var direcao: Vector3 = dados["direcao"]
	for indice in range(quantidade):
		var angulo: float = (
			0.0
			if quantidade == 1
			else lerpf(-abertura * 0.5, abertura * 0.5, float(indice) / (quantidade - 1))
		)
		var frente: Vector3 = direcao.rotated(Vector3.UP, angulo).normalized()
		var raio: float = _raio * randf_range(0.85, 1.0)
		var visual: MeshInstance3D = MeshInstance3D.new()
		visual.name = "Rocha%d" % (indice + 1)
		visual.mesh = _malha
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.albedo_color = Color(0.30, 0.25, 0.19) * randf_range(0.85, 1.15)
		material.roughness = 0.95
		visual.material_override = material
		add_child(visual)
		visual.position = _origem
		visual.scale = Vector3(1.0, 0.8, 0.95) * raio
		visual.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		_pedras.append(
			{
				"visual": visual,
				"indice": indice,
				"passagem_emitida": false,
				"posicao": _origem,
				"direcao": frente,
				"raio": raio,
				"percorreu": 0.0,
				"ativa": true,
				"giro": Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
			}
		)


func avancar(delta: float) -> void:
	if terminou:
		return
	var chefe: Node = _chefe.get_ref() if _chefe != null else null
	if not is_instance_valid(chefe) or not chefe.is_inside_tree() or chefe.get("morto") == true:
		encerrar()
		return
	var alvo: CharacterBody3D = chefe.get("player") as CharacterBody3D
	if (
		not is_instance_valid(alvo)
		or not alvo.is_inside_tree()
		or alvo.get("morto") == true
		or get_world_3d() == null
	):
		encerrar()
		return
	var espaco: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if not _verificou_origem:
		_verificou_origem = true
		var fracao_origem: float = _fracao_mundo(espaco, _base, _origem - _base, _raio)
		if fracao_origem < 0.999:
			colidiu.emit(_base.lerp(_origem, fracao_origem), 0)
			encerrar()
			return
	var ativas: int = 0
	for pedra in _pedras:
		if not pedra["ativa"]:
			continue
		var inicio: Vector3 = pedra["posicao"]
		var raio: float = float(pedra["raio"])
		var distancia: float = minf(
			maxf(0.0, delta) * _velocidade, _alcance - float(pedra["percorreu"])
		)
		var movimento: Vector3 = (pedra["direcao"] as Vector3) * distancia
		var fracao_mundo: float = _fracao_mundo(espaco, inicio, movimento, raio)
		var fracao: float = minf(
			fracao_mundo,
			EFEITOS.fracao_segura(inicio, movimento, _volumes, raio)
		)
		fracao = minf(fracao, EFEITOS.fracao_segura(inicio, movimento, _combate, raio))
		var fim: Vector3 = inicio + movimento * fracao
		if not pedra["passagem_emitida"]:
			var trajeto: Vector3 = fim - inicio
			var t: float = 0.0
			if trajeto.length_squared() > 0.00000001:
				t = clampf((alvo.global_position - inicio).dot(trajeto) / trajeto.length_squared(), 0.0, 1.0)
			var perto: Vector3 = inicio + trajeto * t
			if perto.distance_to(alvo.global_position + Vector3.UP * 0.4) <= 2.5:
				pedra["passagem_emitida"] = true
				passou.emit(perto, int(pedra["indice"]))
		var contato: bool = _contato_player(chefe, espaco, inicio, fim, raio)
		pedra["posicao"] = fim
		pedra["percorreu"] = float(pedra["percorreu"]) + distancia * fracao
		var visual: MeshInstance3D = pedra["visual"]
		visual.position = fim
		visual.rotation += (pedra["giro"] as Vector3) * delta
		if contato or (fracao_mundo < 0.999 and fracao_mundo <= fracao + 0.00001):
			colidiu.emit(fim, int(pedra["indice"]))
		if contato:
			chefe.call("_receber_dano_rochas", _dano)
		if (
			not is_inside_tree()
			or not chefe.is_inside_tree()
			or not is_instance_valid(alvo)
			or not alvo.is_inside_tree()
			or alvo.get("morto") == true
		):
			encerrar()
			return
		if contato or fracao < 0.999 or float(pedra["percorreu"]) >= _alcance - 0.001:
			pedra["ativa"] = false
			visual.visible = false
		else:
			ativas += 1
	if ativas == 0:
		encerrar()


func _fracao_mundo(
	espaco: PhysicsDirectSpaceState3D, inicio: Vector3, movimento: Vector3, raio: float
) -> float:
	(_sonda.shape as SphereShape3D).radius = raio
	_sonda.transform = Transform3D(Basis.IDENTITY, inicio)
	_sonda.motion = Vector3.ZERO
	if not espaco.intersect_shape(_sonda, 1).is_empty():
		return 0.0
	if movimento.length_squared() < 0.00000001:
		return 1.0
	_sonda.motion = movimento
	var percurso: PackedFloat32Array = espaco.cast_motion(_sonda)
	return percurso[0] if not percurso.is_empty() else 0.0


func _contato_player(
	chefe: Node, espaco: PhysicsDirectSpaceState3D, inicio: Vector3, fim: Vector3, raio: float
) -> bool:
	var deslocamento: Vector3 = fim - inicio
	var capsula: CapsuleShape3D = CapsuleShape3D.new()
	capsula.radius = raio
	capsula.height = deslocamento.length() + raio * 2.0
	var base: Basis = Basis.IDENTITY
	if deslocamento.length_squared() > 0.00000001:
		base = Basis(Quaternion(Vector3.UP, deslocamento.normalized()))
	var consulta: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	consulta.shape = capsula
	consulta.transform = Transform3D(base, (inicio + fim) * 0.5)
	consulta.collision_mask = 4294967295
	consulta.collide_with_areas = true
	# O alvo nao e excluido desta consulta, ao contrario da varredura do mundo.
	var excluir: Array[RID] = _excluir.duplicate()
	var alvo: CharacterBody3D = chefe.get("player") as CharacterBody3D
	excluir.erase(alvo.get_rid())
	consulta.exclude = excluir
	for contato in espaco.intersect_shape(consulta, 128):
		if chefe.call("_contato_pertence_ao_player", contato.get("collider") as Node):
			return true
	return false


func _coletar_corpos(no: Node) -> void:
	if no is PhysicsBody3D:
		_excluir.append(no.get_rid())
	for filho in no.get_children():
		_coletar_corpos(filho)


func encerrar() -> void:
	terminou = true
	visible = false
	for pedra in _pedras:
		pedra["ativa"] = false


static func _criar_malha() -> ArrayMesh:
	var t: float = (1.0 + sqrt(5.0)) * 0.5
	var pontos: Array[Vector3] = [
		Vector3(-1, t, 0),
		Vector3(1, t, 0),
		Vector3(-1, -t, 0),
		Vector3(1, -t, 0),
		Vector3(0, -1, t),
		Vector3(0, 1, t),
		Vector3(0, -1, -t),
		Vector3(0, 1, -t),
		Vector3(t, 0, -1),
		Vector3(t, 0, 1),
		Vector3(-t, 0, -1),
		Vector3(-t, 0, 1)
	]
	for i in range(pontos.size()):
		pontos[i] = pontos[i].normalized() * (0.80 + 0.20 * float((i * 7) % 11) / 10.0)
	var faces: Array = [
		[0, 11, 5],
		[0, 5, 1],
		[0, 1, 7],
		[0, 7, 10],
		[0, 10, 11],
		[1, 5, 9],
		[5, 11, 4],
		[11, 10, 2],
		[10, 7, 6],
		[7, 1, 8],
		[3, 9, 4],
		[3, 4, 2],
		[3, 2, 6],
		[3, 6, 8],
		[3, 8, 9],
		[4, 9, 5],
		[2, 4, 11],
		[6, 2, 10],
		[8, 6, 7],
		[9, 8, 1]
	]
	var superficie: SurfaceTool = SurfaceTool.new()
	superficie.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face in faces:
		var a: Vector3 = pontos[face[0]]
		var b: Vector3 = pontos[face[1]]
		var c: Vector3 = pontos[face[2]]
		var normal: Vector3 = (b - a).cross(c - a).normalized()
		for vertice in [a, c, b]:
			superficie.set_normal(normal)
			superficie.add_vertex(vertice)
	return superficie.commit()
