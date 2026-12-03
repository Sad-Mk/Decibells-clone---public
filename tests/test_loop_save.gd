extends Node
## godot --headless --path . res://tests/test_loop_save.tscn

const ARENA := "res://Assets/Scenes/3D/Mapa/rooms/boss/BOSS-ROOM.tscn"
const TELA_SLOTS := "res://Assets/Scenes/UI/Interface/Save-sreen/save_screen.tscn"
const Touro = preload("res://Assets/Scripts/Enemies/3D/touro/touro.gd")
const TelaSlots = preload("res://Assets/Scripts/UI/save-screen/save_screen.gd")
const TEMPO_FINAL := 123.456
const SEED_TESTE := 9223372036854775001

var verificacoes: int = 0
var falhas: int = 0


func _ready() -> void:
	_run.call_deferred()


func _check(condicao: bool, mensagem: String) -> void:
	verificacoes += 1
	if condicao:
		print("OK: ", mensagem)
	else:
		falhas += 1
		push_error(mensagem)


func _esperar_creditos() -> bool:
	for i in range(30):
		var cena := get_tree().current_scene
		if cena != null and cena.scene_file_path == SaveManager.CENA_CREDITOS:
			return true
		await get_tree().process_frame
	return false


func _run() -> void:
	# Não usa nem sobrescreve os seis slots disponíveis ao jogador.
	var slot := 970001 + OS.get_process_id() * 2
	var slot_antigo := slot + 1
	for numero in [slot, slot_antigo]:
		var caminho := ProjectSettings.globalize_path(SaveManager.get_save_path(numero))
		if FileAccess.file_exists(caminho) or DirAccess.dir_exists_absolute(caminho):
			push_error("Teste cancelado: o arquivo de teste já existe.")
			get_tree().quit(1)
			return

	var dados_originais: Dictionary = Global.save_data.duplicate(true)
	var slot_original: int = Global.current_slot
	var tempo_original: float = Global.tempo_jogo
	var contando_original: bool = Global.contando_tempo
	var kills_originais: float = Global.inimigos_mortos
	Global.contando_tempo = false

	_check(SaveManager.criar_novo_save(slot), "Criação de um save novo.")
	_check(not Global.partida_concluida() and SaveManager.caminho_cena_partida() == SaveManager.CENA_JOGO,
		"Uma partida nova abre o jogo normalmente.")
	Global.save_data["run"]["seed"] = SEED_TESTE
	Global.save_data["run"]["dinheiro"] = 70
	Global.save_data["inventory"]["itens"] = ["espelho_estranho", "vitrola"]
	Global.save_data["melhorias"]["folego"] = 2
	Global.inimigos_mortos = 12
	Global.tempo_jogo = 100.0
	_check(SaveManager.salvar(slot), "A partida em andamento é salva normalmente.")

	# Usa a arena e o spawn reais. O nó do teste permanece na árvore quando
	# a sala troca a cena corrente pelos créditos.
	var mundo := Node3D.new()
	get_tree().root.add_child(mundo)
	get_tree().current_scene = mundo
	var arena := (load(ARENA) as PackedScene).instantiate() as Room
	arena.auto_start_combat = false
	mundo.add_child(arena)
	arena.state = Room.RoomState.ACTIVE
	arena.spawn_enemies()
	var touro := mundo.get_node_or_null("Touro") as Touro
	_check(is_instance_valid(touro), "O spawn real da arena cria o Touro.")
	if is_instance_valid(touro):
		touro.set_physics_process(false)
		# Não depende do HUD/câmera do jogador real para mostrar dano.
		touro._texto_dano = null
		Global.tempo_jogo = TEMPO_FINAL
		Global.contando_tempo = true
		touro.receive_damage(touro.vida_max)
		var dados_vitoria := Global.save_data.duplicate(true)
		var resultado := SaveManager.pegar_estatisticas(slot)
		_check(touro.morto and get_tree().current_scene == mundo,
			"A animação de morte ocorre antes da troca de cena.")
		_check(resultado["concluida"] and Global.partida_concluida() and not Global.contando_tempo
			and is_equal_approx(float(resultado["tempo_jogo"]), TEMPO_FINAL),
			"O golpe final grava e congela o tempo imediatamente.")
		var arquivo_final := FileAccess.get_file_as_string(SaveManager.get_save_path(slot))
		Global.contando_tempo = true
		Global._process(15.0)
		_check(not Global.contando_tempo and is_equal_approx(Global.tempo_jogo, TEMPO_FINAL),
			"O cronômetro não avança após a vitória.")
		Global.tempo_jogo += 20.0
		_check(SaveManager.concluir_partida() and SaveManager.salvar(slot)
			and is_equal_approx(Global.tempo_jogo, TEMPO_FINAL),
			"Novas tentativas de registro não alteram o tempo final.")
		_check(not SaveManager.encerrar_partida_por_morte() and SaveManager.save_exists(slot),
			"A morte não exclui o save da vitória.")
		_check(not SaveManager.criar_novo_save(slot) and Global.partida_concluida(),
			"O save concluído não pode ser reiniciado por cima.")
		_check(FileAccess.get_file_as_string(SaveManager.get_save_path(slot)) == arquivo_final,
			"O arquivo de vitória permanece intacto.")

		touro._tempo = touro._duracao
		touro._physics_process(0.01)
		_check(await _esperar_creditos(), "O fim da animação abre a cena de créditos original.")
		_check(SaveManager.carregar(slot) and Global.partida_concluida() and not Global.contando_tempo
			and is_equal_approx(Global.tempo_jogo, TEMPO_FINAL)
			and Global.save_data["run"]["seed"] == SEED_TESTE
			and Global.save_data["inventory"]["itens"] == dados_vitoria["inventory"]["itens"]
			and Global.save_data["melhorias"]["folego"] == dados_vitoria["melhorias"]["folego"]
			and Global.save_data["run"]["dinheiro"] == dados_vitoria["run"]["dinheiro"],
			"Recarregar preserva o tempo, a seed, os itens e as melhorias.")

	# Simula um save da versão anterior, que não possuía a flag de conclusão.
	_check(SaveManager.criar_novo_save(slot_antigo), "Outro slot continua independente.")
	Global.save_data["run"].erase("concluida")
	Global.save_data["run"]["seed"] = 42
	Global.tempo_jogo = 45.0
	_check(SaveManager.salvar(slot_antigo) and SaveManager.carregar(slot_antigo)
		and not Global.partida_concluida() and is_equal_approx(Global.tempo_jogo, 45.0)
		and SaveManager.caminho_cena_partida() == SaveManager.CENA_JOGO,
		"Um save antigo sem a flag ainda carrega como partida em andamento.")
	_check(not SaveManager.salvar(slot) and Global.current_slot == slot_antigo,
		"Uma partida ativa não sobrescreve o outro slot concluído.")

	var tela := (load(TELA_SLOTS) as PackedScene).instantiate() as TelaSlots
	tela.pagina_atual = ceili(float(slot) / 2.0)
	add_child(tela)
	_check(tela.label_titulo_esq.text.contains("Concluído") and tela.btn_continuar_esq.text == "Créditos"
		and not tela.btn_criar_esq.visible and tela.btn_excluir_esq.visible
		and tela.container_existente_esq.get_node("LabelTempoDeJogo").text == "Tempo final:"
		and tela.container_existente_esq.get_node("LabelTempoDeJogo/valor_tempoDeJogo").text == "02:03",
		"A tela de slots identifica a vitória e exibe o tempo final.")
	_check(tela.btn_continuar_dir.text == "Jogar" and not tela.label_titulo_dir.text.contains("Concluído"),
		"O outro slot mantém a apresentação normal.")
	# Troca a cena atual por uma vazia para verificar uma nova abertura real.
	var menu := Node.new()
	get_tree().root.add_child(menu)
	var creditos := get_tree().current_scene
	get_tree().current_scene = menu
	if is_instance_valid(creditos):
		creditos.queue_free()
	tela.btn_continuar_esq.pressed.emit()
	_check(await _esperar_creditos() and Global.current_slot == slot
		and SaveManager.save_exists(slot) and is_equal_approx(Global.tempo_jogo, TEMPO_FINAL),
		"Selecionar o slot concluído reabre os créditos sem apagar a vitória.")

	_check(SaveManager.carregar(slot_antigo) and SaveManager.encerrar_partida_por_morte()
		and not SaveManager.save_exists(slot_antigo) and SaveManager.save_exists(slot),
		"Morrer numa partida em andamento exclui somente o slot ativo.")
	_check(SaveManager.carregar(slot), "O save da vitória permanece acessível.")
	tela.solicitar_exclusao(slot)
	tela._on_excluir_confirmado_pressed()
	_check(not SaveManager.save_exists(slot) and Global.current_slot == -1 and tela.btn_criar_esq.visible,
		"A exclusão confirmada libera o slot.")
	tela.criar_novo_save_no_slot(slot)
	_check(SaveManager.save_exists(slot) and not Global.partida_concluida()
		and is_zero_approx(Global.tempo_jogo) and tela.btn_continuar_esq.text == "Jogar"
		and SaveManager.caminho_cena_partida() == SaveManager.CENA_JOGO,
		"Após excluir, a nova partida começa do zero.")

	for numero in [slot, slot_antigo]:
		if SaveManager.save_exists(numero):
			SaveManager.deletar_save(numero)
	Global.save_data = dados_originais
	Global.current_slot = slot_original
	Global.tempo_jogo = tempo_original
	Global.contando_tempo = contando_original
	Global.inimigos_mortos = kills_originais
	print("Loop de save: ", verificacoes - falhas, "/", verificacoes, " verificações aprovadas.")
	get_tree().quit(0 if falhas == 0 else 1)
