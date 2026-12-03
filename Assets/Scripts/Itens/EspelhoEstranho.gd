class_name EspelhoEstranho
extends CharacterBody3D
## Move no plano da sala e emite ataques próprios com autoria de Sonata.

const LIMITES_ITENS = preload("res://Assets/Scripts/Itens/LimitesItensSala.gd")

@export var altura_visual: float = 0.55
@export var amplitude_flutuacao: float = 0.04
@export var animacao: StringName = &"Espelho"

var morto: bool = false
var jogador: Node3D
var fator: float = 0.3
var velocidade: float = 2.0
var direcao: Vector3 = Vector3.ZERO
var limites: PackedVector2Array = PackedVector2Array()
var _tempo: float = 0.0
var _pulsos: Array[Dictionary] = []


func configurar(player: Node3D, poligono: PackedVector2Array, multiplicador: float, rapidez: float) -> bool:
	if not is_instance_valid(player) or poligono.size() < 3:
		return false
	jogador = player
	global_basis = Basis.IDENTITY
	limites = poligono
	fator = multiplicador
	velocidade = maxf(0.0, rapidez)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	var angulo: float = rng.randf_range(0.0, TAU)
	direcao = Vector3(cos(angulo), 0, sin(angulo))
	for grupo in ["Player3d", "Player", "inimigos", "espelhos_itens"]:
		for corpo in get_tree().get_nodes_in_group(grupo):
			_ignorar_corpo(corpo)
	var caixa: Rect2 = Rect2(limites[0], Vector2.ZERO)
	for p in limites:
		caixa = caixa.expand(p)
	var encontrou: bool = false
	for tentativa in range(101):
		var p: Vector3 = Vector3(rng.randf_range(caixa.position.x, caixa.end.x), player.global_position.y, rng.randf_range(caixa.position.y, caixa.end.y))
		if tentativa == 100:
			# O centro tambem precisa passar pelos mesmos testes.
			p = Vector3(caixa.get_center().x, player.global_position.y, caixa.get_center().y)
		if not _dentro(p) or not LIMITES_ITENS.posicao_inicial_permitida(get_parent() as Node3D, player, Vector2(p.x, p.z)):
			continue
		var teste: Transform3D = global_transform
		teste.origin = p
		if not test_move(teste, Vector3.ZERO, null, safe_margin, true):
			global_position = p
			encontrou = true
			break
	if not encontrou:
		return false
	get_tree().node_added.connect(_no_adicionado)
	var visual: AnimatedSprite3D = $Visual
	if visual.sprite_frames == null:
		var item: ItemLoja = InventarioManager.CATALOGO.obter_item(&"espelho_estranho")
		visual.sprite_frames = item.sprite_frames
	if visual.sprite_frames != null:
		var nome: StringName = animacao if visual.sprite_frames.has_animation(animacao) else visual.sprite_frames.get_animation_names()[0]
		visual.play(nome)
		var textura: Texture2D = visual.sprite_frames.get_frame_texture(nome, 0)
		if textura != null:
			visual.pixel_size = altura_visual / maxf(1.0, textura.get_height())
	return true


func _no_adicionado(no: Node) -> void:
	if no is PhysicsBody3D:
		_ignorar_corpo.call_deferred(no)


func _ignorar_corpo(no: Node) -> void:
	if is_instance_valid(no) and no != self and no is PhysicsBody3D:
		if no.is_in_group("inimigos") or no.is_in_group("Player3d") or no.is_in_group("Player") or no.is_in_group("espelhos_itens"):
			add_collision_exception_with(no)


func _dentro(p: Vector3) -> bool:
	var ponto: Vector2 = Vector2(p.x, p.z)
	if not Geometry2D.is_point_in_polygon(ponto, limites):
		return false
	for i in range(limites.size()):
		var perto: Vector2 = Geometry2D.get_closest_point_to_segment(ponto, limites[i], limites[(i + 1) % limites.size()])
		if ponto.distance_to(perto) < 0.18:
			return false
	return true


func _normal_limite(p: Vector3) -> Vector3:
	var ponto: Vector2 = Vector2(p.x, p.z)
	var menor: float = INF
	var normal: Vector3 = Vector3.RIGHT
	for i in range(limites.size()):
		var a: Vector2 = limites[i]
		var b: Vector2 = limites[(i + 1) % limites.size()]
		var distancia: float = ponto.distance_squared_to(Geometry2D.get_closest_point_to_segment(ponto, a, b))
		if a != b and distancia < menor:
			menor = distancia
			var aresta: Vector2 = b - a
			normal = Vector3(aresta.y, 0, -aresta.x).normalized()
	return normal


func _physics_process(delta: float) -> void:
	if not is_instance_valid(jogador) or jogador.get("morto") == true:
		morto = true
		queue_free()
		return
	var restante: float = velocidade * delta
	for passo in range(64):
		if restante <= 0.00001:
			break
		var tamanho: float = minf(restante, 0.15)
		var anterior: Vector3 = global_position
		var destino: Vector3 = anterior + direcao * tamanho
		if not _dentro(destino):
			direcao = direcao.bounce(_normal_limite(destino)).normalized()
		var colisao: KinematicCollision3D = move_and_collide(direcao * tamanho)
		if colisao != null:
			var normal: Vector3 = colisao.get_normal()
			normal.y = 0.0
			if normal.length_squared() > 0.001:
				direcao = direcao.bounce(normal.normalized()).normalized()
		if not _dentro(global_position):
			global_position = anterior
		restante -= tamanho


func _process(delta: float) -> void:
	_tempo += delta
	$Visual.position.y = 0.65 + sin(_tempo * 3.0) * amplitude_flutuacao
	for indice in range(_pulsos.size() - 1, -1, -1):
		_pulsos[indice]["tempo"] -= delta
		if float(_pulsos[indice]["tempo"]) <= 0.0:
			var no: Node = _pulsos[indice]["no"]
			if is_instance_valid(no):
				no.queue_free()
			_pulsos.remove_at(indice)


func repetir_ataque(instrumento: StringName, arma: Dictionary, timing: Dictionary) -> void:
	if morto or fator <= 0.0 or not is_instance_valid(jogador) or jogador.get("morto") == true:
		return
	var dano: float = CombatManager._calcular_dano(arma, timing) * fator
	if instrumento == &"violino":
		var projetil: Area3D = jogador.VIOLIN_PROJECTILE.instantiate()
		var mira: Vector3 = -jogador.weapon_point.global_basis.z
		mira.y = 0.0
		projetil.direcao = mira.normalized()
		projetil.velocidade = float(arma["projetil"]["velocidade"])
		projetil.alcance = (float(arma["projetil"]["alcance"]) + ProgressionManager.obter_bonus_categoria("finesse", "alcance")) * fator
		projetil.dano = dano
		projetil.atacante = jogador
		projetil.weapon_data = arma.duplicate(true)
		projetil.configurar_resina(InventarioManager.obter_efeito_resina())
		add_child(projetil)
		projetil.top_level = true
		projetil.scale *= fator
		projetil.global_position = global_position + Vector3(0, 0.6, 0) + mira.normalized() * 0.5 * fator
		projetil.orientar_sprite()
		return
	var modelo: Area3D = jogador.pandeiro_hitbox if instrumento == &"pandeiro" else jogador.hitbox
	var visual: AnimatedSprite3D = jogador.pandeiro_effect if instrumento == &"pandeiro" else jogador.animacao_atk
	var pulso: Node3D = Node3D.new()
	add_child(pulso)
	pulso.global_basis = (Basis(Vector3.UP, PI) * jogador.global_basis).scaled(Vector3.ONE * fator)
	var area: Area3D = modelo.duplicate(0) as Area3D
	area.transform = jogador.global_transform.affine_inverse() * modelo.global_transform
	area.collision_layer = 0
	area.monitorable = false
	pulso.add_child(area)
	var efeito: AnimatedSprite3D
	if modelo.is_ancestor_of(visual):
		efeito = area.get_node(modelo.get_path_to(visual)) as AnimatedSprite3D
	else:
		efeito = visual.duplicate(0) as AnimatedSprite3D
		efeito.transform = modelo.global_transform.affine_inverse() * visual.global_transform
		area.add_child(efeito)
	efeito.stop()
	efeito.set_frame_and_progress(0, 0.0)
	efeito.play(&"atacando")
	var quadros: SpriteFrames = efeito.sprite_frames
	var duracao: float = 0.0
	for i in range(quadros.get_frame_count(&"atacando")):
		duracao += quadros.get_frame_duration(&"atacando", i) / maxf(0.01, quadros.get_animation_speed(&"atacando") * absf(efeito.speed_scale))
	_pulsos.append({"no": pulso, "tempo": maxf(0.05, duracao)})
	CombatManager.aplicar_dano_area(jogador, area, arma, dano, self, true)
	if instrumento == &"pandeiro":
		ParcheAltaQualidade.agendar(self, area, efeito, arma, timing, dano, jogador, true)
