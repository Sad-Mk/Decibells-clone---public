extends Node
## Executar: godot --headless --path . res://tests/test_baralho_cartas.tscn

class AlvoTeste extends CharacterBody3D:
	var vida: float = 1000.0
	var morto: bool = false
	var acertos: Array[float] = []
	func receive_damage(dano: float, _origem: Node, _arma: Dictionary) -> void:
		vida -= dano
		acertos.append(dano)

class RitmoTeste extends Node:
	var consultas: int = 0
	func verificar_timing(_instrumento: StringName) -> Dictionary:
		consultas += 1
		return {"resultado": "good", "critico": false, "multiplicador": 1.0}

const RECOMPENSA: GDScript = preload("res://Assets/Scripts/Systems/Progreção/RecompensaInimigo.gd")

var _falhas: int = 0
var _total: int = 0
var _slot: int = 970000 + OS.get_process_id()
var _jogo: Node3D
var _player: CharacterBody3D
var _ritmo: RitmoTeste
var _objetos: Array[Node] = []
var _entrada: int = 0
var _sinais: int = 0
var _cartas_sinal: Array[Dictionary] = []


func _ready() -> void:
	_executar.call_deferred()


func _verificar(condicao: bool, mensagem: String) -> void:
	_total += 1
	if not condicao:
		_falhas += 1
		push_error("FALHOU: " + mensagem)


func _perto(atual: float, esperado: float, mensagem: String) -> void:
	_verificar(is_equal_approx(atual, esperado), "%s (atual: %.6f, esperado: %.6f)" % [mensagem, atual, esperado])


func _copias(quantidade: int, extras: Array[String] = []) -> void:
	var ids: Array[String] = extras.duplicate()
	for indice in range(quantidade):
		ids.append("baralho_cartas")
	Global.save_data["inventory"]["itens"] = ids


func _rng_carta(indice: int) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	for candidato in range(100000):
		rng.seed = candidato
		if rng.randi_range(0, 51) == indice:
			rng.seed = candidato
			return rng
	push_error("Não foi encontrada uma seed para o teste da carta.")
	return rng


func _entrar_com_carta(indice: int, extras: Array[String] = []) -> void:
	_copias(1, extras)
	_entrada += 1
	BaralhoCartas.entrar_sala("teste_%d" % _entrada, _player, _rng_carta(indice))


func _ao_baralho(cartas: Array[Dictionary]) -> void:
	_sinais += 1
	_cartas_sinal = cartas


func _sincronizar() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().physics_frame


func _esperar(tempo: float, durante_pausa: bool = false) -> void:
	await get_tree().create_timer(tempo, durante_pausa).timeout


func _limpar() -> void:
	for objeto in _objetos:
		if is_instance_valid(objeto):
			objeto.queue_free()
	_objetos.clear()
	for filho in _player.get_children():
		if filho is ParcheAltaQualidade:
			filho.queue_free()
	Global.save_data["run"]["baralho"] = {}
	Global.save_data["inventory"]["itens"] = []
	for categoria in ["folego", "ritmo", "finesse"]:
		Global.save_data["melhorias"][categoria] = 0
	Global.save_data["player"]["vida"]["max"] = 1000.0
	Global.save_data["player"]["vida"]["atual"] = 1000.0
	Global.save_data["player"]["municao"]["atual"] = 100.0
	_player.position = Vector3.ZERO
	_player.morto = false
	_player.ataque_em_recarga = false
	_player.esquivando = false
	_player.pode_esquivar = true
	_player.invulneravel = false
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
	Global.save_data["run"]["seed"] = 123456789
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
	Global.contando_tempo = false
	InventarioManager.baralho_ativado.connect(_ao_baralho)
	await _limpar()
	_verificar_baralho_completo()
	await _verificar_entradas_e_copias()
	await _verificar_paus()
	await _verificar_copas()
	await _verificar_espadas()
	await _verificar_ouros()
	await _verificar_room_trigger()
	await _verificar_save_e_compra()
	await _verificar_catalogo_e_descricao()
	Global.resetar_save_data()
	_verificar(BaralhoCartas.obter_cartas().is_empty(), "Nova partida limpa as cartas da sala anterior.")
	_perto(BaralhoCartas.obter_bonus_dano(), 0.0, "Nova partida limpa o dano temporário.")
	_perto(BaralhoCartas.obter_bonus_dash(), 0.0, "Nova partida limpa a redução temporária do Dash.")
	_perto(BaralhoCartas.obter_bonus_dinheiro(), 0.0, "Nova partida limpa a chance temporária de dinheiro.")
	InventarioManager.baralho_ativado.disconnect(_ao_baralho)
	_jogo.queue_free()
	await get_tree().process_frame
	DirAccess.remove_absolute(SaveManager.get_save_path(_slot))
	Global.save_data = dados_anteriores
	Global.current_slot = slot_anterior
	Global.tempo_jogo = tempo_anterior
	Global.contando_tempo = contando_anterior
	Global.inimigos_mortos = kills_anteriores
	print("Baralho de Cartas: %d verificações, %d falhas." % [_total, _falhas])
	get_tree().quit(0 if _falhas == 0 else 1)


func _verificar_baralho_completo() -> void:
	var contagens: Dictionary = {"paus": 0, "copas": 0, "espadas": 0, "ouros": 0}
	var figuras: Dictionary = {"paus": 0, "copas": 0, "espadas": 0, "ouros": 0}
	var comuns: Array[float] = [0.3, 15.0, 5.0, 15.0]
	var maiores: Array[float] = [0.5, 25.0, 10.0, 30.0]
	var campos: Array[String] = ["reducao_dash", "cura", "dano", "chance_dinheiro"]
	var naipes: Array[String] = ["paus", "copas", "espadas", "ouros"]
	for indice in range(52):
		var carta: Dictionary = BaralhoCartas.criar_carta(indice)
		var tipo: int = floori(float(indice) / 13.0)
		var figura: bool = indice % 13 >= 10
		var correta: bool = int(carta["indice"]) == indice and carta["naipe"] == naipes[tipo] and carta["figura"] == figura
		for campo in range(4):
			var esperado: float = (maiores[tipo] if figura else comuns[tipo]) if campo == tipo else 0.0
			correta = correta and is_equal_approx(float(carta[campos[campo]]), esperado)
		_verificar(correta, "Carta %d tem naipe, figura e efeito corretos." % indice)
		contagens[carta["naipe"]] += 1
		if figura:
			figuras[carta["naipe"]] += 1
			_verificar(carta["valor"] in ["Dama", "Coringa", "Rei"], "Figura usa um dos nomes definidos para o jogo.")
	for naipe in naipes:
		_verificar(contagens[naipe] == 13, "Existem exatamente 13/52 cartas de " + naipe)
		_verificar(figuras[naipe] == 3, "Existem exatamente 3/13 figuras de " + naipe)
	_verificar(BaralhoCartas.criar_carta(-1).is_empty() and BaralhoCartas.criar_carta(52).is_empty(), "Índices fora do baralho são ignorados.")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 246813579
	var outro: RandomNumberGenerator = RandomNumberGenerator.new()
	outro.seed = rng.seed
	var esperado: Array[int] = []
	for indice in range(20):
		esperado.append(outro.randi_range(0, 51))
	var sorteadas: Array[Dictionary] = BaralhoCartas.sortear_cartas(20, rng)
	var indices: Array[int] = []
	for carta in sorteadas:
		indices.append(int(carta["indice"]))
	_verificar(indices == esperado, "Cada carta corresponde a um sorteio uniforme independente entre 0 e 51.")
	_verificar(BaralhoCartas.sortear_cartas(1000, rng).size() == 1000, "Não há limite de 52 cartas ou de cópias.")
	_verificar(BaralhoCartas.sortear_cartas(0, rng).is_empty() and BaralhoCartas.sortear_cartas(-1, rng).is_empty(), "Quantidades sem cartas não produzem efeitos.")


func _verificar_entradas_e_copias() -> void:
	var sinais: int = _sinais
	BaralhoCartas.entrar_sala("sem_item", _player)
	_verificar(BaralhoCartas.obter_cartas().is_empty() and _sinais == sinais, "Entrar sem o item não sorteia nem emite ativação.")
	_copias(4)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 123
	_verificar(BaralhoCartas.entrar_sala("com_item", _player, rng), "Nova sala ativa o Baralho.")
	var cartas: Array[Dictionary] = BaralhoCartas.obter_cartas()
	_verificar(cartas.size() == 4 and _sinais == sinais + 1, "Quatro cópias geram quatro cartas em uma única ativação.")
	var dash: float = 0.0
	var dano: float = 0.0
	var dinheiro: float = 0.0
	for carta in cartas:
		dash += float(carta["reducao_dash"])
		dano += float(carta["dano"])
		dinheiro += float(carta["chance_dinheiro"])
	_perto(BaralhoCartas.obter_bonus_dash(), dash, "Paus soma os valores de todas as cartas.")
	_perto(BaralhoCartas.obter_bonus_dano(), dano, "Espadas soma os valores de todas as cartas.")
	_perto(BaralhoCartas.obter_bonus_dinheiro(), dinheiro, "Ouros soma os valores de todas as cartas.")
	var estado: Dictionary = Global.save_data["run"]["baralho"].duplicate(true)
	_verificar(not BaralhoCartas.entrar_sala("com_item", _player, rng), "Aviso repetido da sala atual não sorteia novamente.")
	_verificar(Global.save_data["run"]["baralho"] == estado and _sinais == sinais + 1, "Aviso repetido não altera cartas nem emite outra ativação.")
	cartas[0]["naipe"] = "alterado"
	_cartas_sinal[0]["naipe"] = "alterado_pelo_sinal"
	_verificar(BaralhoCartas.obter_cartas()[0]["naipe"] != "alterado" and BaralhoCartas.obter_cartas()[0]["naipe"] != "alterado_pelo_sinal", "Consulta e sinal entregam cópias, preservando o estado salvo.")
	_copias(5)
	BaralhoCartas.entrar_sala("com_item", _player, rng)
	_verificar(BaralhoCartas.obter_cartas().size() == 4, "Cópia comprada durante a sala espera a próxima entrada.")
	BaralhoCartas.entrar_sala("outra", _player, rng)
	_verificar(BaralhoCartas.obter_cartas().size() == 5, "Próxima sala passa a sortear cinco cartas.")
	BaralhoCartas.entrar_sala("com_item", _player, rng)
	_verificar(_sinais == sinais + 3, "Voltar a uma sala depois de visitar outra produz um novo sorteio.")
	Global.save_data["run"]["andar"]["numero"] += 1
	_verificar(BaralhoCartas.obter_cartas().is_empty(), "Mudar de andar invalida as cartas anteriores.")
	_verificar(BaralhoCartas.entrar_sala("com_item", _player, rng), "Mesmo ID em outro andar recebe novas cartas.")
	Global.save_data["run"]["seed"] += 1
	_verificar(BaralhoCartas.obter_cartas().is_empty(), "Mudar a seed não reutiliza efeitos de outra partida.")
	_player.morto = true
	_verificar(not BaralhoCartas.entrar_sala("morto", _player), "Player morto não ativa o Baralho.")
	_player.morto = false
	await _limpar()


func _verificar_paus() -> void:
	_entrar_com_carta(0)
	_perto(ProgressionManager.obter_recarga_dash(), 2.2, "Paus comum reduz a recarga em 0,3 s.")
	_entrar_com_carta(10)
	_perto(ProgressionManager.obter_recarga_dash(), 2.0, "Paus figura reduz a recarga em 0,5 s.")
	Global.save_data["melhorias"]["finesse"] = 2
	_perto(ProgressionManager.obter_recarga_dash(), 1.7, "Paus acumula com a redução de Finesse.")
	_player.ultima_direcao = Vector3.RIGHT
	_player.esquivar()
	_perto(_player.dash_tempo_total_atual, 0.25 + 1.7, "Dash real usa a recarga com Paus sem reduzir a duração do movimento.")
	_entrar_com_carta(26)
	_perto(_player.dash_tempo_total_atual, 1.95, "Trocar de sala não reinicia um Dash em andamento.")
	_perto(ProgressionManager.obter_recarga_dash(), 2.2, "Próximo Dash perde o bônus de Paus ao trocar de sala.")
	await _esperar(0.3)
	_copias(100)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 77
	BaralhoCartas.entrar_sala("muitos_baralhos", _player, rng)
	_perto(ProgressionManager.obter_recarga_dash(), 0.0, "Muitas cartas podem zerar a recarga, sem tempo negativo.")
	await _limpar()


func _verificar_copas() -> void:
	Global.save_data["player"]["vida"]["atual"] = 100.0
	_entrar_com_carta(13)
	_perto(float(Global.save_data["player"]["vida"]["atual"]), 115.0, "Copas comum cura 15 HP.")
	_entrar_com_carta(23)
	_perto(float(Global.save_data["player"]["vida"]["atual"]), 140.0, "Copas figura cura 25 HP.")
	_entrar_com_carta(13, ["vela_dourada"])
	_perto(float(Global.save_data["player"]["vida"]["atual"]), 155.75, "Cura de Copas recebe o bônus de 5% da Vela.")
	_perto(float(BaralhoCartas.obter_cartas()[0]["cura_recebida"]), 15.75, "Ativação informa a cura efetivamente recebida para a futura interface.")
	Global.save_data["player"]["vida"]["atual"] = 995.0
	_entrar_com_carta(23)
	_perto(float(Global.save_data["player"]["vida"]["atual"]), 1000.0, "Copas respeita o máximo de vida.")
	_perto(float(BaralhoCartas.obter_cartas()[0]["cura_recebida"]), 5.0, "Registro da carta respeita a cura limitada pela vida máxima.")
	Global.save_data["player"]["vida"]["atual"] = 0.0
	_entrar_com_carta(23)
	_perto(float(Global.save_data["player"]["vida"]["atual"]), 0.0, "Copas não ressuscita o jogador.")
	await _limpar()


func _verificar_espadas() -> void:
	_entrar_com_carta(26, ["manto_adagas"])
	for nome in ["trompete", "pandeiro", "violino"]:
		var arma: Dictionary = Global.save_data["weapons"][nome]
		var antes: Dictionary = arma.duplicate(true)
		Global.save_data["melhorias"][arma["tipo"]] = 2
		for critico in [false, true]:
			var base: float = float(arma["dano"]["critico" if critico else "unico"])
			_perto(CombatManager._calcular_dano(arma, {"critico": critico, "multiplicador": 1.25}), base * 1.25 * 1.6 + 5.0, "Espadas soma cinco após crítico, ritmo e melhorias: %s / %s." % [nome, str(critico)])
		_verificar(arma == antes, "Espadas não altera os dados-base de " + nome)
	_perto(InventarioManager.obter_dano_dash(), 25.0, "Bônus de Espadas não altera o dano fixo do Manto.")
	_entrar_com_carta(36)
	_perto(BaralhoCartas.obter_bonus_dano(), 10.0, "Espadas figura concede dez de dano.")
	var arma: Dictionary = Global.save_data["weapons"]["violino"]
	_player.disparar_violino(arma, {"critico": false})
	var projetil: Area3D = _jogo.get_child(_jogo.get_child_count() - 1) as Area3D
	projetil.set_physics_process(false)
	_objetos.append(projetil)
	_perto(projetil.dano, float(arma["dano"]["unico"]) * 1.6 + 10.0, "Projétil real guarda o bônus de Espadas no disparo.")
	_entrar_com_carta(13)
	_perto(projetil.dano, float(arma["dano"]["unico"]) * 1.6 + 10.0, "Trocar de sala não muda retroativamente o dano de um tiro.")
	_perto(BaralhoCartas.obter_bonus_dano(), 0.0, "Próximos ataques não conservam Espadas da sala anterior.")
	await _limpar()
	_entrar_com_carta(26, ["parche_alta_qualidade"])
	Global.save_data["weapons"]["ativa"] = "pandeiro"
	var alvo: AlvoTeste = AlvoTeste.new()
	alvo.collision_layer = 0
	alvo.collision_mask = 0
	alvo.add_to_group("inimigos")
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
	alvo.position = Vector3(1, 0.3, 0)
	_objetos.append(alvo)
	await _sincronizar()
	_player.atacar()
	await _esperar(0.22)
	_verificar(alvo.acertos.size() == 2, "Pandeiro real e Parche continuam acertando com Espadas.")
	var dano_base: float = float(Global.save_data["weapons"]["pandeiro"]["dano"]["unico"])
	_perto(alvo.acertos[0], dano_base + 5.0, "Onda original recebe o bônus fixo de Espadas.")
	_perto(alvo.acertos[1], (dano_base + 5.0) * 0.7, "Parche repete o dano com Espadas e sua redução normal.")
	await _esperar(0.4)
	await _limpar()


func _verificar_ouros() -> void:
	var recompensa: Node = RECOMPENSA.new()
	_jogo.add_child(recompensa)
	_objetos.append(recompensa)
	recompensa.dinheiro_minimo = 0
	recompensa.dinheiro_maximo = 1
	_perto(recompensa.calcular_chance_dinheiro(), 50.0, "Sem Baralho, intervalo 0..1 mantém a chance original de 50%.")
	_entrar_com_carta(39)
	_perto(recompensa.calcular_chance_dinheiro(), 65.0, "Ouros comum acrescenta quinze pontos percentuais.")
	_entrar_com_carta(49)
	_perto(recompensa.calcular_chance_dinheiro(), 80.0, "Ouros figura acrescenta trinta pontos percentuais.")
	recompensa.dinheiro_maximo = 4
	_perto(recompensa.calcular_chance_dinheiro(), 100.0, "Chance total é limitada a 100%.")
	_entrar_com_carta(26)
	_perto(recompensa.calcular_chance_dinheiro(), 80.0, "Trocar de sala remove o bônus de Ouros.")
	recompensa.dinheiro_minimo = 3
	recompensa.dinheiro_maximo = 5
	_perto(recompensa.calcular_chance_dinheiro(), 100.0, "Intervalo positivo mantém a recompensa garantida original.")
	recompensa.chance_dinheiro_percentual = 25.0
	_perto(recompensa.calcular_chance_dinheiro(), 25.0, "Chance de dinheiro também pode ser ajustada no Inspector.")
	_entrar_com_carta(39)
	_perto(recompensa.calcular_chance_dinheiro(), 40.0, "Ouros acumula com a chance configurada no inimigo.")
	recompensa.dinheiro_minimo = 0
	recompensa.dinheiro_maximo = 0
	_perto(recompensa.calcular_chance_dinheiro(), 0.0, "Ouros não cria dinheiro em inimigo sem quantia configurada.")
	_verificar(recompensa.sortear_dinheiro() == 0, "Sorteio sem dinheiro configurado continua vazio.")
	recompensa.dinheiro_minimo = 4
	recompensa.dinheiro_maximo = 4
	recompensa.chance_dinheiro_percentual = 100.0
	recompensa.xp_concedido = 3
	var saldo: int = ProgressionManager.obter_dinheiro()
	var xp: int = ProgressionManager.obter_xp()
	recompensa.entregar_recompensa()
	recompensa.entregar_recompensa()
	_verificar(ProgressionManager.obter_dinheiro() == saldo + 4, "Recompensa entrega a mesma quantia uma única vez, sem amplificação por Ouros.")
	_verificar(ProgressionManager.obter_xp() == xp + 3, "Baralho não modifica nem duplica a recompensa de XP.")
	recompensa.dinheiro_minimo = 2
	recompensa.dinheiro_maximo = 5
	var dentro_intervalo: bool = true
	for indice in range(100):
		var dinheiro: int = recompensa.sortear_dinheiro()
		dentro_intervalo = dentro_intervalo and dinheiro >= 2 and dinheiro <= 5
	_verificar(dentro_intervalo, "Ouros preserva os limites da quantidade de dinheiro sorteada.")
	await _limpar()


func _criar_sala(id: int, posicao: Vector3, combate: bool, limpa: bool = false) -> Room:
	var sala: Room = Room.new()
	sala.room_id = id
	sala.combat_room = combate
	sala.auto_start_combat = false
	if limpa:
		sala.state = Room.RoomState.CLEARED
	for nome in ["RoomTrigger", "CombatArea"]:
		var area: Area3D = Area3D.new()
		area.name = nome
		area.collision_layer = 0
		var forma: CollisionShape3D = CollisionShape3D.new()
		var caixa: BoxShape3D = BoxShape3D.new()
		caixa.size = Vector3(4, 10, 4)
		forma.shape = caixa
		area.add_child(forma)
		sala.add_child(area)
	_jogo.add_child(sala)
	sala.position = posicao
	_objetos.append(sala)
	return sala


func _verificar_room_trigger() -> void:
	_copias(3)
	var spawn: Room = _criar_sala(100, Vector3(30, 0, 0), false)
	var limpa: Room = _criar_sala(101, Vector3(50, 0, 0), true, true)
	var comum: Room = _criar_sala(102, Vector3(70, 0, 0), true)
	var sinais: int = _sinais
	_player.position = Vector3(30, 0, 0)
	await _sincronizar()
	_verificar(BaralhoCartas.obter_cartas().size() == 3 and _sinais == sinais + 1, "RoomTrigger real ativa cartas em sala de spawn sem combate.")
	var cartas: Array[Dictionary] = BaralhoCartas.obter_cartas()
	spawn._on_room_trigger_body_entered(_player)
	_verificar(BaralhoCartas.obter_cartas() == cartas and _sinais == sinais + 1, "Callback duplicado da mesma sala não duplica ativação.")
	var estranho: Node3D = Node3D.new()
	comum._on_room_trigger_body_entered(estranho)
	_verificar(_sinais == sinais + 1, "Corpo que não é player não sorteia cartas.")
	estranho.free()
	get_tree().paused = true
	_player.position = Vector3(50, 0, 0)
	await _esperar(0.2, true)
	_verificar(_sinais == sinais + 1 and BaralhoCartas.obter_cartas() == cartas, "Pausa não produz nova ativação de sala.")
	get_tree().paused = false
	await _sincronizar()
	_verificar(_sinais == sinais + 2 and BaralhoCartas.obter_cartas().size() == 3, "Retomar ativa a entrada na sala já limpa.")
	_player.position = Vector3(70, 0, 0)
	await _sincronizar()
	_verificar(_sinais == sinais + 3 and comum.explored, "Sala comum ativa cartas antes das condições de início do combate.")
	_player.position = Vector3(30, 0, 0)
	await _sincronizar()
	_verificar(_sinais == sinais + 4, "Revisitar sala anterior depois de outra sorteia novamente.")
	var estado: Dictionary = Global.save_data["run"]["baralho"].duplicate(true)
	spawn._on_combat_area_body_exited(_player)
	spawn._on_combat_area_body_entered(_player)
	_verificar(Global.save_data["run"]["baralho"] == estado, "Oscilações de altura na CombatArea não trocam nem repetem cartas.")
	await _limpar()


func _verificar_save_e_compra() -> void:
	Global.save_data["player"]["vida"]["atual"] = 100.0
	_copias(1)
	BaralhoCartas.entrar_sala("save_copas", _player, _rng_carta(13))
	var vida: float = Global.save_data["player"]["vida"]["atual"]
	var estado: Dictionary = Global.save_data["run"]["baralho"].duplicate(true)
	var sinais: int = _sinais
	_verificar(SaveManager.salvar(_slot), "Save grava as cartas e a cura da sala atual.")
	Global.resetar_save_data()
	_verificar(SaveManager.carregar(_slot), "Save com o estado do Baralho pode ser carregado.")
	Global.contando_tempo = false
	_verificar(BaralhoCartas.obter_cartas() == estado["cartas"] and Global.save_data["run"]["baralho"]["chave_sala"] == estado["chave_sala"], "Load restaura as mesmas cartas da entrada.")
	_perto(float(Global.save_data["player"]["vida"]["atual"]), vida, "Load mantém a vida salva sem curar outra vez.")
	_verificar(not BaralhoCartas.entrar_sala("save_copas", _player, _rng_carta(23)), "RoomTrigger depois do load reconhece a entrada já sorteada.")
	_perto(float(Global.save_data["player"]["vida"]["atual"]), vida, "Entrada restaurada não reaplica a cura de Copas.")
	_verificar(_sinais == sinais, "Load não emite outra ativação para a futura interface.")
	BaralhoCartas.entrar_sala("apos_load", _player, _rng_carta(26))
	_perto(BaralhoCartas.obter_bonus_dano(), 5.0, "Primeira sala diferente após load sorteia normalmente.")
	_verificar(SaveManager.salvar(_slot), "Save também guarda os bônus temporários de Espadas.")
	Global.resetar_save_data()
	SaveManager.carregar(_slot)
	Global.contando_tempo = false
	_perto(BaralhoCartas.obter_bonus_dano(), 5.0, "Load mantém o bônus da sala sem alterar atributos-base.")
	var antigo: Dictionary = Global.save_data.duplicate(true)
	antigo["run"].erase("baralho")
	antigo["run"]["seed"] = str(antigo["run"]["seed"])
	var arquivo: FileAccess = FileAccess.open(SaveManager.get_save_path(_slot), FileAccess.WRITE)
	arquivo.store_string(JSON.stringify(antigo))
	arquivo.close()
	_verificar(SaveManager.carregar(_slot), "Save antigo sem estado do Baralho continua carregando.")
	Global.contando_tempo = false
	_verificar(BaralhoCartas.obter_cartas().is_empty(), "Save antigo inicia sem cartas temporárias inventadas.")
	Global.current_slot = -1
	BaralhoCartas.entrar_sala("save_antigo", _player, _rng_carta(0))
	_perto(BaralhoCartas.obter_bonus_dash(), 0.3, "Item de save antigo funciona na próxima entrada.")
	ProgressionManager.resetar_progressao_partida()
	_verificar(BaralhoCartas.obter_cartas().is_empty(), "Encerrar a partida limpa os bônus do Baralho.")
	Global.resetar_save_data()
	Global.save_data["run"]["seed"] = 123456789
	Global.save_data["run"]["dinheiro"] = 100
	BaralhoCartas.entrar_sala("loja", _player)
	Global.save_data["run"]["lojas"][InventarioManager.obter_chave_loja()] = {"ids": ["baralho_cartas"], "comprados": []}
	var saldo: int = ProgressionManager.obter_dinheiro()
	var item: ItemLoja = InventarioManager.CATALOGO.obter_item(&"baralho_cartas")
	var resultado: int = InventarioManager.comprar_item(InventarioManager.obter_chave_loja(), &"baralho_cartas")
	_verificar(resultado == InventarioManager.ResultadoCompra.SUCESSO and ProgressionManager.obter_dinheiro() == saldo - item.preco, "Compra do Baralho mantém preço e transação existentes.")
	BaralhoCartas.entrar_sala("loja", _player)
	_verificar(BaralhoCartas.obter_cartas().is_empty(), "Comprar o Baralho dentro da loja não ativa cartas antes da próxima sala.")
	BaralhoCartas.entrar_sala("depois_da_loja", _player)
	_verificar(BaralhoCartas.obter_cartas().size() == 1, "Baralho comprado ativa ao entrar na próxima sala.")
	await _limpar()


func _verificar_catalogo_e_descricao() -> void:
	var item: ItemLoja = InventarioManager.CATALOGO.obter_item(&"baralho_cartas")
	var texto: String = item.obter_descricao_efeitos()
	_verificar(texto.contains("0,30") and texto.contains("0,50") and texto.contains("15 / 25 HP") and texto.contains("+5 / +10") and texto.contains("+15 / +30") and texto.contains("Coringa"), "Descrição usa os valores reais dos quatro naipes.")
	var dano: float = item.baralho_dano
	item.baralho_dano = 7.0
	_perto(float(BaralhoCartas.criar_carta(26)["dano"]), 7.0, "Alterar o cadastro modifica o efeito das próximas cartas.")
	_verificar(item.obter_descricao_efeitos().contains("+7 / +10"), "Descrição acompanha o valor editado no catálogo.")
	item.baralho_dano = dano
	item.sortear_cartas_por_sala = false
	_verificar(BaralhoCartas.sortear_cartas(3).is_empty(), "Cadastro permite desativar os sorteios.")
	item.sortear_cartas_por_sala = true
	Global.save_data["run"]["andar"]["numero"] += 1
	Global.save_data["run"]["lojas"][InventarioManager.obter_chave_loja()] = {"ids": ["baralho_cartas"], "comprados": []}
	var tela: CanvasLayer = load("res://Assets/Scenes/Loja/TelaLoja.tscn").instantiate()
	_jogo.add_child(tela)
	_verificar(tela.abrir(), "Loja abre para inspecionar o Baralho.")
	var indice: int = tela.obter_itens_expostos().find(item)
	_verificar(indice >= 0, "Loja de teste oferece o Baralho.")
	if indice >= 0:
		tela._inspecionar_item(indice)
	await get_tree().process_frame
	await get_tree().process_frame
	_verificar(tela.descricao_label.text.contains("Paus:") and tela.descricao_label.text.contains("Ouros:"), "Loja exibe a descrição dos quatro efeitos.")
	_verificar(tela.descricao_label.get_minimum_size().y <= tela.descricao_label.size.y, "Descrição do Baralho cabe no balão da loja.")
	tela.fechar()
	await get_tree().process_frame
