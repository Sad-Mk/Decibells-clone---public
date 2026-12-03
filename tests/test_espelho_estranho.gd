extends Node

class Alvo extends CharacterBody3D:
	var vida: float = 10000.0
	var morto: bool = false
	var danos: Array[float] = []
	var origem: Node
	func receive_damage(dano: float, atacante: Node, _arma: Dictionary) -> void:
		vida -= dano
		danos.append(dano)
		origem = atacante

class Ritmo extends Node:
	var consultas: int = 0
	var timing: Dictionary = {"resultado": "good", "critico": false, "multiplicador": 1.0}
	func verificar_timing(_instrumento: StringName) -> Dictionary:
		consultas += 1
		return timing.duplicate(true)

var _total: int = 0
var _falhas: int = 0
var _jogo: Node3D
var _player: CharacterBody3D
var _ritmo: Ritmo
var _sala: Room
var _id: int = 0
var _alvos: Array[Node] = []
var _slot: int = 980000 + OS.get_process_id()
var _ataques: int = 0


func _ready() -> void:
	_executar.call_deferred()


func _verificar(condicao: bool, mensagem: String) -> void:
	_total += 1
	if not condicao:
		_falhas += 1
		push_error("FALHOU: " + mensagem)


func _perto(atual: float, esperado: float, mensagem: String) -> void:
	_verificar(is_equal_approx(atual, esperado), "%s (%.6f / %.6f)" % [mensagem, atual, esperado])


func _copias(quantidade: int, extras: Array[String] = []) -> void:
	var itens: Array[String] = extras.duplicate()
	for indice in range(quantidade):
		itens.append("espelho_estranho")
	Global.save_data["inventory"]["itens"] = itens


func _gerente() -> EspelhosSala:
	return _player.get_meta(EspelhosSala.META) as EspelhosSala


func _espelho() -> EspelhoEstranho:
	return _gerente().espelhos[0] as EspelhoEstranho


func _sincronizar() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().physics_frame


func _esperar(tempo: float, pausa: bool = false) -> void:
	await get_tree().create_timer(tempo, pausa).timeout


func _nova_sala(rotacao: float = 0.0) -> void:
	for alvo in _alvos:
		if is_instance_valid(alvo):
			alvo.queue_free()
	_alvos.clear()
	for filho in _jogo.get_children():
		if filho is Area3D:
			filho.queue_free()
	_id += 1
	var sala: Room = Room.new()
	sala.room_id = _id
	sala.combat_room = false
	sala.position = Vector3(_id * 30.0, 0, 0)
	sala.rotation.y = rotacao
	for nome in ["RoomTrigger", "CombatArea"]:
		var area: Area3D = Area3D.new()
		area.name = nome
		area.collision_layer = 0
		var forma: CollisionShape3D = CollisionShape3D.new()
		var caixa: BoxShape3D = BoxShape3D.new()
		caixa.size = Vector3(12, 4, 10)
		forma.shape = caixa
		area.add_child(forma)
		sala.add_child(area)
	_jogo.add_child(sala)
	_player.global_position = sala.global_position + Vector3(4, 0, 0)
	sala._on_room_trigger_body_entered(_player)
	if is_instance_valid(_sala):
		_sala.queue_free()
	_sala = sala
	for espelho in _gerente().espelhos:
		espelho.set_physics_process(false)
		espelho.global_position = sala.global_position + Vector3(-4, 0, 0)
	_player.weapon_point.rotation = Vector3.ZERO
	_player.ataque_em_recarga = false
	await _sincronizar()


func _alvo(posicao: Vector3, corpo: bool = false) -> Alvo:
	var alvo: Alvo = Alvo.new()
	alvo.add_to_group("inimigos")
	alvo.collision_layer = 1 if corpo else 0
	alvo.collision_mask = 0
	if corpo:
		var forma: CollisionShape3D = CollisionShape3D.new()
		var esfera: SphereShape3D = SphereShape3D.new()
		esfera.radius = 0.2
		forma.shape = esfera
		forma.position.y = 0.65
		alvo.add_child(forma)
	for indice in range(2):
		var area: Area3D = Area3D.new()
		area.add_to_group("hurtbox")
		area.set_meta("owner", alvo)
		area.collision_layer = 1
		area.collision_mask = 0
		var forma: CollisionShape3D = CollisionShape3D.new()
		var esfera: SphereShape3D = SphereShape3D.new()
		esfera.radius = 0.1
		forma.shape = esfera
		area.add_child(forma)
		alvo.add_child(area)
	_jogo.add_child(alvo)
	alvo.global_position = posicao
	_alvos.append(alvo)
	return alvo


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
	_ritmo = Ritmo.new()
	_ritmo.add_to_group("HitZone")
	var timer: Timer = Timer.new()
	timer.name = "SpawnTimer"
	timer.wait_time = 1.0
	_ritmo.add_child(timer)
	_jogo.add_child(_ritmo)
	var camera: Camera3D = Camera3D.new()
	_jogo.add_child(camera)
	camera.position = Vector3(0, 10, 10)
	camera.look_at(Vector3.ZERO)
	camera.current = true
	_criar_player()
	_verificar_copias()
	await _verificar_sala_e_movimento()
	await _verificar_pandeiro()
	await _verificar_trompete()
	await _verificar_violino()
	await _verificar_multiplos_e_ciclo()
	await _verificar_descricao()
	await _esperar(0.6)
	_jogo.queue_free()
	await get_tree().process_frame
	DirAccess.remove_absolute(SaveManager.get_save_path(_slot))
	Global.save_data = dados
	Global.current_slot = slot
	Global.tempo_jogo = tempo
	Global.contando_tempo = contando
	Global.inimigos_mortos = kills
	print("Espelho Estranho: %d verificações, %d falhas." % [_total, _falhas])
	get_tree().quit(0 if _falhas == 0 else 1)


func _criar_player() -> void:
	_player = load("res://Assets/Scenes/Player/Sonata-Player3d.tscn").instantiate()
	_jogo.add_child(_player)
	_player.set_process(false)
	_player.set_physics_process(false)
	_player.set_process_input(false)
	_player.ataque_iniciado.connect(func(_arma: StringName) -> void: _ataques += 1)
	Global.contando_tempo = false


func _verificar_copias() -> void:
	for quantidade in range(14):
		_copias(quantidade)
		var fatores: Array[float] = InventarioManager.obter_espelhos()
		var esperado: int = ceili(float(quantidade) / 6.0)
		_verificar(fatores.size() == esperado, "Quantidade de espelhos com %d cópias." % quantidade)
		for i in range(fatores.size()):
			var usadas: int = mini(6, quantidade - i * 6)
			_perto(fatores[i], 0.3 + (usadas - 1) * 0.1, "Redução progride sem passar de 20%%: %d / %d." % [quantidade, i])
	var item: ItemLoja = InventarioManager.CATALOGO.obter_item(&"espelho_estranho")
	var original: PackedFloat32Array = item.reducoes_espelho.duplicate()
	item.reducoes_espelho = PackedFloat32Array([80, 60, 50, 40, 30, 0])
	_copias(1)
	_perto(InventarioManager.obter_espelhos()[0], 0.2, "Cadastro permite customizar a redução inicial.")
	_copias(6)
	_perto(InventarioManager.obter_espelhos()[0], 0.8, "Redução permanece em pelo menos 20% mesmo com valor menor no cadastro.")
	item.reducoes_espelho = original


func _verificar_sala_e_movimento() -> void:
	_copias(0)
	await _nova_sala()
	_verificar(_gerente().espelhos.is_empty(), "Sem item não nasce espelho.")
	_copias(1)
	await _nova_sala()
	var espelho: EspelhoEstranho = _espelho()
	_verificar(espelho.get_parent() == _sala and espelho._dentro(espelho.global_position), "Espelho pertence à sala e começa dentro dos limites.")
	_verificar(espelho.get_node("Visual").sprite_frames != null, "Cena possui placeholder visível usando os sprites cadastrados.")
	espelho.global_position = _sala.global_position
	espelho.direcao = Vector3(0.7, 0, 0.5).normalized()
	var seguro: bool = true
	var mudou: bool = false
	var anterior: Vector3 = espelho.direcao
	for i in range(300):
		espelho._physics_process(0.1)
		seguro = seguro and espelho._dentro(espelho.global_position)
		mudou = mudou or not espelho.direcao.is_equal_approx(anterior)
	_verificar(seguro and mudou, "Movimento de DVD rebate sem escapar durante 30 s simulados, mesmo sem paredes nas portas.")
	_perto(espelho.global_position.y, 0.0, "Movimento não altera a altura-base.")
	_perto(espelho.direcao.length(), 1.0, "Rebotes preservam a direção normalizada.")
	espelho.global_position = _sala.global_position
	espelho.direcao = Vector3.RIGHT
	var parede: StaticBody3D = StaticBody3D.new()
	var forma: CollisionShape3D = CollisionShape3D.new()
	var caixa: BoxShape3D = BoxShape3D.new()
	caixa.size = Vector3(0.2, 2, 3)
	forma.shape = caixa
	parede.add_child(forma)
	_jogo.add_child(parede)
	parede.global_position = _sala.global_position + Vector3(1, 0.65, 0)
	_alvos.append(parede)
	await _sincronizar()
	espelho._physics_process(0.6)
	_verificar(espelho.direcao.x < 0.0 and espelho.global_position.x < parede.global_position.x, "Espelho rebate também na colisão física de uma parede interna.")
	parede.queue_free()
	await _sincronizar()
	espelho.global_position = _sala.global_position
	espelho.direcao = Vector3.RIGHT
	var inimigo: Alvo = _alvo(_sala.global_position + Vector3(0.5, 0, 0), true)
	await _sincronizar()
	espelho._physics_process(0.5)
	_verificar(espelho.direcao.x > 0.0 and inimigo.danos.is_empty(), "Inimigos não bloqueiam o espelho nem recebem dano de contato.")
	espelho.set_physics_process(true)
	await _esperar(0.1)
	get_tree().paused = true
	var posicao: Vector3 = espelho.global_position
	await _esperar(0.2, true)
	_verificar(espelho.global_position.is_equal_approx(posicao), "Pausa congela o movimento.")
	get_tree().paused = false
	await _esperar(0.1)
	_verificar(not espelho.global_position.is_equal_approx(posicao), "Retomar devolve o movimento.")
	await _nova_sala(PI / 4.0)
	espelho = _espelho()
	_verificar(espelho._dentro(espelho.global_position) and espelho.global_basis.is_equal_approx(Basis.IDENTITY), "Sala rotacionada fornece limites globais sem girar a origem dos ataques.")
	var mesmo: EspelhoEstranho = espelho
	_sala._on_room_trigger_body_entered(_player)
	_verificar(_espelho() == mesmo, "Avisos repetidos de entrada não duplicam espelhos.")


func _bonus_espadas() -> void:
	Global.save_data["inventory"]["itens"].append("baralho_cartas")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	for seed_teste in range(10000):
		rng.seed = seed_teste
		if rng.randi_range(0, 51) == 26:
			rng.seed = seed_teste
			break
	BaralhoCartas.entrar_sala("espadas_espelho", _player, rng)


func _verificar_pandeiro() -> void:
	_copias(1, ["parche_alta_qualidade"])
	await _nova_sala()
	_bonus_espadas()
	var espelho: EspelhoEstranho = _espelho()
	var perto: Alvo = _alvo(espelho.global_position + Vector3(0.3, 0.3, 0))
	var fora: Alvo = _alvo(espelho.global_position + Vector3(2.0, 0.3, 0))
	var original: Alvo = _alvo(_player.global_position + Vector3(0.5, 0.3, 0))
	await _sincronizar()
	Global.save_data["weapons"]["ativa"] = "pandeiro"
	Global.save_data["melhorias"]["ritmo"] = 2
	_ritmo.timing = {"resultado": "perfect", "critico": true, "multiplicador": 1.25}
	var arma: Dictionary = Global.save_data["weapons"]["pandeiro"]
	var dano: float = CombatManager._calcular_dano(arma, _ritmo.timing)
	var consultas: int = _ritmo.consultas
	var ataques: int = _ataques
	var folego: float = Global.save_data["player"]["municao"]["atual"]
	_player.atacar()
	_verificar(perto.danos.size() == 1 and original.danos.size() == 1, "Espelho e Sonata acertam no mesmo disparo, sem atraso na primeira onda.")
	_perto(perto.danos[0], dano * 0.3, "Espelho reduz o dano final, incluindo crítico, ritmo, melhoria e Espadas, uma única vez.")
	_verificar(fora.danos.is_empty(), "Onda espelhada possui alcance reduzido.")
	_perto(espelho._pulsos[0]["no"].global_basis.get_scale().x, 0.3, "Onda e animação compartilham a escala reduzida.")
	var eco: ParcheAltaQualidade
	for filho in espelho.get_children():
		if filho is ParcheAltaQualidade:
			eco = filho
	_verificar(is_instance_valid(eco), "Parche também agenda a repetição espelhada.")
	if is_instance_valid(eco):
		_perto(eco._onda.global_basis.get_scale().x, 0.3 * 0.7, "Segunda onda do Espelho combina as duas reduções de alcance.")
	_verificar(perto.origem == _player, "Dano espelhado é atribuído a Sonata.")
	_player.atacar()
	_verificar(perto.danos.size() == 1 and _ritmo.consultas == consultas + 1, "Recarga bloqueia ataques duplicados também nos espelhos.")
	await _esperar(0.22)
	_verificar(perto.danos.size() == 2 and original.danos.size() == 2, "Parche produz as duas ondas em Sonata e no espelho.")
	_perto(perto.danos[1], dano * 0.3 * 0.7, "Segunda onda combina a redução do Espelho com a do Parche sem somar bônus outra vez.")
	_verificar(fora.danos.is_empty() and _ataques == ataques + 1, "Segunda onda mantém o alcance reduzido e não inicia outro ataque/solo.")
	_perto(float(Global.save_data["player"]["municao"]["atual"]), folego, "Reflexo não consome fôlego extra.")
	await _esperar(0.4)
	_verificar(espelho._pulsos.is_empty(), "Visuais de ataque são liberados ao terminar.")
	Global.save_data["player"]["municao"]["atual"] = 0.0
	_player.atacar()
	_verificar(espelho._pulsos.is_empty() and perto.danos.size() == 2, "Tentativa sem fôlego não produz reflexo.")
	Global.save_data["player"]["municao"]["atual"] = 100.0
	Global.save_data["melhorias"]["ritmo"] = 0
	_ritmo.timing = {"resultado": "good", "critico": false, "multiplicador": 1.0}


func _verificar_trompete() -> void:
	_copias(1, ["bocal_ouro"])
	await _nova_sala(PI / 4.0)
	var espelho: EspelhoEstranho = _espelho()
	var perto: Alvo = _alvo(espelho.global_position + Vector3(0, 0.3, -0.8))
	var frente: Alvo = _alvo(espelho.global_position + Vector3(0, 0.3, 1.0))
	await _sincronizar()
	Global.save_data["weapons"]["ativa"] = "trompete"
	var antes: Vector3 = perto.global_position
	_player.atacar()
	_verificar(perto.danos.size() == 1 and frente.danos.is_empty(), "Trompete espelha a direção da mira mesmo em sala rotacionada.")
	_perto(perto.danos[0], float(Global.save_data["weapons"]["trompete"]["dano"]["unico"]) * 0.3, "Trompete espelhado causa 30% do dano.")
	_perto(perto.global_position.x, antes.x, "Recuo do Bocal não parte da posição distante de Sonata.")
	_perto(perto.global_position.z, antes.z - 0.5, "Bocal empurra para longe do espelho.")
	_perto(BocalOuro.obter_fator_movimento(perto), 0.85, "Bocal mantém sua lentidão no acerto espelhado.")
	_verificar(perto.origem == _player, "Inimigo continua reconhecendo Sonata como atacante.")
	await _esperar(0.55)


func _verificar_violino() -> void:
	_copias(2, ["resina_breu", "resina_breu"])
	await _nova_sala()
	var espelho: EspelhoEstranho = _espelho()
	Global.save_data["weapons"]["ativa"] = "violino"
	Global.save_data["melhorias"]["finesse"] = 2
	var alvo: Alvo = _alvo(espelho.global_position + Vector3(1, 0.6, -3))
	await _sincronizar()
	_player.atacar()
	var tiros: Array[Area3D] = []
	for filho in espelho.get_children():
		if filho is Area3D:
			tiros.append(filho)
	_verificar(tiros.size() == 1, "Ataque real cria um projétil espelhado de Violino.")
	var tiro: Area3D = tiros[0]
	tiro.set_physics_process(false)
	var arma: Dictionary = Global.save_data["weapons"]["violino"]
	_perto(tiro.dano, float(arma["dano"]["unico"]) * 1.6 * 0.4, "Duas cópias dão 40% do dano com as melhorias do Violino.")
	_perto(tiro.alcance, (float(arma["projetil"]["alcance"]) + 0.06) * 0.4, "Alcance do projétil inclui a melhoria antes de reduzir.")
	_perto(tiro.velocidade, float(arma["projetil"]["velocidade"]), "Espelho mantém a velocidade do projétil.")
	_verificar(tiro.direcao.is_equal_approx(Vector3.FORWARD) and tiro.atacante == _player, "Projétil sai na direção oposta à mira, com autoria de Sonata.")
	_perto(tiro.global_basis.get_scale().x, 0.4, "Colisão do projétil também fica menor.")
	_perto(tiro.sprite_flecha.global_basis.get_scale().x, 0.4, "Sprite do projétil mantém a escala reduzida após orientar para a câmera.")
	_perto(tiro._tempo_perseguicao_restante, 0.7, "Duas Resinas dão o mesmo tempo de perseguição ao reflexo.")
	var posicao: Vector3 = tiro.global_position
	espelho.global_position += Vector3.RIGHT
	_verificar(tiro.global_position.is_equal_approx(posicao), "Movimento do espelho não arrasta o projétil já disparado.")
	tiro._physics_process(0.05)
	_verificar(tiro.alvo == alvo and tiro.direcao.x > 0.0, "Resina realmente curva o projétil espelhado para o alvo.")
	_perto(tiro.sprite_flecha.global_basis.get_scale().x, 0.4, "Perseguição preserva o tamanho visual reduzido.")
	var direcao: Vector3 = tiro.direcao
	tiro._physics_process(0.7)
	_verificar(not tiro.habilidade_teleguiada_ativa, "Resina do espelho também expira.")
	await _esperar(0.55)
	Global.save_data["melhorias"]["finesse"] = 0


func _verificar_multiplos_e_ciclo() -> void:
	_copias(7)
	await _nova_sala()
	_verificar(_gerente().espelhos.size() == 2, "Sétima cópia cria o segundo espelho.")
	_perto(_gerente().espelhos[0].fator, 0.8, "Primeiro espelho fica limitado a 20% de redução.")
	_perto(_gerente().espelhos[1].fator, 0.3, "Segundo espelho começa com 70% de redução.")
	Global.save_data["weapons"]["ativa"] = "pandeiro"
	_player.atacar()
	_verificar(_gerente().espelhos[0]._pulsos.size() == 1 and _gerente().espelhos[1]._pulsos.size() == 1, "Ambos repetem o mesmo ataque permitido de Sonata.")
	var antigos: Array[CharacterBody3D] = _gerente().espelhos.duplicate()
	await _esperar(0.55)
	await _nova_sala()
	_verificar(not is_instance_valid(antigos[0]) and not is_instance_valid(antigos[1]), "Trocar de sala remove os espelhos e ataques antigos.")
	_verificar(SaveManager.salvar(_slot), "Save guarda as cópias do Espelho pelo inventário.")
	Global.resetar_save_data()
	_verificar(SaveManager.carregar(_slot), "Save com Espelhos pode ser carregado.")
	Global.current_slot = -1
	_player.queue_free()
	await get_tree().process_frame
	_criar_player()
	_player.global_position = _sala.global_position
	_sala._on_room_trigger_body_entered(_player)
	_verificar(_gerente().espelhos.size() == 2, "Novo player restaura a quantidade e progressão pelo inventário salvo.")
	_player.morto = true
	await _sincronizar()
	_verificar(not is_instance_valid(_gerente().espelhos[0]), "Morte remove os espelhos restantes.")
	_player.morto = false
	Global.resetar_save_data()
	await _nova_sala()
	_verificar(_gerente().espelhos.is_empty(), "Nova partida limpa o efeito do Espelho.")


func _verificar_descricao() -> void:
	var item: ItemLoja = InventarioManager.CATALOGO.obter_item(&"espelho_estranho")
	var texto: String = item.obter_descricao_efeitos()
	_verificar(texto.contains("70% / 60% / 50% / 40% / 30% / 20%") and texto.contains("Parche") and texto.contains("Resina"), "Descrição mostra progressão e repetição dos efeitos dos itens.")
	var tela: CanvasLayer = load("res://Assets/Scenes/Loja/TelaLoja.tscn").instantiate()
	Global.save_data["run"]["lojas"][InventarioManager.obter_chave_loja()] = {"ids": ["espelho_estranho"], "comprados": []}
	_jogo.add_child(tela)
	_verificar(tela.abrir(), "Loja abre com o Espelho configurado.")
	var indice: int = tela.obter_itens_expostos().find(item)
	if indice >= 0:
		tela._inspecionar_item(indice)
	await get_tree().process_frame
	await get_tree().process_frame
	_verificar(indice >= 0 and tela.descricao_label.text.contains("Parche"), "Loja mostra o comportamento real do Espelho.")
	_verificar(tela.descricao_label.get_minimum_size().y <= tela.descricao_label.size.y, "Descrição do Espelho cabe no balão.")
	tela.fechar()
	await get_tree().process_frame
