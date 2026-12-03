extends Node
## Executar: godot --headless --path . res://tests/test_vela_dourada.tscn

var _total: int = 0
var _falhas: int = 0
var _slot_teste: int = 920000 + OS.get_process_id()
var _proximo_andar: int = 1
var _sinais: int = 0
var _jogo: Node3D
var _player: CharacterBody3D


func _ready() -> void:
	_executar.call_deferred()


func _verificar(condicao: bool, mensagem: String) -> void:
	_total += 1
	if not condicao:
		_falhas += 1
		push_error("FALHOU: " + mensagem)


func _perto(atual: float, esperado: float, mensagem: String) -> void:
	_verificar(is_equal_approx(atual, esperado), "%s (atual: %.6f, esperado: %.6f)" % [mensagem, atual, esperado])


func _oferta_nova() -> String:
	for tentativa in range(200):
		Global.save_data["run"]["andar"]["numero"] = _proximo_andar
		_proximo_andar += 1
		var estoque: Dictionary = InventarioManager.obter_estoque_loja()
		if estoque["ids"].has("vela_dourada"):
			return InventarioManager.obter_chave_loja()
	_verificar(false, "Uma das lojas sorteadas precisa oferecer a Vela.")
	return ""


func _ao_inventario_alterado() -> void:
	_sinais += 1


func _executar() -> void:
	var caminho: String = SaveManager.get_save_path(_slot_teste)
	if FileAccess.file_exists(caminho) or DirAccess.dir_exists_absolute(caminho):
		push_error("O slot temporário já existe; nenhum save foi alterado.")
		get_tree().quit(1)
		return
	var dados_anteriores: Dictionary = Global.save_data.duplicate(true)
	var slot_anterior: int = Global.current_slot
	var tempo_anterior: float = Global.tempo_jogo
	var contando_anterior: bool = Global.contando_tempo
	var kills_anteriores: float = Global.inimigos_mortos
	Global.resetar_save_data()
	Global.current_slot = _slot_teste
	Global.contando_tempo = false
	Global.save_data["run"]["seed"] = 123456789
	Global.save_data["run"]["dinheiro"] = 10000
	Global.save_data["player"]["vida"]["max"] = 100.0
	Global.save_data["player"]["vida"]["atual"] = 40.0
	var vida_base: float = Global.save_data["player"]["vida"]["maxBase"]
	var vela: ItemLoja = InventarioManager.CATALOGO.obter_item(&"vela_dourada")
	_verificar(vela != null, "A Vela está no catálogo compartilhado.")
	_perto(vela.cura_ao_comprar, 30.0, "A cura configurada é de 30 HP.")
	_perto(vela.bonus_cura_recebida_percentual, 5.0, "O bônus configurado é de 5% por cópia.")
	_perto(InventarioManager.obter_multiplicador_cura(), 1.0, "Sem Velas, a cura mantém o valor original.")
	_verificar(InventarioManager.obter_quantidade(&"vela_dourada") == 0, "Nova partida começa sem Velas.")
	InventarioManager.inventario_alterado.connect(_ao_inventario_alterado)
	var chave: String = _oferta_nova()
	var saldo: int = ProgressionManager.obter_dinheiro()
	_verificar(InventarioManager.comprar_item(chave, &"vela_dourada") == InventarioManager.ResultadoCompra.SUCESSO, "Compra da primeira Vela conclui.")
	_perto(Global.save_data["player"]["vida"]["atual"], 70.0, "A compra restaura exatamente 30 HP.")
	_verificar(ProgressionManager.obter_dinheiro() == saldo - vela.preco, "Compra cobra o preço do catálogo.")
	_verificar(InventarioManager.obter_quantidade(&"vela_dourada") == 1, "Primeira cópia entra no inventário.")
	_perto(InventarioManager.obter_multiplicador_cura(), 1.05, "Primeira Vela concede 5% de cura adicional.")
	_verificar(_sinais == 1, "Compra notifica o inventário uma vez.")
	_verificar(InventarioManager.comprar_item(chave, &"vela_dourada") == InventarioManager.ResultadoCompra.JA_VENDIDO, "Clique repetido continua bloqueado.")
	_perto(Global.save_data["player"]["vida"]["atual"], 70.0, "Clique repetido não repete a cura.")
	_verificar(SaveManager.carregar(_slot_teste), "A primeira compra pode ser carregada.")
	_perto(Global.save_data["player"]["vida"]["atual"], 70.0, "Carregar mantém a cura salva, sem aplicá-la novamente.")
	_perto(InventarioManager.obter_multiplicador_cura(), 1.05, "Bônus é reconstruído do inventário salvo.")

	_jogo = Node3D.new()
	get_tree().root.add_child(_jogo)
	get_tree().current_scene = _jogo
	_player = load("res://Assets/Scenes/Player/Sonata-Player3d.tscn").instantiate()
	_jogo.add_child(_player)
	_player.set_process(false)
	_player.set_physics_process(false)
	Global.contando_tempo = false
	_player.gain_life(10.0)
	_perto(Global.save_data["player"]["vida"]["atual"], 80.5, "O player real recebe 10,5 HP numa cura-base de 10.")
	Global.save_data["player"]["vida"]["atual"] = 40.0
	chave = _oferta_nova()
	_verificar(InventarioManager.comprar_item(chave, &"vela_dourada") == InventarioManager.ResultadoCompra.SUCESSO, "Outra loja permite comprar uma segunda cópia.")
	_perto(Global.save_data["player"]["vida"]["atual"], 70.0, "Cada compra continua restaurando 30 HP fixos.")
	_perto(InventarioManager.obter_multiplicador_cura(), 1.1, "Duas cópias somam 10%, sem multiplicação composta.")
	_player.gain_life(10.0)
	_perto(Global.save_data["player"]["vida"]["atual"], 81.0, "Duas cópias ampliam uma cura-base de 10 para 11.")
	chave = _oferta_nova()
	_verificar(InventarioManager.comprar_item(chave, &"vela_dourada") == InventarioManager.ResultadoCompra.SUCESSO, "Terceira cópia também pode ser comprada.")
	_perto(Global.save_data["player"]["vida"]["atual"], 100.0, "A cura da compra respeita a vida máxima.")
	_perto(InventarioManager.obter_multiplicador_cura(), 1.15, "Três Velas somam 15% de cura recebida.")
	_perto(Global.save_data["player"]["vida"]["max"], 100.0, "Vela não aumenta a vida máxima.")
	_perto(Global.save_data["player"]["vida"]["maxBase"], vida_base, "Vela preserva a vida máxima-base.")
	_verificar(InventarioManager.obter_quantidade(&"vela_dourada") == 3, "Inventário mantém três cópias.")
	Global.save_data["player"]["vida"]["atual"] = 50.0
	_player._process(1.0)
	_perto(Global.save_data["player"]["vida"]["atual"], 50.69, "Regeneração-base de 0,6 HP/s também recebe os 15%.")
	_player.gain_life(1000.0)
	_perto(Global.save_data["player"]["vida"]["atual"], 100.0, "Curas amplificadas respeitam a vida máxima.")
	Global.save_data["player"]["vida"]["atual"] = 0.0
	_perto(InventarioManager.curar_jogador(30.0), 0.0, "Cura não ressuscita um player sem vida.")
	Global.save_data["player"]["vida"]["atual"] = 50.0
	_player.morto = true
	_player.gain_life(30.0)
	_perto(Global.save_data["player"]["vida"]["atual"], 50.0, "Player marcado como morto não recebe regeneração.")
	_player.morto = false
	_perto(InventarioManager.curar_jogador(0.0), 0.0, "Cura de zero não altera vida.")
	_perto(InventarioManager.curar_jogador(-10.0), 0.0, "Valor negativo não é aceito como cura.")
	_verificar_falhas_compra(vela)
	await _verificar_descricao(vela)
	Global.save_data["inventory"]["itens"].append("item_inexistente")
	_perto(InventarioManager.obter_multiplicador_cura(), 1.15, "ID desconhecido não concede bônus extra.")
	_verificar(SaveManager.salvar(_slot_teste), "Estado com três Velas pode ser salvo.")
	Global.resetar_save_data()
	_verificar(SaveManager.carregar(_slot_teste), "Estado com três Velas pode ser carregado.")
	_perto(Global.save_data["player"]["vida"]["atual"], 50.0, "Load não repete a cura de nenhuma das três cópias.")
	_perto(InventarioManager.obter_multiplicador_cura(), 1.15, "Load preserva o bônus acumulado de 15%.")
	Global.resetar_save_data()
	_perto(InventarioManager.obter_multiplicador_cura(), 1.0, "Nova partida remove o bônus das Velas da run anterior.")
	_verificar(InventarioManager.obter_quantidade(&"vela_dourada") == 0, "Nova partida limpa as cópias anteriores.")
	InventarioManager.inventario_alterado.disconnect(_ao_inventario_alterado)
	_jogo.queue_free()
	await get_tree().process_frame
	DirAccess.remove_absolute(caminho)
	Global.save_data = dados_anteriores
	Global.current_slot = slot_anterior
	Global.tempo_jogo = tempo_anterior
	Global.contando_tempo = contando_anterior
	Global.inimigos_mortos = kills_anteriores
	print("Vela Dourada: %d verificações, %d falhas." % [_total, _falhas])
	get_tree().quit(0 if _falhas == 0 else 1)


func _verificar_falhas_compra(vela: ItemLoja) -> void:
	var chave: String = _oferta_nova()
	var saldo: int = ProgressionManager.obter_dinheiro()
	Global.save_data["run"]["dinheiro"] = 0
	_verificar(InventarioManager.comprar_item(chave, &"vela_dourada") == InventarioManager.ResultadoCompra.SALDO_INSUFICIENTE, "Sem saldo, Vela não pode ser comprada.")
	_perto(Global.save_data["player"]["vida"]["atual"], 50.0, "Compra sem saldo não entrega cura.")
	_verificar(InventarioManager.obter_quantidade(&"vela_dourada") == 3, "Compra sem saldo não entrega cópia extra.")
	Global.save_data["run"]["dinheiro"] = saldo
	var slot_erro: int = _slot_teste + 1
	var caminho: String = SaveManager.get_save_path(slot_erro)
	if FileAccess.file_exists(caminho) or DirAccess.dir_exists_absolute(caminho):
		_verificar(false, "Caminho temporário da falha de gravação deve estar livre.")
		return
	DirAccess.make_dir_absolute(caminho)
	Global.current_slot = slot_erro
	var vida: Dictionary = Global.save_data["player"]["vida"].duplicate(true)
	var estoque: Dictionary = InventarioManager.obter_estoque_loja()
	var sinais: int = _sinais
	print("Falha de gravação: o próximo erro de abertura do SaveManager é esperado.")
	_verificar(InventarioManager.comprar_item(chave, vela.id_item) == InventarioManager.ResultadoCompra.ERRO_AO_SALVAR, "Falha de save cancela a compra.")
	_verificar(Global.save_data["player"]["vida"] == vida, "Falha de save desfaz a cura instantânea.")
	_verificar(ProgressionManager.obter_dinheiro() == saldo, "Falha de save devolve o dinheiro.")
	_verificar(InventarioManager.obter_quantidade(&"vela_dourada") == 3, "Falha de save remove a cópia da tentativa.")
	_perto(InventarioManager.obter_multiplicador_cura(), 1.15, "Falha de save não mantém bônus de uma cópia cancelada.")
	_verificar(InventarioManager.obter_estoque_loja() == estoque, "Falha de save mantém a oferta disponível.")
	_verificar(_sinais == sinais, "Falha de save não notifica uma compra bem-sucedida.")
	Global.current_slot = _slot_teste
	DirAccess.remove_absolute(caminho)


func _verificar_descricao(vela: ItemLoja) -> void:
	var texto: String = vela.obter_descricao_efeitos()
	_verificar(texto.contains("30 HP") and texto.contains("5%"), "Descrição usa os parâmetros reais da Vela.")
	var cura: float = vela.cura_ao_comprar
	var bonus: float = vela.bonus_cura_recebida_percentual
	vela.cura_ao_comprar = 20.0
	vela.bonus_cura_recebida_percentual = 7.5
	_verificar(vela.obter_descricao_efeitos().contains("20 HP") and vela.obter_descricao_efeitos().contains("7,50%"), "Alterações no Inspector são refletidas na descrição.")
	vela.cura_ao_comprar = cura
	vela.bonus_cura_recebida_percentual = bonus
	var outro: ItemLoja = ItemLoja.new(&"item_sem_efeito", "Item de teste")
	outro.efeitos_descricao = "Descrição cadastrada sem parâmetros de efeito."
	_verificar(outro.obter_descricao_efeitos() == outro.efeitos_descricao, "Item sem efeito parametrizado mantém sua descrição cadastrada.")
	var tela: CanvasLayer = load("res://Assets/Scenes/Loja/TelaLoja.tscn").instantiate()
	_jogo.add_child(tela)
	_verificar(tela.abrir(), "Cena real da loja pode abrir com os efeitos de cura.")
	var indice: int = tela.obter_itens_expostos().find(vela)
	_verificar(indice >= 0, "Loja de teste expõe a Vela.")
	if indice >= 0:
		tela._inspecionar_item(indice)
		_verificar(tela.descricao_label.text.contains("30 HP") and tela.descricao_label.text.contains("5%"), "Loja exibe a descrição gerada com os valores reais.")
	tela.fechar()
	await get_tree().process_frame
