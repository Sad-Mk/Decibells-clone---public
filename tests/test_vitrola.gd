extends Node
## Executar: godot --headless --path . res://tests/test_vitrola.tscn

class InimigoTeste extends CharacterBody3D:
	var vida: float = 1000.0
	var morto: bool = false
	var player: CharacterBody3D
	var atacando: bool = false
	var pode_atacar: bool = true
	var speed: float = 2.0
	var acertos: int = 0
	func receive_damage(dano: float, origem = null, _arma = null) -> void:
		vida -= dano
		acertos += 1
		VitrolaSala.ao_receber_dano(self, origem)
	func atacar() -> void:
		VitrolaSala.aplicar_golpe(player, self, 10.0)

const CONTROLADORES: Array[String] = ["carcere/carcere3d-geral.gd", "fantasma/fantasma3d-geral.gd", "toureiro/esqueleto_toureiro3D-geral.gd", "mosqueteiro/esqueleto_mosqueteiro3D-geral.gd"]

var _total: int = 0
var _falhas: int = 0
var _slot: int = 990000 + OS.get_process_id()
var _jogo: Node3D
var _player: CharacterBody3D
var _sala: Room
var _id: int = 0
var _alvos: Array[Node] = []


func _ready() -> void:
	_executar.call_deferred()


func _verificar(condicao: bool, mensagem: String) -> void:
	_total += 1
	if not condicao:
		_falhas += 1
		push_error("FALHOU: " + mensagem)


func _perto(atual: float, esperado: float, mensagem: String) -> void:
	_verificar(is_equal_approx(atual, esperado), "%s (%.5f / %.5f)" % [mensagem, atual, esperado])


func _copias(quantidade: int) -> void:
	var ids: Array[String] = []
	for i in range(quantidade):
		ids.append("vitrola")
	Global.save_data["inventory"]["itens"] = ids


func _vitrola() -> VitrolaObjeto:
	var gerente: VitrolaSala = _player.get_meta(VitrolaSala.META) as VitrolaSala
	return gerente.vitrola as VitrolaObjeto


func _sincronizar() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().physics_frame


func _esperar(tempo: float, pausa: bool = false) -> void:
	await get_tree().create_timer(tempo, pausa).timeout


func _criar_player() -> void:
	_player = load("res://Assets/Scenes/Player/Sonata-Player3d.tscn").instantiate()
	_jogo.add_child(_player)
	_player.set_process(false)
	_player.set_physics_process(false)
	_player.set_process_input(false)
	Global.contando_tempo = false


func _nova_sala(com_chao: bool = true, rotacao: float = 0.0) -> void:
	for alvo in _alvos:
		if is_instance_valid(alvo):
			alvo.queue_free()
	_alvos.clear()
	_id += 1
	var sala: Room = Room.new()
	sala.room_id = _id
	sala.combat_room = false
	sala.position = Vector3(_id * 30, 0, 0)
	sala.rotation.y = rotacao
	for nome in ["RoomTrigger", "CombatArea"]:
		var area: Area3D = Area3D.new()
		area.name = nome
		area.collision_layer = 0
		var forma: CollisionShape3D = CollisionShape3D.new()
		var caixa: BoxShape3D = BoxShape3D.new()
		caixa.size = Vector3(18, 4, 18)
		forma.shape = caixa
		area.add_child(forma)
		sala.add_child(area)
	if com_chao:
		var piso: StaticBody3D = StaticBody3D.new()
		piso.name = "Piso"
		piso.position.y = -0.1
		var forma: CollisionShape3D = CollisionShape3D.new()
		var caixa: BoxShape3D = BoxShape3D.new()
		caixa.size = Vector3(18, 0.2, 18)
		forma.shape = caixa
		piso.add_child(forma)
		sala.add_child(piso)
	_jogo.add_child(sala)
	_player.global_position = sala.global_position + Vector3(7, 0.03, 7)
	await _sincronizar()
	sala._on_room_trigger_body_entered(_player)
	if is_instance_valid(_sala):
		_sala.queue_free()
	_sala = sala
	await get_tree().process_frame
	if is_instance_valid(_vitrola()):
		_vitrola().set_physics_process(false)


func _inimigo(posicao: Vector3, grupo: StringName = &"") -> InimigoTeste:
	var inimigo: InimigoTeste = InimigoTeste.new()
	inimigo.add_to_group("inimigos")
	if not grupo.is_empty():
		inimigo.add_to_group(grupo)
	inimigo.collision_layer = 0
	inimigo.collision_mask = 0
	var nav: NavigationAgent3D = NavigationAgent3D.new()
	nav.name = "NavigationAgent3D"
	inimigo.add_child(nav)
	var ia: EnemyAI = EnemyAI.new()
	ia.name = "EnemyAI"
	inimigo.add_child(ia)
	_jogo.add_child(inimigo)
	inimigo.global_position = posicao
	ia.current_room = _sala
	ia.set_physics_process(false)
	_alvos.append(inimigo)
	return inimigo


func _executar() -> void:
	if FileAccess.file_exists(SaveManager.get_save_path(_slot)) or DirAccess.dir_exists_absolute(SaveManager.get_save_path(_slot)):
		get_tree().quit(1)
		return
	var dados: Dictionary = Global.save_data.duplicate(true)
	var slot: int = Global.current_slot
	var tempo: float = Global.tempo_jogo
	var contando: bool = Global.contando_tempo
	var kills: float = Global.inimigos_mortos
	Global.resetar_save_data()
	Global.current_slot = -1
	Global.save_data["run"]["seed"] = 123456789
	_jogo = Node3D.new()
	get_tree().root.add_child(_jogo)
	get_tree().current_scene = _jogo
	var camera: Camera3D = Camera3D.new()
	_jogo.add_child(camera)
	camera.position = Vector3(0, 10, 10)
	camera.look_at(Vector3.ZERO)
	camera.current = true
	_criar_player()
	_verificar_configuracao()
	await _verificar_spawn()
	await _verificar_colisao_e_iluminacao()
	await _verificar_dano_e_alvos()
	await _verificar_golpes_reais()
	await _verificar_audio()
	await _verificar_save_e_ciclo()
	await _verificar_descricao()
	_jogo.queue_free()
	await get_tree().process_frame
	DirAccess.remove_absolute(SaveManager.get_save_path(_slot))
	Global.save_data = dados
	Global.current_slot = slot
	Global.tempo_jogo = tempo
	Global.contando_tempo = contando
	Global.inimigos_mortos = kills
	print("Vitrola: %d verificações, %d falhas." % [_total, _falhas])
	get_tree().quit(0 if _falhas == 0 else 1)


func _verificar_configuracao() -> void:
	_copias(0)
	_verificar(int(InventarioManager.obter_efeito_vitrola()["golpes"]) == 0, "Sem item não há resistência nem entidade.")
	for quantidade in [1, 2, 3, 100]:
		_copias(quantidade)
		var efeito: Dictionary = InventarioManager.obter_efeito_vitrola()
		_perto(float(efeito["dano_por_segundo"]), 6.0 + (quantidade - 1) * 2.0, "Dano cresce dois por cópia extra.")
		_verificar(int(efeito["golpes"]) == 3 + quantidade - 1, "Resistência cresce um golpe por cópia extra.")
		_perto(float(efeito["raio_multiplicador"]), 1.0 + (quantidade - 1) * 0.3, "Raios crescem 30% por cópia extra.")
		_perto(float(efeito["atracao_multiplicador"]), 2.2, "Atração mantém 120% a mais que o raio de dano.")


func _verificar_spawn() -> void:
	_copias(0)
	await _nova_sala()
	_verificar(not is_instance_valid(_vitrola()), "Sala sem item não cria Vitrola.")
	_copias(1)
	await _nova_sala(true, PI / 4.0)
	var v: VitrolaObjeto = _vitrola()
	_verificar(is_instance_valid(v), "Sala rotacionada com chão cria Vitrola.")
	var limites: PackedVector2Array = EspelhosSala.obter_limites(_sala)
	_verificar(Geometry2D.is_point_in_polygon(Vector2(v.global_position.x, v.global_position.z), limites), "Vitrola nasce dentro dos limites globais da sala.")
	_perto(v.global_position.y, 0.02, "Vitrola nasce apoiada no chão.")
	_verificar(v.global_position.distance_to(_player.global_position) > 0.6, "Spawn evita sobrepor Sonata.")
	var prop: StaticBody3D = StaticBody3D.new()
	var forma_prop: CollisionShape3D = CollisionShape3D.new()
	var caixa_prop: BoxShape3D = BoxShape3D.new()
	caixa_prop.size = Vector3(2, 0.4, 2)
	forma_prop.shape = caixa_prop
	prop.add_child(forma_prop)
	_jogo.add_child(prop)
	prop.global_position = _sala.global_position + Vector3(0, 0.2, 0)
	_alvos.append(prop)
	await _sincronizar()
	var candidato: VitrolaObjeto = VitrolaSala.CENA.instantiate()
	_sala.add_child(candidato)
	var dados_candidato: Dictionary = {"copias": 1, "golpes_restantes": 3, "posicao": {"x": prop.global_position.x, "z": prop.global_position.z}}
	_verificar(candidato.configurar(_player, _sala, dados_candidato), "Posição salva bloqueada por prop encontra outro ponto livre.")
	candidato.set_physics_process(false)
	_perto(candidato.global_position.y, 0.02, "Vitrola não nasce em cima de um prop baixo.")
	_verificar(absf(candidato.global_position.x - prop.global_position.x) > 1.0 or absf(candidato.global_position.z - prop.global_position.z) > 1.0, "Novo ponto fica fora do volume do prop.")
	candidato.queue_free()
	var margem: bool = true
	for i in range(limites.size()):
		var ponto: Vector2 = Vector2(v.global_position.x, v.global_position.z)
		margem = margem and ponto.distance_to(Geometry2D.get_closest_point_to_segment(ponto, limites[i], limites[(i + 1) % limites.size()])) >= 0.35
	_verificar(margem, "Spawn deixa espaço nas bordas e passagens.")
	var mesmo: VitrolaObjeto = v
	_sala._on_room_trigger_body_entered(_player)
	_verificar(_vitrola() == mesmo, "Avisos repetidos não duplicam a Vitrola.")
	_perto(v.raio_dano, (_player.colisao_pandeiro.shape as SphereShape3D).radius * absf(_player.colisao_pandeiro.global_basis.get_scale().x), "Dano usa o raio real do Pandeiro.")
	_perto(v.raio_atracao, v.raio_dano * 2.2, "Atração tem raio 2,2 vezes maior.")
	var posicao: Vector3 = v.global_position
	var raio_base: float = v.raio_dano
	v._physics_process(0.1)
	_verificar(v.global_position.is_equal_approx(posicao), "Vitrola permanece parada depois do spawn.")
	Global.save_data["melhorias"]["ritmo"] = 2
	ProgressionManager.melhoria_categoria_alterada.emit("ritmo", 2)
	_perto(v.raio_dano, raio_base + 0.06, "Raio acompanha a melhoria do Pandeiro na sala atual.")
	Global.save_data["melhorias"]["ritmo"] = 0
	ProgressionManager.melhoria_categoria_alterada.emit("ritmo", 0)
	_copias(2)
	await _nova_sala()
	_perto(_vitrola().raio_dano, raio_base * 1.3, "Duas cópias aumentam o raio de dano em 30%.")
	_verificar(get_tree().get_nodes_in_group("vitrolas_itens").size() == 1, "Cópias fortalecem uma única Vitrola.")
	await _nova_sala(false)
	_verificar(not is_instance_valid(_vitrola()), "Sem chão válido não aparece uma Vitrola flutuando ou fora da sala.")


func _verificar_colisao_e_iluminacao() -> void:
	_copias(1)
	await _nova_sala()
	var v: VitrolaObjeto = _vitrola()
	var posicao: Vector3 = v.global_position
	_player.global_position = posicao + Vector3.RIGHT * 2.0
	await _sincronizar()
	var colisao: KinematicCollision3D = _player.move_and_collide(Vector3.LEFT * 4.0)
	_verificar(colisao != null and colisao.get_collider() == v, "O corpo real de Sonata é bloqueado pela Vitrola.")
	_verificar(_player.global_position.x > posicao.x, "Sonata não atravessa o cilindro da Vitrola.")
	_verificar(v.global_position.is_equal_approx(posicao), "A colisão não empurra a Vitrola do lugar.")
	var corpo: CharacterBody3D = CharacterBody3D.new()
	corpo.add_to_group("inimigos")
	var forma: CollisionShape3D = CollisionShape3D.new()
	var esfera: SphereShape3D = SphereShape3D.new()
	esfera.radius = 0.2
	forma.shape = esfera
	forma.position.y = 0.4
	corpo.add_child(forma)
	_sala.add_child(corpo)
	corpo.global_position = posicao + Vector3.FORWARD * 2.0
	_alvos.append(corpo)
	await _sincronizar()
	var colisao_inimigo: KinematicCollision3D = corpo.move_and_collide(Vector3.BACK * 4.0)
	_verificar(colisao_inimigo != null and colisao_inimigo.get_collider() == v, "Outro personagem que colide com o cenário também esbarra na Vitrola.")
	var visual: AnimatedSprite3D = v.get_node("Visual")
	_verificar(visual.get_draw_flag(SpriteBase3D.FLAG_SHADED), "Sprite usa iluminação 3D, como Sonata.")
	var quadros: SpriteFrames = visual.sprite_frames
	var luz: AreaLight3D = AreaLight3D.new()
	_sala.add_child(luz)
	_sala.area_light_3d = luz
	_verificar((luz.light_cull_mask & visual.layers) != 0, "Sprite recebe as luzes usadas pela sala.")
	_sala.set_room_light_negative(true)
	_verificar(luz.light_negative and visual.get_draw_flag(SpriteBase3D.FLAG_SHADED), "Ao escurecer a sala, a Vitrola continua respondendo à iluminação negativa.")
	_sala.set_room_light_negative(false)
	_verificar(not luz.light_negative and visual.sprite_frames == quadros, "Reacender a sala preserva a arte e a animação da Vitrola.")
	var projetil: Area3D = load("res://Assets/Scenes/Player/Violin_Projectile.tscn").instantiate()
	projetil.atacante = _player
	_sala.add_child(projetil)
	projetil.set_physics_process(false)
	projetil.global_position = posicao + Vector3.UP * 0.6
	var referencia: WeakRef = weakref(projetil)
	await _sincronizar()
	await get_tree().process_frame
	_verificar(referencia.get_ref() == null, "Projétil que colide com o cenário é bloqueado pela Vitrola.")
	_verificar(int(v.estado["golpes_restantes"]) == 3, "Tiros de Sonata não retiram resistência da Vitrola.")
	for i in range(3):
		v.receber_golpe(corpo)
	corpo.queue_free()
	await get_tree().process_frame
	_verificar(not is_instance_valid(v), "Quebrar remove também o corpo sólido.")
	_player.global_position = posicao + Vector3.RIGHT * 2.0
	await _sincronizar()
	var passagem: KinematicCollision3D = _player.move_and_collide(Vector3.LEFT * 4.0)
	_verificar(passagem == null and _player.global_position.x < posicao.x, "Após quebrar a Vitrola, Sonata atravessa o espaço antes ocupado.")


func _verificar_dano_e_alvos() -> void:
	_copias(1)
	await _nova_sala()
	var v: VitrolaObjeto = _vitrola()
	var ocioso: InimigoTeste = _inimigo(v.global_position + Vector3.RIGHT)
	var chase: InimigoTeste = _inimigo(v.global_position + Vector3.LEFT)
	var ia_chase: EnemyAI = chase.get_node("EnemyAI")
	chase.player = _player
	ia_chase.set_target(_player)
	var fora: InimigoTeste = _inimigo(v.global_position + Vector3.RIGHT * (v.raio_atracao + 1.0))
	var apenas_atracao: InimigoTeste = _inimigo(v.global_position + Vector3.FORWARD * (v.raio_dano + 0.5))
	var chefe: InimigoTeste = _inimigo(v.global_position + Vector3.BACK, &"chefes")
	var mini: InimigoTeste = _inimigo(v.global_position + Vector3(1, 0, 1), &"mini_chefes")
	var outra: InimigoTeste = _inimigo(v.global_position)
	(outra.get_node("EnemyAI") as EnemyAI).current_room = Room.new()
	_alvos.append((outra.get_node("EnemyAI") as EnemyAI).current_room)
	v.atualizar_atracao()
	var ia: EnemyAI = ocioso.get_node("EnemyAI")
	_verificar(ia.target == v and ia.state == EnemyAI.State.CHASE and ocioso.player == v, "Inimigo ocioso dentro do raio escolhe a Vitrola.")
	_verificar(ia_chase.target == _player and chase.player == _player, "Inimigo perseguindo Sonata não troca o foco.")
	ia_chase.state = EnemyAI.State.IDLE
	ia_chase.target = null
	v.atualizar_atracao()
	_verificar(chase.player == _player and ia_chase.target == null, "Referência de foco em Sonata continua prioritária mesmo sem estado CHASE.")
	ia_chase.set_target(_player)
	_verificar((fora.get_node("EnemyAI") as EnemyAI).target == null, "Fora do raio de atração não há mudança de foco.")
	_verificar((apenas_atracao.get_node("EnemyAI") as EnemyAI).target == v, "Faixa externa atrai mesmo fora da área de dano.")
	_verificar((chefe.get_node("EnemyAI") as EnemyAI).target == null and (mini.get_node("EnemyAI") as EnemyAI).target == null, "Chefe e mini-chefe ignoram a atração.")
	_verificar((outra.get_node("EnemyAI") as EnemyAI).target == null, "Não atrai inimigos de outra sala próxima.")
	v.aplicar_dano(1.0)
	_perto(ocioso.vida, 994.0, "Aura causa seis de dano por segundo.")
	_perto(chefe.vida, 994.0, "Chefes ainda recebem o dano da área.")
	_perto(mini.vida, 994.0, "Mini-chefes ainda recebem o dano da área.")
	_perto(apenas_atracao.vida, 1000.0, "Área externa não causa dano.")
	_perto(outra.vida, 1000.0, "Dano não atravessa para inimigos de outra sala.")
	_verificar(ia.target == v, "O dano da própria Vitrola não provoca Sonata.")
	ocioso.receive_damage(1.0, _player)
	_verificar(ia.target == _player and ocioso.player == _player, "Acerto de Sonata retoma o foco imediatamente.")
	v.atualizar_atracao()
	_verificar(ia.target == _player, "Vitrola não rouba novamente um inimigo provocado por Sonata.")
	get_tree().paused = true
	v.set_physics_process(true)
	var vida: float = chefe.vida
	await _esperar(0.6, true)
	_perto(chefe.vida, vida, "Pausa congela o dano contínuo.")
	get_tree().paused = false
	await _esperar(1.05)
	v.set_physics_process(false)
	_verificar(chefe.vida < vida, "Retomar continua o dano sem contar o tempo pausado.")
	VitrolaSala.aplicar_golpe(v, apenas_atracao, 999.0)
	_verificar(int(v.estado["golpes_restantes"]) == 2, "Um ataque retira um golpe de resistência independentemente do dano.")
	VitrolaSala.aplicar_golpe(v, apenas_atracao, 10.0)
	VitrolaSala.aplicar_golpe(v, apenas_atracao, 10.0)
	_verificar(v.morto and int(v.estado["golpes_restantes"]) == 0, "Terceiro ataque quebra a Vitrola.")
	var ia_atracao: EnemyAI = apenas_atracao.get_node("EnemyAI")
	_verificar(ia_atracao.target == null and ia_atracao.state == EnemyAI.State.WANDER and apenas_atracao.player == null, "Ao quebrar, quem focava a Vitrola volta a wander.")
	_verificar(ia.target == _player, "Quebrar não apaga a perseguição de Sonata dos demais inimigos.")
	await get_tree().process_frame
	_verificar(not is_instance_valid(v), "Vitrola quebrada libera a cena e o áudio.")


func _controlador_real(caminho: String) -> CharacterBody3D:
	# A lógica real é aplicada após entrar na árvore para dispensar os modelos GLB.
	var corpo: CharacterBody3D = CharacterBody3D.new()
	corpo.collision_layer = 0
	_jogo.add_child(corpo)
	corpo.set_script(load("res://Assets/Scripts/Enemies/3D/" + caminho))
	corpo.set("vida", 1000.0)
	corpo.add_to_group("inimigos")
	var nav: NavigationAgent3D = NavigationAgent3D.new()
	nav.name = "NavigationAgent3D"
	corpo.add_child(nav)
	var ia: EnemyAI = EnemyAI.new()
	ia.name = "EnemyAI"
	corpo.add_child(ia)
	ia.current_room = _sala
	ia.set_physics_process(false)
	corpo.set("ai", ia)
	var animador: AnimationPlayer = AnimationPlayer.new()
	var biblioteca: AnimationLibrary = AnimationLibrary.new()
	biblioteca.add_animation("idle", Animation.new())
	animador.add_animation_library("", biblioteca)
	corpo.add_child(animador)
	corpo.set("animation_player", animador)
	corpo.set_physics_process(false)
	corpo.set_process(false)
	_alvos.append(corpo)
	return corpo


func _verificar_golpes_reais() -> void:
	_copias(2)
	await _nova_sala()
	var v: VitrolaObjeto = _vitrola()
	v.global_position = _sala.global_position + Vector3(0, 0.02, 0)
	for i in range(3):
		var corpo: CharacterBody3D = _controlador_real(CONTROLADORES[i])
		corpo.global_position = v.global_position - Vector3.RIGHT * 0.5
		corpo.player = v
		if i == 2:
			corpo.direcao_avanco = Vector3.RIGHT
			corpo._tentar_acertar_golpe(corpo.global_position, corpo.global_position + Vector3.RIGHT)
		else:
			corpo._tentar_acertar_golpe()
		_verificar(int(v.estado["golpes_restantes"]) == 3 - i, "Golpe real desconta uma resistência: " + CONTROLADORES[i])
	var mosq: CharacterBody3D = _controlador_real(CONTROLADORES[3])
	mosq._anim_idle = &"idle"
	mosq._linha_mira = MeshInstance3D.new()
	mosq.add_child(mosq._linha_mira)
	mosq._rastro_tiro = MeshInstance3D.new()
	mosq.add_child(mosq._rastro_tiro)
	mosq.habilitar_clarao = false
	mosq.habilitar_fumaca = false
	mosq.diagnosticar_disparo = false
	var origem: Marker3D = Marker3D.new()
	mosq.add_child(origem)
	mosq.origem_tiro = origem
	mosq.global_position = v.global_position - Vector3.BACK * 3.0
	origem.position.y = 0.8
	mosq._definir_player(v)
	_verificar(mosq._obter_sala_do_esquadrao() == mosq, "Mosqueteiro focado na Vitrola mantém salva individual.")
	await _sincronizar()
	mosq._disparar_hitscan()
	_verificar(v.morto, "Hitscan real do Mosqueteiro atinge a Vitrola e completa o quarto golpe com duas cópias.")
	await get_tree().process_frame
	await _nova_sala()
	v = _vitrola()
	mosq = _controlador_real(CONTROLADORES[3])
	mosq._anim_idle = &"idle"
	mosq._linha_mira = MeshInstance3D.new()
	mosq.add_child(mosq._linha_mira)
	mosq._definir_player(v)
	(mosq.get_node("EnemyAI") as EnemyAI).set_target(v)
	mosq._definir_player(_player)
	_verificar(mosq.player == _player and (mosq.get_node("EnemyAI") as EnemyAI).target == _player, "Detectar Sonata cancela o foco do Mosqueteiro na Vitrola.")
	(mosq.get_node("EnemyAI") as EnemyAI).set_physics_process(false)
	_verificar(mosq._obter_sala_do_esquadrao() != mosq, "Depois da troca, Mosqueteiro pode voltar ao esquadrão da sala.")
	var toureiro: CharacterBody3D = _controlador_real(CONTROLADORES[2])
	toureiro.player = v
	toureiro.atacando = true
	var ia: EnemyAI = toureiro.get_node("EnemyAI")
	ia.set_target(v)
	toureiro.receive_damage(1.0, _player)
	_verificar(toureiro.player == _player and ia.target == _player, "Dano real retoma Sonata mesmo durante o avanço do Toureiro.")
	mosq._definir_player(v)
	(mosq.get_node("EnemyAI") as EnemyAI).set_target(v)
	mosq.receive_damage(1.0, _player)
	_verificar(mosq.player == _player and (mosq.get_node("EnemyAI") as EnemyAI).target == _player, "Dano real também retoma Sonata no Mosqueteiro.")
	(mosq.get_node("EnemyAI") as EnemyAI).set_physics_process(false)
	var resistencia: int = int(v.estado["golpes_restantes"])
	v.receive_damage(999.0, _player)
	_verificar(int(v.estado["golpes_restantes"]) == resistencia, "Armas de Sonata não quebram a própria Vitrola.")


func _faixa_teste() -> AudioStreamWAV:
	var faixa: AudioStreamWAV = AudioStreamWAV.new()
	faixa.format = AudioStreamWAV.FORMAT_8_BITS
	faixa.mix_rate = 8000
	var dados: PackedByteArray = PackedByteArray()
	dados.resize(8000)
	dados.fill(128)
	faixa.data = dados
	return faixa


func _verificar_audio() -> void:
	var antigo: Dictionary = AudioManager.get("_music_streams")
	var perfil: StringName = AudioManager.get("_music_profile")
	var streams: Dictionary = {}
	for nome in [&"standard", &"carcereiro", &"boss"]:
		var sincronizado: AudioStreamSynchronized = AudioStreamSynchronized.new()
		sincronizado.stream_count = 6
		for i in [2, 3, 4]:
			sincronizado.set_sync_stream(i, _faixa_teste())
		streams[nome] = sincronizado
	AudioManager.set("_music_streams", streams)
	for nome in streams:
		AudioManager.set("_music_profile", nome)
		for instrumento in [&"pandeiro", &"trompete", &"violino"]:
			var dados: Dictionary = AudioManager.call("obter_audio_vitrola", instrumento)
			_verificar(dados["stream"] == streams[nome].get_sync_stream(AudioManager.SOLO_INDEX[instrumento]) and dados["perfil"] == nome, "API seleciona faixa e perfil corretos: %s / %s." % [nome, instrumento])
	var v: VitrolaObjeto = _vitrola()
	Global.save_data["weapons"]["ativa"] = "violino"
	v._atualizar_audio()
	_verificar(v.get_node("Musica").stream == streams[&"boss"].get_sync_stream(4), "Vitrola toca a faixa do instrumento equipado.")
	Global.save_data["weapons"]["ativa"] = "trompete"
	v._atualizar_audio()
	_verificar(v.get_node("Musica").stream == streams[&"boss"].get_sync_stream(3), "Trocar instrumento atualiza a faixa da Vitrola.")
	_verificar(v.get_node("Musica").volume_db < 0.0 and v.get_node("Musica") is AudioStreamPlayer3D, "Áudio é posicional e começa baixo.")
	_verificar(AudioManager.call("obter_audio_vitrola", &"invalido").is_empty(), "Instrumento inválido não toca faixa errada.")
	AudioManager.set("_music_streams", antigo)
	AudioManager.set("_music_profile", perfil)
	v._atualizar_audio()
	await get_tree().process_frame


func _verificar_save_e_ciclo() -> void:
	_copias(1)
	await _nova_sala()
	var v: VitrolaObjeto = _vitrola()
	var inimigo: InimigoTeste = _inimigo(v.global_position)
	v.receber_golpe(inimigo)
	_verificar(SaveManager.salvar(_slot), "Save grava a resistência restante.")
	Global.resetar_save_data()
	SaveManager.carregar(_slot)
	Global.current_slot = -1
	_player.queue_free()
	await get_tree().process_frame
	_criar_player()
	_player.global_position = _sala.global_position + Vector3(7, 0.03, 7)
	_sala._on_room_trigger_body_entered(_player)
	v = _vitrola()
	v.set_physics_process(false)
	_verificar(int(v.estado["golpes_restantes"]) == 2, "Load não recupera a resistência já perdida.")
	v.receber_golpe(inimigo)
	v.receber_golpe(inimigo)
	SaveManager.salvar(_slot)
	await get_tree().process_frame
	Global.resetar_save_data()
	SaveManager.carregar(_slot)
	Global.current_slot = -1
	_player.queue_free()
	await get_tree().process_frame
	_criar_player()
	_player.global_position = _sala.global_position + Vector3(7, 0.03, 7)
	_sala._on_room_trigger_body_entered(_player)
	_verificar(not is_instance_valid(_vitrola()), "Load da mesma sala não recria Vitrola já quebrada.")
	await _nova_sala()
	_verificar(is_instance_valid(_vitrola()) and int(_vitrola().estado["golpes_restantes"]) == 3, "Nova sala cria outra Vitrola com resistência completa.")
	var anterior: VitrolaObjeto = _vitrola()
	await _nova_sala()
	_verificar(not is_instance_valid(anterior), "Trocar de sala libera a Vitrola e a música anteriores.")
	Global.resetar_save_data()
	await _nova_sala()
	_verificar(not is_instance_valid(_vitrola()), "Nova partida não herda a Vitrola.")


func _verificar_descricao() -> void:
	var item: ItemLoja = InventarioManager.CATALOGO.obter_item(&"vitrola")
	var texto: String = item.obter_descricao_efeitos()
	_verificar(texto.contains("6 de dano/s") and texto.contains("2,20") and texto.contains("3 golpes") and texto.contains("30%"), "Descrição usa os valores reais da Vitrola.")
	var dano: float = item.dano_vitrola_por_segundo
	item.dano_vitrola_por_segundo = 9.0
	_perto(float(InventarioManager.obter_efeito_vitrola(1)["dano_por_segundo"]), 9.0, "Parâmetros do catálogo atualizam o efeito.")
	item.dano_vitrola_por_segundo = dano
	Global.save_data["run"]["lojas"][InventarioManager.obter_chave_loja()] = {"ids": ["vitrola"], "comprados": []}
	var tela: CanvasLayer = load("res://Assets/Scenes/Loja/TelaLoja.tscn").instantiate()
	_jogo.add_child(tela)
	_verificar(tela.abrir(), "Loja abre para inspecionar a Vitrola.")
	var indice: int = tela.obter_itens_expostos().find(item)
	if indice >= 0:
		tela._inspecionar_item(indice)
	await get_tree().process_frame
	await get_tree().process_frame
	_verificar(indice >= 0 and tela.descricao_label.text.contains("atração"), "Loja exibe a descrição atual da Vitrola.")
	_verificar(tela.descricao_label.get_minimum_size().y <= tela.descricao_label.size.y, "Descrição da Vitrola cabe no balão.")
	tela.fechar()
	await get_tree().process_frame
