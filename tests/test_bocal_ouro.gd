extends Node
## Executar: godot --headless --path . res://tests/test_bocal_ouro.tscn

class AlvoTeste extends CharacterBody3D:
	var vida: float = 1000.0
	var morto: bool = false
	var invulneravel: bool = false
	var acertos: int = 0
	var speed: float = 3.0
	var atacando: bool = false
	func receive_damage(dano: float, _origem: Node, _arma: Dictionary) -> void:
		if morto or invulneravel or dano <= 0.0:
			return
		vida = maxf(0.0, vida - dano)
		acertos += 1
		morto = vida <= 0.0

var _falhas: int = 0
var _total: int = 0
var _slot: int = 940000 + OS.get_process_id()
var _jogo: Node3D
var _atacante: Node3D
var _hitbox: Area3D
var _alvos: Array[Node] = []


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
		ids.append("bocal_ouro")
	Global.save_data["inventory"]["itens"] = ids


func _arma(tipo: String = "trompete") -> Dictionary:
	return Global.save_data["weapons"][tipo].duplicate(true)


func _criar_alvo(grupo: StringName = &"", quantidade_hurtboxes: int = 1) -> AlvoTeste:
	var alvo: AlvoTeste = AlvoTeste.new()
	alvo.collision_layer = 1
	alvo.collision_mask = 1
	alvo.add_to_group("inimigos")
	if not grupo.is_empty():
		alvo.add_to_group(grupo)
	var colisao: CollisionShape3D = CollisionShape3D.new()
	var caixa: BoxShape3D = BoxShape3D.new()
	caixa.size = Vector3(0.3, 0.4, 0.3)
	colisao.shape = caixa
	alvo.add_child(colisao)
	for indice in range(quantidade_hurtboxes):
		var area: Area3D = Area3D.new()
		area.add_to_group("hurtbox")
		area.set_meta("owner", alvo)
		area.collision_layer = 2
		area.collision_mask = 0
		var forma: CollisionShape3D = CollisionShape3D.new()
		var esfera: SphereShape3D = SphereShape3D.new()
		esfera.radius = 0.1
		forma.shape = esfera
		area.add_child(forma)
		alvo.add_child(area)
	_jogo.add_child(alvo)
	alvo.position = Vector3(2, 0.5, 0)
	_alvos.append(alvo)
	return alvo


func _sincronizar() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame


func _limpar_alvos() -> void:
	for alvo in _alvos:
		if is_instance_valid(alvo):
			alvo.queue_free()
	_alvos.clear()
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
	Global.contando_tempo = false
	_jogo = Node3D.new()
	get_tree().root.add_child(_jogo)
	get_tree().current_scene = _jogo
	_atacante = Node3D.new()
	_atacante.add_to_group("Player3d")
	_jogo.add_child(_atacante)
	_hitbox = Area3D.new()
	_hitbox.collision_layer = 0
	_hitbox.collision_mask = 2
	var colisao: CollisionShape3D = CollisionShape3D.new()
	var esfera: SphereShape3D = SphereShape3D.new()
	esfera.radius = 3.0
	colisao.shape = esfera
	_hitbox.add_child(colisao)
	_atacante.add_child(_hitbox)
	_verificar_configuracao()
	await _verificar_acerto_real()
	await _verificar_papeis()
	await _verificar_movimento_e_tempo()
	await _verificar_parede_e_base()
	_verificar_compra_e_save()
	await _verificar_descricao()
	_verificar_scripts()
	Global.resetar_save_data()
	_perto(float(InventarioManager.obter_efeito_bocal()["recuo"]), 0.0, "Nova partida remove o recuo do Bocal.")
	_jogo.queue_free()
	await get_tree().process_frame
	DirAccess.remove_absolute(SaveManager.get_save_path(_slot))
	Global.save_data = dados_anteriores
	Global.current_slot = slot_anterior
	Global.tempo_jogo = tempo_anterior
	Global.contando_tempo = contando_anterior
	Global.inimigos_mortos = kills_anteriores
	print("Bocal de Ouro: %d verificações, %d falhas." % [_total, _falhas])
	get_tree().quit(0 if _falhas == 0 else 1)


func _verificar_configuracao() -> void:
	_copias(0)
	_perto(float(InventarioManager.obter_efeito_bocal()["recuo"]), 0.0, "Sem cópias, não há bônus de recuo.")
	for quantidade in [1, 2, 3, 18]:
		_copias(quantidade)
		var efeito: Dictionary = InventarioManager.obter_efeito_bocal()
		_perto(float(efeito["recuo"]), 0.5 + (quantidade - 1) * 0.1, "Recuo cresce 0,1 por cópia extra: %d." % quantidade)
		_perto(float(efeito["lentidao_percentual"]), minf(100.0, 15.0 + (quantidade - 1) * 5.0), "Lentidão cresce cinco pontos percentuais: %d." % quantidade)
		_perto(float(efeito["duracao"]), 0.3, "Duração permanece em 0,3 s com %d cópias." % quantidade)
	_copias(100)
	_perto(float(InventarioManager.obter_efeito_bocal()["lentidao_percentual"]), 100.0, "Lentidão não passa de 100% nem inverte o movimento.")


func _verificar_acerto_real() -> void:
	_copias(0)
	var alvo: AlvoTeste = _criar_alvo()
	await _sincronizar()
	CombatManager.attack(_atacante, _hitbox, _arma(), {"critico": false})
	_verificar(alvo.acertos == 1, "Ataque sem Bocal continua causando dano.")
	_perto(alvo.position.x, 2.0, "Sem Bocal, não há deslocamento extra.")
	_perto(BocalOuro.obter_fator_movimento(alvo), 1.0, "Sem Bocal, não há lentidão extra.")
	await _limpar_alvos()
	_copias(1)
	alvo = _criar_alvo(&"", 2)
	await _sincronizar()
	var arma: Dictionary = _arma()
	var antes: Dictionary = arma.duplicate(true)
	CombatManager.attack(_atacante, _hitbox, arma, {"critico": false})
	_verificar(alvo.acertos == 1, "Duas hurtboxes não duplicam o dano ou o efeito do mesmo ataque.")
	_perto(alvo.vida, 1000.0 - float(arma["dano"]["unico"]), "Bocal preserva o dano-base do Trompete.")
	_perto(alvo.position.x, 2.5, "Primeira cópia empurra 0,5 unidades para longe do atacante.")
	_perto(BocalOuro.obter_fator_movimento(alvo), 0.85, "Primeira cópia reduz o movimento em 15%.")
	_verificar(arma == antes, "Acerto não altera os dados-base da arma.")
	await _sincronizar()
	CombatManager.attack(_atacante, _hitbox, arma, {"critico": false})
	_verificar(alvo.acertos == 2, "Outro ataque válido pode acertar novamente o mesmo alvo.")
	_perto(alvo.position.x, 3.0, "Outro ataque aplica um novo recuo de 0,5 unidades.")
	await _limpar_alvos()
	for nome in ["pandeiro", "violino"]:
		alvo = _criar_alvo()
		await _sincronizar()
		CombatManager.attack(_atacante, _hitbox, _arma(nome), {"critico": false})
		_perto(alvo.position.x, 2.0, "Bocal não empurra ataques de " + nome)
		_perto(BocalOuro.obter_fator_movimento(alvo), 1.0, "Bocal não aplica lentidão em ataques de " + nome)
		await _limpar_alvos()
	alvo = _criar_alvo()
	alvo.invulneravel = true
	await _sincronizar()
	CombatManager.attack(_atacante, _hitbox, _arma(), {"critico": false})
	_perto(alvo.position.x, 2.0, "Ataque recusado pela invulnerabilidade não empurra.")
	_perto(BocalOuro.obter_fator_movimento(alvo), 1.0, "Ataque recusado pela invulnerabilidade não aplica lentidão.")
	await _limpar_alvos()
	alvo = _criar_alvo()
	alvo.vida = 1.0
	await _sincronizar()
	CombatManager.attack(_atacante, _hitbox, _arma(), {"critico": false})
	_verificar(alvo.morto, "Acerto letal ainda mata o alvo normalmente.")
	_perto(alvo.position.x, 2.0, "Acerto letal não empurra um alvo morto.")
	await _limpar_alvos()
	alvo = _criar_alvo()
	alvo.remove_from_group("inimigos")
	await _sincronizar()
	CombatManager.attack(_atacante, _hitbox, _arma(), {"critico": false})
	_perto(alvo.position.x, 2.0, "Objetos fora do grupo de inimigos não recebem o recuo do item.")
	_perto(BocalOuro.obter_fator_movimento(alvo), 1.0, "Objetos fora do grupo de inimigos não recebem lentidão.")
	await _limpar_alvos()


func _verificar_papeis() -> void:
	_copias(1)
	var chefe: AlvoTeste = _criar_alvo(&"chefes")
	await _sincronizar()
	CombatManager.attack(_atacante, _hitbox, _arma(), {"critico": false})
	_verificar(chefe.acertos == 1, "Chefe continua recebendo o dano normal do ataque.")
	_perto(chefe.position.x, 2.0, "Chefe é imune ao recuo do Bocal.")
	_perto(BocalOuro.obter_fator_movimento(chefe), 1.0, "Chefe é imune à lentidão do Bocal.")
	await _limpar_alvos()
	var mini: AlvoTeste = _criar_alvo(&"mini_chefes")
	await _sincronizar()
	CombatManager.attack(_atacante, _hitbox, _arma(), {"critico": false})
	_perto(mini.position.x, 2.25, "Mini-chefe recebe metade do recuo: 0,25.")
	_perto(BocalOuro.obter_fator_movimento(mini), 0.925, "Mini-chefe recebe metade da lentidão: 7,5%.")
	await get_tree().create_timer(0.33).timeout
	_perto(BocalOuro.obter_fator_movimento(mini), 1.0, "Mini-chefe mantém duração fixa de 0,3 s.")
	await _limpar_alvos()
	_copias(2)
	mini = _criar_alvo(&"mini_chefes")
	BocalOuro.aplicar(_atacante, mini, _arma())
	_perto(mini.position.x, 2.3, "Duas cópias aplicam metade de 0,6 no mini-chefe.")
	_perto(BocalOuro.obter_fator_movimento(mini), 0.9, "Duas cópias aplicam metade de 20% no mini-chefe.")
	await _limpar_alvos()


func _verificar_movimento_e_tempo() -> void:
	_copias(1)
	var alvo: AlvoTeste = _criar_alvo()
	BocalOuro.aplicar(_atacante, alvo, _arma())
	alvo.velocity = Vector3(3, -1, 0)
	var inicio: Vector3 = alvo.global_position
	for indice in range(5):
		await get_tree().physics_frame
		BocalOuro.mover(alvo)
	_perto(alvo.position.x - inicio.x, 3.0 * 0.85 * 5.0 / Engine.physics_ticks_per_second, "Lentidão mantém 15%, sem acumular novamente a cada quadro.")
	_perto(alvo.velocity.x, 3.0, "Movimento preserva a velocidade desejada da IA.")
	_perto(alvo.velocity.y, -1.0, "Lentidão preserva o movimento vertical.")
	_perto(alvo.speed, 3.0, "Lentidão não altera a velocidade-base do inimigo.")
	await get_tree().create_timer(0.33).timeout
	_perto(BocalOuro.obter_fator_movimento(alvo), 1.0, "Efeito expira e restaura o movimento normal.")
	BocalOuro.aplicar(_atacante, alvo, _arma())
	await get_tree().create_timer(0.18).timeout
	BocalOuro.aplicar(_atacante, alvo, _arma())
	await get_tree().create_timer(0.18).timeout
	_perto(BocalOuro.obter_fator_movimento(alvo), 0.85, "Novo acerto renova a duração sem multiplicar a lentidão.")
	await get_tree().create_timer(0.16).timeout
	_perto(BocalOuro.obter_fator_movimento(alvo), 1.0, "Duração renovada também termina.")
	BocalOuro.aplicar(_atacante, alvo, _arma())
	get_tree().paused = true
	await get_tree().create_timer(0.35, true).timeout
	_perto(BocalOuro.obter_fator_movimento(alvo), 0.85, "Tempo da lentidão para enquanto a partida está pausada.")
	get_tree().paused = false
	await get_tree().create_timer(0.35).timeout
	_perto(BocalOuro.obter_fator_movimento(alvo), 1.0, "Tempo da lentidão retoma depois da pausa.")
	await _limpar_alvos()
	_copias(100)
	alvo = _criar_alvo()
	BocalOuro.aplicar(_atacante, alvo, _arma())
	var posicao: Vector3 = alvo.position
	alvo.velocity = Vector3(3, 0, 0)
	await get_tree().physics_frame
	BocalOuro.mover(alvo)
	_perto(alvo.position.x, posicao.x, "100% de lentidão imobiliza sem inverter o deslocamento.")
	_perto(alvo.velocity.x, 3.0, "Imobilização não destrói a velocidade desejada.")
	await _limpar_alvos()


func _verificar_parede_e_base() -> void:
	_copias(1)
	var alvo: AlvoTeste = _criar_alvo()
	var parede: StaticBody3D = StaticBody3D.new()
	var colisao: CollisionShape3D = CollisionShape3D.new()
	var caixa: BoxShape3D = BoxShape3D.new()
	caixa.size = Vector3(0.1, 3, 3)
	colisao.shape = caixa
	parede.add_child(colisao)
	_jogo.add_child(parede)
	parede.position = Vector3(2.4, 0.5, 0)
	_alvos.append(parede)
	await _sincronizar()
	BocalOuro.aplicar(_atacante, alvo, _arma())
	_verificar(alvo.position.x > 2.0 and alvo.position.x < 2.3, "Recuo para na parede em vez de atravessá-la.")
	await _limpar_alvos()
	alvo = _criar_alvo()
	var navegacao: NavigationAgent3D = NavigationAgent3D.new()
	navegacao.name = "NavigationAgent3D"
	alvo.add_child(navegacao)
	var ia: EnemyAI = EnemyAI.new()
	_adicionar_ia(ia, alvo)
	var arma: Dictionary = _arma()
	arma["ataque"]["knockback_base"] = 2.0
	CombatManager._aplicar_knockback(_atacante, alvo, arma)
	_perto(ia.knockback_velocity.x, 2.0, "Mecanismo de knockback-base da arma permanece disponível.")
	BocalOuro.aplicar(_atacante, alvo, arma)
	_perto(ia.knockback_velocity.x, 2.0, "Bocal não sobrescreve o knockback-base da arma.")
	await _limpar_alvos()


func _adicionar_ia(ia: EnemyAI, alvo: AlvoTeste) -> void:
	ia.name = "EnemyAI"
	alvo.add_child(ia)
	ia.set_physics_process(false)


func _nova_oferta(andar: int) -> String:
	for numero in range(andar, andar + 200):
		Global.save_data["run"]["andar"]["numero"] = numero
		if InventarioManager.obter_estoque_loja()["ids"].has("bocal_ouro"):
			return InventarioManager.obter_chave_loja()
	_verificar(false, "Uma das lojas deve oferecer o Bocal.")
	return ""


func _verificar_compra_e_save() -> void:
	_copias(0)
	Global.current_slot = _slot
	Global.save_data["run"]["seed"] = 123456789
	Global.save_data["run"]["dinheiro"] = 1000
	var chave: String = _nova_oferta(1)
	_verificar(InventarioManager.comprar_item(chave, &"bocal_ouro") == InventarioManager.ResultadoCompra.SUCESSO, "Bocal pode ser comprado na loja.")
	_perto(float(InventarioManager.obter_efeito_bocal()["recuo"]), 0.5, "Primeira compra ativa o recuo.")
	chave = _nova_oferta(int(Global.save_data["run"]["andar"]["numero"]) + 1)
	_verificar(InventarioManager.comprar_item(chave, &"bocal_ouro") == InventarioManager.ResultadoCompra.SUCESSO, "Outra loja permite obter uma cópia extra.")
	_perto(float(InventarioManager.obter_efeito_bocal()["lentidao_percentual"]), 20.0, "Segunda compra ativa os 20% de lentidão.")
	Global.resetar_save_data()
	_verificar(SaveManager.carregar(_slot), "Save com Bocais pode ser carregado.")
	_verificar(InventarioManager.obter_quantidade(&"bocal_ouro") == 2, "Load restaura as duas cópias.")
	_perto(float(InventarioManager.obter_efeito_bocal()["recuo"]), 0.6, "Load restaura o bônus de recuo.")
	_perto(float(InventarioManager.obter_efeito_bocal()["duracao"]), 0.3, "Load conserva a duração fixa.")
	_copias(1)
	Global.save_data["inventory"]["itens"].append("vela_dourada")
	Global.save_data["inventory"]["itens"].append("manto_adagas")
	_perto(float(InventarioManager.obter_efeito_bocal()["recuo"]), 0.5, "Vela e Manto não alteram a quantidade de Bocais.")
	_perto(InventarioManager.obter_multiplicador_cura(), 1.05, "Vela mantém seu bônus de cura.")
	_perto(InventarioManager.obter_dano_dash(), 25.0, "Manto mantém seu dano.")


func _verificar_descricao() -> void:
	var item: ItemLoja = InventarioManager.CATALOGO.obter_item(&"bocal_ouro")
	var texto: String = item.obter_descricao_efeitos()
	_verificar(texto.contains("15%") and texto.contains("0,30 s") and texto.contains("Chefes"), "Descrição apresenta intensidade, duração e imunidades reais.")
	var recuo: float = item.recuo_trompete
	item.recuo_trompete = 0.75
	_perto(float(InventarioManager.obter_efeito_bocal()["recuo"]), 0.75, "Valor editado no catálogo altera o efeito.")
	_verificar(item.obter_descricao_efeitos().contains("0,75"), "Descrição acompanha o valor editado.")
	item.recuo_trompete = recuo
	_nova_oferta(int(Global.save_data["run"]["andar"]["numero"]) + 1)
	var tela: CanvasLayer = load("res://Assets/Scenes/Loja/TelaLoja.tscn").instantiate()
	_jogo.add_child(tela)
	_verificar(tela.abrir(), "Loja abre com o Bocal configurado.")
	var indice: int = tela.obter_itens_expostos().find(item)
	_verificar(indice >= 0, "Loja de teste oferece o Bocal.")
	if indice >= 0:
		tela._inspecionar_item(indice)
		await get_tree().process_frame
		await get_tree().process_frame
		_verificar(tela.descricao_label.text.contains("15%") and tela.descricao_label.text.contains("0,30 s"), "Loja mostra os parâmetros reais do Bocal.")
		_verificar(tela.descricao_label.get_minimum_size().y <= tela.descricao_label.size.y, "Descrição completa cabe no balão da loja.")
	tela.fechar()
	await get_tree().process_frame


func _verificar_scripts() -> void:
	for caminho in ["carcere/carcere3d-geral.gd", "fantasma/fantasma3d-geral.gd", "toureiro/esqueleto_toureiro3D-geral.gd", "mosqueteiro/esqueleto_mosqueteiro3D-geral.gd", "carcereiro/carcereiro_supremo.gd"]:
		var script: GDScript = load("res://Assets/Scripts/Enemies/3D/" + caminho) as GDScript
		_verificar(script != null and script.can_instantiate(), "Controlador de movimento compila com Bocal: " + caminho)
