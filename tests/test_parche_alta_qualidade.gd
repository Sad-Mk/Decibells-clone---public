extends Node
## Executar: godot --headless --path . res://tests/test_parche_alta_qualidade.tscn

class AlvoTeste extends CharacterBody3D:
	var vida: float = 10000.0
	var morto: bool = false
	var invulneravel: bool = false
	var acertos: Array[Dictionary] = []
	func receive_damage(dano: float, origem: Node, arma: Dictionary) -> void:
		if morto or invulneravel:
			return
		vida -= dano
		acertos.append({"dano": dano, "origem": origem, "tipo": arma.get("tipo", "")})

class RitmoTeste extends Node:
	var consultas: int = 0
	var timing: Dictionary = {"resultado": "good", "critico": false, "multiplicador": 1.0}
	func verificar_timing(_instrumento: StringName) -> Dictionary:
		consultas += 1
		return timing.duplicate(true)

var _falhas: int = 0
var _total: int = 0
var _slot: int = 950000 + OS.get_process_id()
var _jogo: Node3D
var _player: CharacterBody3D
var _ritmo: RitmoTeste
var _alvos: Array[Node] = []
var _inicios: int = 0
var _fins: int = 0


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
		ids.append("parche_alta_qualidade")
	Global.save_data["inventory"]["itens"] = ids


func _ecos() -> Array[Node]:
	var ecos: Array[Node] = []
	for filho in _player.get_children():
		if filho is ParcheAltaQualidade:
			ecos.append(filho)
	return ecos


func _criar_alvo(posicao: Vector3 = Vector3(1, 0.3, 0), hurtboxes: int = 1) -> AlvoTeste:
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
		esfera.radius = 0.1
		forma.shape = esfera
		area.add_child(forma)
		alvo.add_child(area)
	_jogo.add_child(alvo)
	alvo.position = posicao
	_alvos.append(alvo)
	return alvo


func _sincronizar() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame


func _esperar(tempo: float, durante_pausa: bool = false) -> void:
	await get_tree().create_timer(tempo, durante_pausa).timeout


func _limpar() -> void:
	for alvo in _alvos:
		if is_instance_valid(alvo):
			alvo.queue_free()
	_alvos.clear()
	for eco in _ecos():
		eco.queue_free()
	_player.position = Vector3.ZERO
	_player.morto = false
	_player.ataque_em_recarga = false
	Global.save_data["weapons"]["ativa"] = "pandeiro"
	Global.save_data["melhorias"]["ritmo"] = 0
	Global.save_data["player"]["municao"]["atual"] = 100.0
	_ritmo.timing = {"resultado": "good", "critico": false, "multiplicador": 1.0}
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
	_player = load("res://Assets/Scenes/Player/Sonata-Player3d.tscn").instantiate()
	_jogo.add_child(_player)
	_player.set_process(false)
	_player.set_physics_process(false)
	_player.set_process_input(false)
	_player.ataque_iniciado.connect(func(_arma: StringName) -> void: _inicios += 1)
	_player.ataque_finalizado.connect(func() -> void: _fins += 1)
	Global.contando_tempo = false
	await _limpar()
	_verificar_configuracao()
	await _verificar_ataque()
	await _verificar_ondas_sobrepostas()
	await _verificar_dano_capturado()
	await _verificar_alvos_e_alcance()
	await _verificar_pausa_e_cancelamento()
	await _verificar_intervalo_zero()
	_verificar_compra_e_save()
	await _verificar_descricao()
	await _esperar(0.6)
	Global.resetar_save_data()
	_perto(float(InventarioManager.obter_efeito_parche()["multiplicador_dano"]), 0.0, "Nova partida remove o efeito.")
	_jogo.queue_free()
	await get_tree().process_frame
	DirAccess.remove_absolute(SaveManager.get_save_path(_slot))
	Global.save_data = dados_anteriores
	Global.current_slot = slot_anterior
	Global.tempo_jogo = tempo_anterior
	Global.contando_tempo = contando_anterior
	Global.inimigos_mortos = kills_anteriores
	print("Parche de Alta Qualidade: %d verificações, %d falhas." % [_total, _falhas])
	get_tree().quit(0 if _falhas == 0 else 1)


func _verificar_configuracao() -> void:
	_copias(0)
	_perto(float(InventarioManager.obter_efeito_parche()["multiplicador_dano"]), 0.0, "Sem Parche não há segunda onda.")
	for quantidade in [1, 2, 3, 4, 5, 6, 7, 100]:
		_copias(quantidade)
		var efeito: Dictionary = InventarioManager.obter_efeito_parche()
		_perto(float(efeito["multiplicador_dano"]), minf(1.0, 0.70 + (quantidade - 1) * 0.06), "Dano por cópias: %d." % quantidade)
		_perto(float(efeito["intervalo"]), 0.15, "Cópias não mudam o intervalo: %d." % quantidade)
		_perto(float(efeito["multiplicador_raio"]), 0.7, "Cópias não mudam a redução de 30%% do raio: %d." % quantidade)
	_copias(1)
	for instrumento in ["trompete", "violino"]:
		var eco: ParcheAltaQualidade = ParcheAltaQualidade.agendar(_player, _player.pandeiro_hitbox, _player.pandeiro_effect, Global.save_data["weapons"][instrumento], {})
		_verificar(eco == null, "O item não repete ataques de " + instrumento)


func _verificar_ataque() -> void:
	_copias(0)
	var alvo: AlvoTeste = _criar_alvo()
	await _sincronizar()
	_player.atacar()
	_verificar(alvo.acertos.size() == 1 and _ecos().is_empty(), "Sem item, ataque original continua funcionando sozinho.")
	await _esperar(0.6)
	_verificar(alvo.acertos.size() == 1, "Sem item não surge uma repetição atrasada.")
	await _limpar()
	_copias(1)
	alvo = _criar_alvo(Vector3(1, 0.3, 0), 2)
	await _sincronizar()
	var arma_antes: Dictionary = Global.save_data["weapons"]["pandeiro"].duplicate(true)
	var folego: float = Global.save_data["player"]["municao"]["atual"]
	var consultas: int = _ritmo.consultas
	var inicios: int = _inicios
	var fins: int = _fins
	_player.atacar()
	_player.atacar()
	_verificar(_ecos().size() == 1 and alvo.acertos.size() == 1, "Um ataque agenda apenas uma repetição; recarga bloqueia o segundo clique.")
	var eco: ParcheAltaQualidade = _ecos()[0] as ParcheAltaQualidade
	_verificar(not eco._visual.visible and not eco._emitida, "Repetição fica invisível até o intervalo terminar.")
	_verificar(eco._visual != _player.pandeiro_effect and eco._onda != _player.pandeiro_hitbox, "Segunda onda tem visual e hitbox independentes.")
	await _esperar(0.08)
	_verificar(alvo.acertos.size() == 1, "Segunda onda não causa dano antes do intervalo.")
	await _esperar(0.14)
	_verificar(alvo.acertos.size() == 2 and eco._emitida, "Cada onda acerta uma única vez apesar das duas hurtboxes.")
	_perto(float(alvo.acertos[1]["dano"]), float(alvo.acertos[0]["dano"]) * 0.7, "Primeira cópia causa 70% do dano na repetição.")
	_verificar(eco._visual.visible and eco._visual.is_playing(), "Segunda onda toca a animação original do Pandeiro.")
	_verificar(_ritmo.consultas == consultas + 1, "Repetição não consome outra nota nem avalia o ritmo de novo.")
	_verificar(_inicios == inicios + 1 and _fins == fins + 1, "Repetição não dispara outro ataque do player nem outro solo.")
	_perto(float(Global.save_data["player"]["municao"]["atual"]), folego, "Repetição não gasta fôlego.")
	_verificar(_player.ataque_em_recarga, "Segunda onda não libera antecipadamente a recarga original.")
	_verificar(Global.save_data["weapons"]["pandeiro"] == arma_antes, "O item não altera os dados-base da arma.")
	await _esperar(0.4)
	_verificar(not is_instance_valid(eco) and _ecos().is_empty(), "Onda é removida ao terminar a animação.")
	_verificar(not _player.ataque_em_recarga and alvo.acertos.size() == 2, "Recarga termina normalmente e a repetição não produz uma terceira onda.")
	_copias(6)
	_player.atacar()
	await _esperar(0.22)
	_verificar(alvo.acertos.size() == 4, "Seis cópias continuam criando somente uma segunda onda.")
	_perto(float(alvo.acertos[3]["dano"]), float(alvo.acertos[2]["dano"]), "Seis cópias eliminam a penalidade de dano.")
	await _esperar(0.4)
	await _limpar()
	Global.save_data["player"]["municao"]["atual"] = 0.0
	_player.atacar()
	_verificar(_ecos().is_empty() and not _player.ataque_em_recarga, "Ataque sem fôlego não agenda a repetição.")
	await _limpar()
	_ritmo.timing = {"resultado": "miss", "critico": false, "multiplicador": 1.0}
	_player.atacar()
	await _esperar(0.22)
	_perto(float(Global.save_data["player"]["municao"]["atual"]), 90.0, "Um miss perde fôlego só no ataque original.")
	await _esperar(0.4)
	await _limpar()


func _verificar_ondas_sobrepostas() -> void:
	_copias(1)
	var timer: Timer = _ritmo.get_node("SpawnTimer") as Timer
	var intervalo: float = timer.wait_time
	timer.wait_time = 0.12
	var alvo: AlvoTeste = _criar_alvo()
	alvo.add_to_group("chefes")
	var mini: AlvoTeste = _criar_alvo(Vector3(0, 0.3, 1))
	mini.add_to_group("mini_chefes")
	await _sincronizar()
	var consultas: int = _ritmo.consultas
	_player.atacar()
	await _esperar(0.09)
	_player.atacar()
	_verificar(_ecos().size() == 2, "Ataques rápidos mantêm suas duas repetições independentes.")
	await _esperar(0.23)
	_verificar(alvo.acertos.size() == 4, "Dois ataques rápidos causam duas ondas originais e duas repetições no chefe.")
	_verificar(mini.acertos.size() == 4, "Parche também acerta mini-chefes sem redução adicional.")
	_perto(float(alvo.acertos[2]["dano"]), float(alvo.acertos[0]["dano"]) * 0.7, "Primeira repetição sobreposta preserva sua penalidade.")
	_perto(float(alvo.acertos[3]["dano"]), float(alvo.acertos[1]["dano"]) * 0.7, "Segunda repetição sobreposta preserva sua penalidade.")
	_verificar(_ritmo.consultas == consultas + 2, "Ondas sobrepostas continuam consultando somente duas notas.")
	await _esperar(0.4)
	_verificar(_ecos().is_empty(), "Ondas sobrepostas liberam seus nós ao terminar.")
	timer.wait_time = intervalo
	await _limpar()


func _verificar_dano_capturado() -> void:
	_copias(2)
	Global.save_data["melhorias"]["ritmo"] = 2
	_ritmo.timing = {"resultado": "perfect", "critico": true, "multiplicador": 1.25}
	var alvo: AlvoTeste = _criar_alvo()
	await _sincronizar()
	_player.atacar()
	var original: float = float(alvo.acertos[0]["dano"])
	Global.save_data["melhorias"]["ritmo"] = 0
	Global.save_data["weapons"]["ativa"] = "trompete"
	_ritmo.timing = {"resultado": "miss", "critico": false}
	_copias(100)
	await _esperar(0.22)
	_perto(original, float(Global.save_data["weapons"]["pandeiro"]["dano"]["critico"]) * 1.25 * 1.6, "Ataque inclui crítico, ritmo e melhoria da categoria.")
	_verificar(alvo.acertos.size() == 2, "Trocar de arma não cancela a onda já disparada.")
	_perto(float(alvo.acertos[1]["dano"]), original * 0.76, "Repetição conserva dano, ritmo e cópias do disparo original.")
	_verificar(alvo.acertos[1]["tipo"] == "ritmo" and alvo.acertos[1]["origem"] == _player, "Repetição continua sendo um ataque de Pandeiro do mesmo player.")
	_perto(BocalOuro.obter_fator_movimento(alvo), 1.0, "Segunda onda não ativa o Bocal do Trompete.")
	await _esperar(0.4)
	await _limpar()


func _verificar_alvos_e_alcance() -> void:
	_copias(1)
	var dentro: AlvoTeste = _criar_alvo()
	var fora: AlvoTeste = _criar_alvo(Vector3(10, 0.3, 0))
	var invulneravel: AlvoTeste = _criar_alvo(Vector3(0, 0.3, 1))
	var borda: AlvoTeste = _criar_alvo(Vector3(1.9, 0.3, 0))
	await _sincronizar()
	_player.atacar()
	var eco: ParcheAltaQualidade = _ecos()[0] as ParcheAltaQualidade
	var original: CollisionShape3D = _player.colisao_pandeiro
	var copia: CollisionShape3D = eco._onda.get_node("hitbox") as CollisionShape3D
	_verificar(original.shape != copia.shape, "Cada repetição guarda uma cópia própria da forma de alcance.")
	var raio_original: float = (original.shape as SphereShape3D).radius * original.global_basis.get_scale().x
	_perto((copia.shape as SphereShape3D).radius * copia.global_basis.get_scale().x, raio_original * 0.7, "Colisão da repetição tem raio 30% menor.")
	_perto(eco._visual.global_basis.get_scale().x, _player.pandeiro_effect.global_basis.get_scale().x * 0.7, "Sprite da segunda onda acompanha a redução de raio.")
	dentro.position.x = 10.0
	fora.position.x = 1.0
	invulneravel.invulneravel = true
	await _esperar(0.22)
	_verificar(dentro.acertos.size() == 1, "Alvo que saiu da área não recebe a repetição.")
	_verificar(fora.acertos.size() == 1, "Alvo que entrou depois do disparo pode receber a repetição.")
	_verificar(invulneravel.acertos.size() == 1, "Repetição respeita invulnerabilidade recebida depois da primeira onda.")
	_verificar(borda.acertos.size() == 1, "Alvo no anel externo recebe apenas a primeira onda.")
	await _esperar(0.4)
	await _limpar()
	var proximo: AlvoTeste = _criar_alvo(Vector3(10, 0.3, 0))
	await _sincronizar()
	_player.atacar()
	_player.position.x = 10.0
	await _esperar(0.22)
	_verificar(proximo.acertos.size() == 1, "Repetição acompanha Sonata e nasce ao redor de sua posição atual.")
	await _esperar(0.4)
	await _limpar()


func _verificar_pausa_e_cancelamento() -> void:
	_copias(1)
	var alvo: AlvoTeste = _criar_alvo()
	await _sincronizar()
	_player.atacar()
	var eco: ParcheAltaQualidade = _ecos()[0] as ParcheAltaQualidade
	get_tree().paused = true
	await _esperar(0.3, true)
	_verificar(alvo.acertos.size() == 1 and not eco._emitida, "Pausa congela a espera da segunda onda.")
	get_tree().paused = false
	await _esperar(0.22)
	_verificar(alvo.acertos.size() == 2, "Retomar a partida dispara uma única repetição pendente.")
	get_tree().paused = true
	await _esperar(0.4, true)
	_verificar(is_instance_valid(eco), "Pausa também congela a duração visual da repetição.")
	get_tree().paused = false
	await _esperar(0.4)
	_verificar(not is_instance_valid(eco), "Visual é removido depois de retomar e completar a animação.")
	await _limpar()
	alvo = _criar_alvo()
	await _sincronizar()
	_player.atacar()
	_player.morto = true
	await _esperar(0.22)
	_verificar(alvo.acertos.size() == 1 and _ecos().is_empty(), "Morte cancela a repetição pendente.")
	_verificar(ParcheAltaQualidade.agendar(_player, _player.pandeiro_hitbox, _player.pandeiro_effect, Global.save_data["weapons"]["pandeiro"], {}) == null, "Player morto não agenda novas repetições.")
	await _esperar(0.4)
	await _limpar()
	var descartavel: CharacterBody3D = load("res://Assets/Scenes/Player/Sonata-Player3d.tscn").instantiate()
	_jogo.add_child(descartavel)
	descartavel.set_process(false)
	descartavel.set_physics_process(false)
	eco = ParcheAltaQualidade.agendar(descartavel, descartavel.pandeiro_hitbox, descartavel.pandeiro_effect, Global.save_data["weapons"]["pandeiro"], {})
	descartavel.queue_free()
	await _esperar(0.22)
	_verificar(not is_instance_valid(eco), "Remover o player ou trocar a cena libera suas repetições pendentes.")
	Global.contando_tempo = false


func _verificar_intervalo_zero() -> void:
	_copias(1)
	var item: ItemLoja = InventarioManager.CATALOGO.obter_item(&"parche_alta_qualidade")
	var intervalo: float = item.intervalo_onda_pandeiro
	item.intervalo_onda_pandeiro = 0.0
	var alvo: AlvoTeste = _criar_alvo()
	await _sincronizar()
	_player.atacar()
	await _esperar(0.12)
	_verificar(alvo.acertos.size() == 2, "Intervalo zero ainda espera a física registrar a área e não perde o acerto.")
	item.intervalo_onda_pandeiro = intervalo
	await _esperar(0.5)
	await _limpar()


func _verificar_compra_e_save() -> void:
	Global.resetar_save_data()
	Global.current_slot = -1
	Global.save_data["run"]["seed"] = 123456789
	Global.save_data["run"]["dinheiro"] = 100
	Global.save_data["run"]["lojas"][InventarioManager.obter_chave_loja()] = {"ids": ["parche_alta_qualidade"], "comprados": []}
	var saldo: int = ProgressionManager.obter_dinheiro()
	var item: ItemLoja = InventarioManager.CATALOGO.obter_item(&"parche_alta_qualidade")
	var resultado: int = InventarioManager.comprar_item(InventarioManager.obter_chave_loja(), &"parche_alta_qualidade")
	_verificar(resultado == InventarioManager.ResultadoCompra.SUCESSO, "Compra do Parche utiliza a transação existente.")
	_verificar(ProgressionManager.obter_dinheiro() == saldo - item.preco, "Compra desconta o preço do catálogo.")
	_perto(float(InventarioManager.obter_efeito_parche()["multiplicador_dano"]), 0.7, "Comprar ativa o efeito imediatamente.")
	Global.save_data["inventory"]["itens"].append("parche_alta_qualidade")
	Global.save_data["inventory"]["itens"].append("vela_dourada")
	Global.save_data["inventory"]["itens"].append("manto_adagas")
	Global.save_data["inventory"]["itens"].append("bocal_ouro")
	_verificar(SaveManager.salvar(_slot), "Save guarda as cópias do Parche junto aos demais itens.")
	Global.resetar_save_data()
	_verificar(SaveManager.carregar(_slot), "Save com o Parche pode ser carregado.")
	Global.contando_tempo = false
	_perto(float(InventarioManager.obter_efeito_parche()["multiplicador_dano"]), 0.76, "Load restaura o efeito de duas cópias.")
	_perto(InventarioManager.obter_multiplicador_cura(), 1.05, "Parche mantém o bônus da Vela.")
	_perto(InventarioManager.obter_dano_dash(), 25.0, "Parche mantém o dano do Manto.")
	_perto(float(InventarioManager.obter_efeito_bocal()["duracao"]), 0.3, "Parche mantém a duração do Bocal.")
	Global.current_slot = -1


func _verificar_descricao() -> void:
	var item: ItemLoja = InventarioManager.CATALOGO.obter_item(&"parche_alta_qualidade")
	var descricao: String = item.obter_descricao_efeitos()
	_verificar(descricao.contains("30%") and descricao.contains("6 pontos") and descricao.contains("0,15 s") and descricao.contains("100%"), "Descrição da loja informa valores, intervalo e limite reais.")
	var reducao: float = item.reducao_dano_onda_percentual
	var ganho: float = item.reducao_penalidade_onda_por_copia
	var intervalo: float = item.intervalo_onda_pandeiro
	item.reducao_dano_onda_percentual = 40.0
	item.reducao_penalidade_onda_por_copia = 10.0
	item.intervalo_onda_pandeiro = 0.25
	_copias(2)
	_perto(float(InventarioManager.obter_efeito_parche()["multiplicador_dano"]), 0.7, "Alterar parâmetros do catálogo atualiza o efeito.")
	_perto(float(InventarioManager.obter_efeito_parche()["intervalo"]), 0.25, "Intervalo pode ser customizado no catálogo.")
	_verificar(item.obter_descricao_efeitos().contains("40%") and item.obter_descricao_efeitos().contains("10 pontos") and item.obter_descricao_efeitos().contains("0,25 s"), "Descrição acompanha os valores customizados.")
	item.repetir_onda_pandeiro = false
	_perto(float(InventarioManager.obter_efeito_parche()["multiplicador_dano"]), 0.0, "Cadastro permite desativar a repetição.")
	item.repetir_onda_pandeiro = true
	item.reducao_dano_onda_percentual = reducao
	item.reducao_penalidade_onda_por_copia = ganho
	item.intervalo_onda_pandeiro = intervalo
	Global.save_data["run"]["andar"]["numero"] += 1
	Global.save_data["run"]["lojas"][InventarioManager.obter_chave_loja()] = {"ids": ["parche_alta_qualidade"], "comprados": []}
	var tela: CanvasLayer = load("res://Assets/Scenes/Loja/TelaLoja.tscn").instantiate()
	_jogo.add_child(tela)
	_verificar(tela.abrir(), "Loja abre para inspecionar o Parche.")
	var indice: int = tela.obter_itens_expostos().find(item)
	_verificar(indice >= 0, "Loja de teste oferece o Parche.")
	if indice >= 0:
		tela._inspecionar_item(indice)
	await get_tree().process_frame
	await get_tree().process_frame
	var label: Label = tela.descricao_label
	_verificar(label.text.contains("30%") and label.text.contains("0,15 s"), "Loja exibe a descrição real do Parche.")
	_verificar(label.get_minimum_size().y <= label.size.y, "Texto do Parche cabe no balão da loja.")
	tela.fechar()
	await get_tree().process_frame
