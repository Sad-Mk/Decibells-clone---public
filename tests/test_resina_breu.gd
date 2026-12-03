extends Node
## Executar: godot --headless --path . res://tests/test_resina_breu.tscn

class AlvoTeste extends CharacterBody3D:
	var vida: float = 1000.0
	var morto: bool = false
	var acertos: int = 0
	var ultimo_dano: float = 0.0
	var ultima_origem: Node
	func receive_damage(dano: float, origem: Node, _arma: Dictionary) -> void:
		if morto:
			return
		vida -= dano
		acertos += 1
		ultimo_dano = dano
		ultima_origem = origem

class RitmoTeste extends Node:
	var consultas: int = 0
	func verificar_timing(_instrumento: StringName) -> Dictionary:
		consultas += 1
		return {"resultado": "perfect", "critico": true, "multiplicador": 1.25}

const PROJETIL: PackedScene = preload("res://Assets/Scenes/Player/Violin_Projectile.tscn")

var _falhas: int = 0
var _total: int = 0
var _slot: int = 960000 + OS.get_process_id()
var _jogo: Node3D
var _player: CharacterBody3D
var _ritmo: RitmoTeste
var _objetos: Array[Node] = []


func _ready() -> void:
	_executar.call_deferred()


func _verificar(condicao: bool, mensagem: String) -> void:
	_total += 1
	if not condicao:
		_falhas += 1
		push_error("FALHOU: " + mensagem)


func _perto(atual: float, esperado: float, mensagem: String) -> void:
	_verificar(is_equal_approx(atual, esperado), "%s (atual: %.6f, esperado: %.6f)" % [mensagem, atual, esperado])


func _copias(quantidade: int) -> void:
	var ids: Array[String] = []
	for indice in range(quantidade):
		ids.append("resina_breu")
	Global.save_data["inventory"]["itens"] = ids


func _criar_alvo(posicao: Vector3, hurtboxes: int = 0) -> AlvoTeste:
	var alvo: AlvoTeste = AlvoTeste.new()
	alvo.collision_layer = 0
	alvo.collision_mask = 0
	alvo.add_to_group("inimigos")
	for indice in range(hurtboxes):
		var area: Area3D = Area3D.new()
		area.collision_layer = 1
		area.collision_mask = 0
		area.add_to_group("hurtbox")
		area.set_meta("owner", alvo)
		var forma: CollisionShape3D = CollisionShape3D.new()
		var esfera: SphereShape3D = SphereShape3D.new()
		esfera.radius = 0.35
		forma.shape = esfera
		area.add_child(forma)
		alvo.add_child(area)
	_jogo.add_child(alvo)
	alvo.position = posicao
	_objetos.append(alvo)
	return alvo


func _criar_projetil(fisica_automatica: bool = false) -> Area3D:
	var projetil: Area3D = PROJETIL.instantiate()
	projetil.direcao = Vector3.FORWARD * -1.0
	projetil.velocidade = 4.0
	projetil.alcance = 100.0
	projetil.atacante = _player
	projetil.weapon_data = Global.save_data["weapons"]["violino"].duplicate(true)
	projetil.dano = 17.0
	projetil.configurar_resina(InventarioManager.obter_efeito_resina())
	if not fisica_automatica:
		projetil.collision_layer = 0
		projetil.collision_mask = 0
	_jogo.add_child(projetil)
	projetil.position = Vector3(0, 0.6, 0)
	projetil.set_physics_process(fisica_automatica)
	_objetos.append(projetil)
	return projetil


func _sincronizar() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame


func _esperar(tempo: float, durante_pausa: bool = false) -> void:
	await get_tree().create_timer(tempo, durante_pausa).timeout


func _limpar() -> void:
	for objeto in _objetos:
		if is_instance_valid(objeto):
			objeto.queue_free()
	_objetos.clear()
	_player.position = Vector3.ZERO
	_player.weapon_point.rotation = Vector3.ZERO
	_player.ataque_em_recarga = false
	Global.save_data["weapons"]["ativa"] = "violino"
	Global.save_data["melhorias"]["finesse"] = 0
	Global.save_data["player"]["municao"]["atual"] = 100.0
	await _sincronizar()


func _executar() -> void:
	if FileAccess.file_exists(SaveManager.get_save_path(_slot)) or DirAccess.dir_exists_absolute(SaveManager.get_save_path(_slot)):
		push_error("O slot temporário já existe; nenhum save foi alterado.")
		get_tree().quit(1)
		return
	var dados_anteriores: Dictionary = Global.save_data.duplicate(true)
	var slot_anterior: int = Global.current_slot
	var tempo_anterior: float = Global.tempo_jogo
	var contando_anterior: bool = Global.contando_tempo
	var kills_anteriores: float = Global.inimigos_mortos
	Global.resetar_save_data()
	Global.current_slot = -1
	_jogo = Node3D.new()
	get_tree().root.add_child(_jogo)
	get_tree().current_scene = _jogo
	_ritmo = RitmoTeste.new()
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
	_player = load("res://Assets/Scenes/Player/Sonata-Player3d.tscn").instantiate()
	_jogo.add_child(_player)
	_player.set_process(false)
	_player.set_physics_process(false)
	_player.set_process_input(false)
	Global.contando_tempo = false
	await _limpar()
	_verificar_configuracao()
	await _verificar_disparo_real()
	await _verificar_curva_e_prazo()
	await _verificar_alvos()
	await _verificar_pausa()
	await _verificar_colisoes()
	_verificar_compra_e_save()
	await _verificar_catalogo_e_descricao()
	Global.resetar_save_data()
	_perto(float(InventarioManager.obter_efeito_resina()["duracao"]), 0.0, "Nova partida remove a perseguição.")
	_jogo.queue_free()
	await get_tree().process_frame
	DirAccess.remove_absolute(SaveManager.get_save_path(_slot))
	Global.save_data = dados_anteriores
	Global.current_slot = slot_anterior
	Global.tempo_jogo = tempo_anterior
	Global.contando_tempo = contando_anterior
	Global.inimigos_mortos = kills_anteriores
	print("Resina de Breu: %d verificações, %d falhas." % [_total, _falhas])
	get_tree().quit(0 if _falhas == 0 else 1)


func _verificar_configuracao() -> void:
	_copias(0)
	_perto(float(InventarioManager.obter_efeito_resina()["duracao"]), 0.0, "Sem cópias, projétil não recebe perseguição.")
	for quantidade in [1, 2, 3, 6, 100]:
		_copias(quantidade)
		var efeito: Dictionary = InventarioManager.obter_efeito_resina()
		_perto(float(efeito["duracao"]), 0.5 + (quantidade - 1) * 0.2, "Duração cresce 0,2 s por cópia extra: %d." % quantidade)
		_perto(float(efeito["curva_graus_por_segundo"]), 90.0, "Cópias não aumentam a força da curva: %d." % quantidade)


func _verificar_disparo_real() -> void:
	_copias(0)
	Global.save_data["melhorias"]["finesse"] = 4
	var arma: Dictionary = Global.save_data["weapons"]["violino"]
	var antes: Dictionary = arma.duplicate(true)
	_player.disparar_violino(arma, {"critico": false, "multiplicador": 1.0})
	var projetil: Area3D = _jogo.get_child(_jogo.get_child_count() - 1) as Area3D
	_objetos.append(projetil)
	projetil.set_physics_process(false)
	_verificar(not projetil.habilidade_teleguiada_ativa, "Finesse sozinha não concede a Resina.")
	_perto(projetil.alcance, float(arma["projetil"]["alcance"]) + 0.12, "Disparo preserva o bônus de alcance da Finesse.")
	_perto(projetil.dano, float(arma["dano"]["unico"]) * 2.2, "Disparo preserva o bônus de dano da Finesse.")
	_perto(projetil.velocidade, float(arma["projetil"]["velocidade"]), "Resina não altera a velocidade do Violino.")
	_verificar(arma == antes, "Disparo não altera os dados-base da arma.")
	await _limpar()
	_copias(2)
	Global.save_data["melhorias"]["finesse"] = 2
	var consultas: int = _ritmo.consultas
	var folego: float = Global.save_data["player"]["municao"]["atual"]
	_player.atacar()
	projetil = _jogo.get_child(_jogo.get_child_count() - 1) as Area3D
	_objetos.append(projetil)
	projetil.set_physics_process(false)
	_verificar(projetil.habilidade_teleguiada_ativa, "Ataque real do Violino ativa a perseguição com o item.")
	_perto(projetil._tempo_perseguicao_restante, 0.7, "Duas cópias configuram 0,7 s no disparo.")
	_perto(projetil.dano, float(arma["dano"]["critico"]) * 1.25 * 1.6, "Resina preserva crítico, ritmo e melhorias no dano.")
	_perto(projetil.alcance, float(arma["projetil"]["alcance"]) + 0.06, "Resina mantém o alcance calculado no disparo.")
	_verificar(_ritmo.consultas == consultas + 1, "Resina não avalia outra nota.")
	_perto(float(Global.save_data["player"]["municao"]["atual"]), folego, "Resina não gasta fôlego extra.")
	_verificar(_player.ataque_em_recarga, "Resina mantém a recarga normal do Violino.")
	_copias(100)
	projetil._physics_process(0.1)
	_perto(projetil._tempo_perseguicao_restante, 0.6, "Projétil conserva as cópias do disparo mesmo após mudar o inventário.")
	Global.save_data["weapons"]["ativa"] = "trompete"
	projetil._physics_process(0.1)
	_verificar(projetil.habilidade_teleguiada_ativa, "Trocar de arma não encerra um tiro já disparado.")
	await _esperar(0.55)
	await _limpar()


func _verificar_curva_e_prazo() -> void:
	_copias(1)
	var alvo: AlvoTeste = _criar_alvo(Vector3(10, 0.6, 0))
	var projetil: Area3D = _criar_projetil()
	var inicio: Vector3 = projetil.global_position
	projetil._physics_process(0.1)
	_perto(rad_to_deg(Vector3.BACK.angle_to(projetil.direcao)), 9.0, "Curva é limitada a nove graus em 0,1 s, sem mirar instantaneamente.")
	_perto(projetil.direcao.length(), 1.0, "Curva preserva a direção normalizada.")
	_perto(projetil.global_position.distance_to(inicio), 0.4, "Curva mantém a velocidade de deslocamento.")
	_perto(projetil.global_position.y, inicio.y, "Perseguição permanece no plano horizontal.")
	_perto(projetil.distancia_percorrida, 0.4, "Alcance contabiliza a distância percorrida durante a curva.")
	_verificar(projetil.sprite_flecha.global_basis.is_finite(), "Orientação visual é atualizada sem valores inválidos.")
	projetil._physics_process(0.35)
	var direcao: Vector3 = projetil.direcao
	projetil._physics_process(0.2)
	_perto(rad_to_deg(direcao.angle_to(projetil.direcao)), 4.5, "Último passo usa só os 0,05 s restantes da perseguição.")
	_verificar(not projetil.habilidade_teleguiada_ativa and projetil.alvo == null, "Perseguição desliga ao completar 0,5 s.")
	direcao = projetil.direcao
	alvo.position = Vector3(-10, 0.6, -10)
	projetil._physics_process(0.2)
	_verificar(projetil.direcao.is_equal_approx(direcao), "Após o prazo, tiro segue reto apesar de o alvo mudar de posição.")
	projetil.alcance = projetil.distancia_percorrida + 0.1
	projetil._physics_process(0.05)
	_verificar(projetil.is_queued_for_deletion(), "Perseguição não permite ultrapassar o alcance normal.")
	await _limpar()
	_copias(0)
	_criar_alvo(Vector3(10, 0.6, 0))
	projetil = _criar_projetil()
	projetil._physics_process(0.2)
	_verificar(projetil.direcao.is_equal_approx(Vector3.BACK), "Sem Resina, tiro segue reto mesmo com alvo disponível.")
	await _limpar()
	_copias(1)
	projetil = _criar_projetil()
	projetil._physics_process(0.3)
	_perto(projetil._tempo_perseguicao_restante, 0.2, "Tempo corre também quando não há alvo.")
	_criar_alvo(Vector3(10, 0.6, 0))
	projetil._physics_process(0.1)
	_verificar(projetil.direcao.x > 0.0, "Alvo novo pode ser adquirido dentro da janela restante.")
	projetil._physics_process(0.11)
	direcao = projetil.direcao
	projetil._physics_process(0.1)
	_verificar(not projetil.habilidade_teleguiada_ativa and projetil.direcao.is_equal_approx(direcao), "Adquirir alvo depois não reinicia os 0,5 s.")
	await _limpar()
	_copias(1)
	_criar_alvo(Vector3(10, 0.6, 0))
	var lento: Area3D = _criar_projetil()
	var rapido: Area3D = _criar_projetil()
	lento.velocidade = 0.0
	rapido.velocidade = 0.0
	for indice in range(5):
		lento._physics_process(0.1)
	for indice in range(50):
		rapido._physics_process(0.01)
	_verificar(lento.direcao.is_equal_approx(rapido.direcao), "Limite angular produz a mesma curva com frequências físicas diferentes.")
	_perto(rad_to_deg(Vector3.BACK.angle_to(rapido.direcao)), 45.0, "Primeira cópia gira no máximo 45 graus em 0,5 s a 90 graus/s.")
	await _limpar()


func _verificar_alvos() -> void:
	_copias(1)
	var distante: AlvoTeste = _criar_alvo(Vector3(10, 0.6, 10))
	var perto: AlvoTeste = _criar_alvo(Vector3(2, 0.6, 4))
	var morto: AlvoTeste = _criar_alvo(Vector3(0.1, 0.6, 0))
	morto.morto = true
	var sem_vida: AlvoTeste = _criar_alvo(Vector3(0.2, 0.6, 0))
	sem_vida.vida = 0.0
	var removido: AlvoTeste = _criar_alvo(Vector3(0.3, 0.6, 0))
	removido.queue_free()
	var nao_3d: Node = Node.new()
	nao_3d.add_to_group("inimigos")
	_jogo.add_child(nao_3d)
	_objetos.append(nao_3d)
	_player.add_to_group("inimigos")
	var projetil: Area3D = _criar_projetil()
	projetil._physics_process(0.01)
	_verificar(projetil.alvo == perto, "Seleciona o mais próximo e ignora mortos, vida zero, remoção, nós não 3D e atacante.")
	_player.remove_from_group("inimigos")
	distante.position = Vector3(0.5, 0.6, 0.5)
	projetil._physics_process(0.01)
	_verificar(projetil.alvo == distante, "Reavalia o mais próximo quando outro inimigo se aproxima.")
	distante.morto = true
	projetil._physics_process(0.01)
	_verificar(projetil.alvo == perto, "Morte do alvo transfere a perseguição para outro inimigo vivo.")
	perto.free()
	projetil._physics_process(0.01)
	_verificar(projetil.alvo == null, "Remover o alvo da árvore não causa acesso a instância inválida.")
	var fora: AlvoTeste = _criar_alvo(Vector3(100, 0.6, 100))
	projetil._physics_process(0.01)
	_verificar(projetil.alvo == null, "Não procura além da distância de busca do projétil.")
	fora.position = projetil.position + Vector3(0, 0, -2)
	projetil._physics_process(0.1)
	_verificar(projetil.direcao.is_finite() and is_equal_approx(projetil.direcao.length(), 1.0), "Alvo atrás do tiro não zera a direção nem produz salto de mira.")
	fora.position = projetil.position
	projetil._physics_process(0.01)
	_verificar(projetil.direcao.is_finite(), "Alvo na posição exata do tiro não causa direção inválida.")
	await _limpar()


func _verificar_pausa() -> void:
	_copias(1)
	_criar_alvo(Vector3(10, 0.6, 10))
	var projetil: Area3D = _criar_projetil(true)
	await _esperar(0.1)
	get_tree().paused = true
	var posicao: Vector3 = projetil.position
	var direcao: Vector3 = projetil.direcao
	var restante: float = projetil._tempo_perseguicao_restante
	await _esperar(0.25, true)
	_verificar(projetil.position.is_equal_approx(posicao) and projetil.direcao.is_equal_approx(direcao), "Pausa congela movimento e curva.")
	_perto(projetil._tempo_perseguicao_restante, restante, "Pausa não consome a janela de perseguição.")
	get_tree().paused = false
	await _esperar(0.1)
	_verificar(projetil._tempo_perseguicao_restante < restante and not projetil.position.is_equal_approx(posicao), "Retomar continua a perseguição pelo tempo restante.")
	await _limpar()


func _verificar_colisoes() -> void:
	_copias(1)
	var alvo: AlvoTeste = _criar_alvo(Vector3(0.25, 0.6, 2.5), 2)
	var projetil: Area3D = _criar_projetil(true)
	projetil.velocidade = 12.0
	await _esperar(0.4)
	_verificar(alvo.acertos == 1, "Projétil com Resina atinge um inimigo com física real uma única vez, mesmo com duas hurtboxes.")
	_perto(alvo.ultimo_dano, 17.0, "Acerto mantém o dano original do projétil.")
	_verificar(alvo.ultima_origem == _player and not is_instance_valid(projetil), "Acerto mantém a autoria e destrói o projétil.")
	await _limpar()
	var parede: StaticBody3D = StaticBody3D.new()
	var colisao: CollisionShape3D = CollisionShape3D.new()
	var caixa: BoxShape3D = BoxShape3D.new()
	caixa.size = Vector3(4, 2, 0.3)
	colisao.shape = caixa
	parede.add_child(colisao)
	_jogo.add_child(parede)
	parede.position = Vector3(0, 0.6, 1.5)
	_objetos.append(parede)
	alvo = _criar_alvo(Vector3(0, 0.6, 3), 1)
	projetil = _criar_projetil(true)
	projetil.velocidade = 8.0
	await _esperar(0.4)
	_verificar(not is_instance_valid(projetil) and alvo.acertos == 0, "Resina não permite atravessar paredes para atingir o alvo.")
	await _limpar()
	projetil = _criar_projetil()
	var sem_dono: Area3D = Area3D.new()
	sem_dono.add_to_group("hurtbox")
	_jogo.add_child(sem_dono)
	_objetos.append(sem_dono)
	projetil._on_area_entered(sem_dono)
	projetil._on_area_entered(_player.get_node("Hurtbox"))
	_verificar(not projetil.is_queued_for_deletion(), "Hurtbox sem dono e áreas do próprio player são ignoradas sem erro.")
	await _limpar()


func _verificar_compra_e_save() -> void:
	Global.resetar_save_data()
	Global.current_slot = -1
	Global.save_data["run"]["seed"] = 123456789
	Global.save_data["run"]["dinheiro"] = 100
	Global.save_data["run"]["lojas"][InventarioManager.obter_chave_loja()] = {"ids": ["resina_breu"], "comprados": []}
	var saldo: int = ProgressionManager.obter_dinheiro()
	var item: ItemLoja = InventarioManager.CATALOGO.obter_item(&"resina_breu")
	var resultado: int = InventarioManager.comprar_item(InventarioManager.obter_chave_loja(), &"resina_breu")
	_verificar(resultado == InventarioManager.ResultadoCompra.SUCESSO, "Compra da Resina usa a transação existente.")
	_verificar(ProgressionManager.obter_dinheiro() == saldo - item.preco, "Compra desconta o preço correto.")
	_perto(float(InventarioManager.obter_efeito_resina()["duracao"]), 0.5, "Compra ativa a Resina imediatamente nos próximos disparos.")
	Global.save_data["inventory"]["itens"].append_array(["resina_breu", "vela_dourada", "manto_adagas", "bocal_ouro", "parche_alta_qualidade"])
	_verificar(SaveManager.salvar(_slot), "Save guarda a Resina junto aos outros itens.")
	Global.resetar_save_data()
	_verificar(SaveManager.carregar(_slot), "Save com a Resina pode ser carregado.")
	Global.contando_tempo = false
	_perto(float(InventarioManager.obter_efeito_resina()["duracao"]), 0.7, "Load restaura a perseguição de duas cópias.")
	_perto(InventarioManager.obter_multiplicador_cura(), 1.05, "Resina preserva o bônus da Vela.")
	_perto(InventarioManager.obter_dano_dash(), 25.0, "Resina preserva o Manto.")
	_perto(float(InventarioManager.obter_efeito_bocal()["duracao"]), 0.3, "Resina preserva o Bocal.")
	_perto(float(InventarioManager.obter_efeito_parche()["multiplicador_dano"]), 0.7, "Resina preserva o Parche.")
	Global.current_slot = -1


func _verificar_catalogo_e_descricao() -> void:
	var item: ItemLoja = InventarioManager.CATALOGO.obter_item(&"resina_breu")
	var texto: String = item.obter_descricao_efeitos()
	_verificar(texto.contains("0,50 s") and texto.contains("0,20 s"), "Descrição informa duração e aumento por cópia reais.")
	var duracao: float = item.duracao_perseguicao_violino
	var extra: float = item.duracao_perseguicao_por_copia_extra
	var curva: float = item.curva_violino_graus_por_segundo
	item.duracao_perseguicao_violino = 0.8
	item.duracao_perseguicao_por_copia_extra = 0.3
	item.curva_violino_graus_por_segundo = 45.0
	_copias(2)
	_perto(float(InventarioManager.obter_efeito_resina()["duracao"]), 1.1, "Valores customizados do catálogo atualizam o tempo do efeito.")
	_perto(float(InventarioManager.obter_efeito_resina()["curva_graus_por_segundo"]), 45.0, "Força da curva pode ser customizada no catálogo.")
	_verificar(item.obter_descricao_efeitos().contains("0,80 s") and item.obter_descricao_efeitos().contains("0,30 s"), "Descrição acompanha duração e cópias customizadas.")
	item.duracao_perseguicao_violino = duracao
	item.duracao_perseguicao_por_copia_extra = extra
	item.curva_violino_graus_por_segundo = curva
	Global.save_data["run"]["andar"]["numero"] += 1
	Global.save_data["run"]["lojas"][InventarioManager.obter_chave_loja()] = {"ids": ["resina_breu"], "comprados": []}
	var tela: CanvasLayer = load("res://Assets/Scenes/Loja/TelaLoja.tscn").instantiate()
	_jogo.add_child(tela)
	_verificar(tela.abrir(), "Loja abre para inspecionar a Resina.")
	var indice: int = tela.obter_itens_expostos().find(item)
	_verificar(indice >= 0, "Loja de teste oferece a Resina.")
	if indice >= 0:
		tela._inspecionar_item(indice)
	await get_tree().process_frame
	await get_tree().process_frame
	_verificar(tela.descricao_label.text.contains("0,50 s") and tela.descricao_label.text.contains("0,20 s"), "Loja exibe os valores reais da Resina.")
	_verificar(tela.descricao_label.get_minimum_size().y <= tela.descricao_label.size.y, "Descrição completa da Resina cabe no balão.")
	tela.fechar()
	await get_tree().process_frame
