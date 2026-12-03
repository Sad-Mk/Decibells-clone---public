extends Node
## godot --headless --path . res://tests/test_carregamento_inicio.tscn

const TUTORIAL := "res://Assets/Scenes/UI/hud/TutorialInicio.tscn"

var _slot: int
var _slot_antigo: int
var _mundo_path: String
var _verificacoes := 0
var _falhas := 0


func _ready() -> void:
	_run.call_deferred()


func _check(condicao: bool, mensagem: String) -> bool:
	_verificacoes += 1
	if condicao:
		print("OK: ", mensagem)
	else:
		_falhas += 1
		push_error(mensagem)
	return condicao


func _aguardar(condicao: Callable, limite_ms: int = 15000) -> bool:
	var prazo := Time.get_ticks_msec() + limite_ms
	while not condicao.call():
		if Time.get_ticks_msec() >= prazo:
			return false
		await get_tree().process_frame
	return true


func _novo_menu() -> Node:
	var anterior := get_tree().current_scene
	var menu := Node.new()
	get_tree().root.add_child(menu)
	get_tree().current_scene = menu
	if is_instance_valid(anterior) and anterior != self:
		anterior.queue_free()
	get_tree().paused = false
	Global.contando_tempo = false
	return menu


func _mundo_aberto() -> bool:
	var cena := get_tree().current_scene
	return is_instance_valid(cena) and cena.scene_file_path == _mundo_path


func _run() -> void:
	# Nunca toca nos slots reais, nem deixa uma cena de teste no projeto.
	_slot = 980001 + OS.get_process_id() * 2
	_slot_antigo = _slot + 1
	_mundo_path = "user://mundo_teste_carregamento_%d.tscn" % OS.get_process_id()
	for caminho in [SaveManager.get_save_path(_slot), SaveManager.get_save_path(_slot_antigo), _mundo_path]:
		if FileAccess.file_exists(caminho) or DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(caminho)):
			push_error("Teste cancelado: já existe um arquivo de teste.")
			get_tree().quit(1)
			return

	var dados_originais: Dictionary = Global.save_data.duplicate(true)
	var slot_original: int = Global.current_slot
	var tempo_original: float = Global.tempo_jogo
	var contando_original: bool = Global.contando_tempo
	var kills_originais: float = Global.inimigos_mortos
	var tutorial_original: bool = SettingsManager.show_start_tutorial
	SettingsManager.show_start_tutorial = true
	Global.contando_tempo = false

	var mundo := Node3D.new()
	mundo.name = "MundoTesteCarregamento"
	var cena := PackedScene.new()
	var erro := cena.pack(mundo)
	mundo.free()
	if _check(erro == OK and ResourceSaver.save(cena, _mundo_path) == OK, "Cena isolada de teste criada."):
		await _testar()

	for numero in [_slot, _slot_antigo]:
		if SaveManager.save_exists(numero):
			SaveManager.deletar_save(numero)
	if FileAccess.file_exists(_mundo_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_mundo_path))
	Global.save_data = dados_originais
	Global.current_slot = slot_original
	Global.tempo_jogo = tempo_original
	Global.contando_tempo = contando_original
	Global.inimigos_mortos = kills_originais
	SettingsManager.show_start_tutorial = tutorial_original
	print("Carregamento: ", _verificacoes - _falhas, "/", _verificacoes, " verificações aprovadas.")
	get_tree().quit(0 if _falhas == 0 else 1)


func _testar() -> void:
	var menu := _novo_menu()
	_check(SaveManager.criar_novo_save(_slot) and SaveManager.carregar(_slot)
		and SaveManager.precisa_cutscene_inicio(), "Save novo possui a cutscene pendente.")
	SettingsManager.show_start_tutorial = false
	_check(SaveManager.precisa_cutscene_inicio(), "Desativar o tutorial não desativa a cutscene.")
	SettingsManager.show_start_tutorial = true

	_check(LoadingScreen.mostrar(_mundo_path, SaveManager.precisa_cutscene_inicio()) == OK,
		"Primeiro carregamento iniciado.")
	_check(LoadingScreen.loading_ativo and get_tree().paused and not Global.contando_tempo
		and not LoadingScreen.padrao.visible, "Menu e cronômetro bloqueados durante a abertura.")
	_check(LoadingScreen.mostrar(_mundo_path, false) == ERR_BUSY
		and SaveManager.abrir_partida() == ERR_BUSY, "Cliques duplicados não trocam o modo de carregamento.")

	if not _check(await _aguardar(func(): return is_instance_valid(LoadingScreen._animacao_intro)), "AnimationPlayer real instanciado."):
		return
	var animacao: AnimationPlayer = LoadingScreen._animacao_intro
	var posicao_inicial := animacao.current_animation_position
	await get_tree().create_timer(0.2).timeout
	_check(animacao.current_animation == &"transicao" and animacao.is_playing()
		and animacao.current_animation_position > posicao_inicial
		and get_tree().current_scene == menu and is_zero_approx(Global.tempo_jogo),
		"A cutscene avança com a árvore pausada e não libera o jogo antes do fim.")
	# Acelera somente o teste; o jogo usa a velocidade original da cena.
	animacao.speed_scale = 50.0
	if not _check(await _aguardar(_mundo_aberto), "A cena de jogo é aberta após a animação."):
		return
	_check(LoadingScreen.loading_ativo and not LoadingScreen.finalizacao_iniciada
		and SaveManager.precisa_cutscene_inicio() and is_zero_approx(Global.tempo_jogo),
		"A cobertura continua até o spawn seguro; a pendência ainda não foi consumida.")
	var fade_intro := LoadingScreen._intro.get_node("PanelFade") as Panel
	_check(is_equal_approx(fade_intro.modulate.a, 1.0), "A abertura termina com a imagem preta original.")

	var player := Node3D.new()
	player.add_to_group("Player3d")
	get_tree().current_scene.add_child(player)
	var tutorial := (load(TUTORIAL) as PackedScene).instantiate() as CanvasLayer
	get_tree().current_scene.add_child(tutorial)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(not tutorial.visible and bool(Global.save_data["run"]["tutorial_inicio_pendente"]),
		"O tutorial aguarda o fim do loading, mesmo após o player existir.")
	LoadingScreen.finalizar()
	LoadingScreen.finalizar()
	_check(get_tree().paused and not Global.contando_tempo and LoadingScreen.barra.value == 100.0
		and not SaveManager.precisa_cutscene_inicio(), "Spawn concluído: 100%, pendência registrada e jogo ainda congelado.")
	if not _check(await _aguardar(func(): return not LoadingScreen.loading_ativo), "Fade termina e remove a cobertura."):
		return
	if not _check(await _aguardar(func(): return tutorial.visible), "O tutorial só abre depois do carregamento."):
		return
	tutorial.get_node("Tela/Painel/Margem/Coluna/Rodape/Continuar").pressed.emit()
	_check(not get_tree().paused and Global.contando_tempo, "Fechar o tutorial libera a partida e o relógio.")

	_novo_menu()
	Global.tempo_jogo = 0.0
	_check(SaveManager.salvar(_slot) and SaveManager.carregar(_slot) and not SaveManager.precisa_cutscene_inicio(),
		"Reabrir o mesmo slot não repete a cutscene, mesmo com seed/tempo zerados.")
	_check(LoadingScreen.mostrar(_mundo_path, SaveManager.precisa_cutscene_inicio()) == OK
		and LoadingScreen.padrao.visible and LoadingScreen.barra.value == 0.0,
		"Continuação exibe a tela padrão com progresso reiniciado.")
	if not _check(await _aguardar(_mundo_aberto), "Save em andamento carrega a cena."):
		return
	_check(not is_instance_valid(LoadingScreen._intro) and LoadingScreen.loading_ativo,
		"Nenhuma cutscene é instanciada ao continuar.")
	LoadingScreen.finalizar()
	if not _check(await _aguardar(func(): return not LoadingScreen.loading_ativo), "Continuação termina e libera o jogo."):
		return
	_novo_menu()

	_check(SaveManager.criar_novo_save(_slot_antigo), "Slot separado para testar compatibilidade.")
	Global.save_data["run"].erase("cutscene_inicio_pendente")
	_check(SaveManager.salvar(_slot_antigo) and SaveManager.carregar(_slot_antigo)
		and SaveManager.precisa_cutscene_inicio(), "Save antigo nunca iniciado ainda vê a abertura.")
	# Simula falha do gerador após a troca de cena. O mundo de teste permite
	# aguardar o sinal de falha sem depender da aleatoriedade da geração.
	_check(LoadingScreen.mostrar(_mundo_path, false) == OK, "Teste de falha do mapa iniciado.")
	if not _check(await _aguardar(_mundo_aberto), "Mundo de teste aberto antes da falha."):
		return
	LoadingScreen.ocultar()
	if not _check(await _aguardar(func():
		var atual := get_tree().current_scene
		return not LoadingScreen.loading_ativo and is_instance_valid(atual) and atual.scene_file_path == LoadingScreen.CENA_SLOTS
	), "Falha de geração retorna à tela de slots."):
		return
	_check(SaveManager.precisa_cutscene_inicio() and not get_tree().paused and not Global.contando_tempo,
		"Uma falha não perde a pendência ou inicia o relógio.")
	_novo_menu()
	Global.save_data["run"].erase("cutscene_inicio_pendente")
	Global.save_data["run"]["seed"] = 42
	Global.tempo_jogo = 12.0
	_check(SaveManager.salvar(_slot_antigo) and SaveManager.carregar(_slot_antigo)
		and not SaveManager.precisa_cutscene_inicio(), "Save antigo com progresso usa a tela padrão.")
	_check(LoadingScreen.mostrar("user://cena_ausente_carregamento.tscn", false) == ERR_FILE_NOT_FOUND
		and not LoadingScreen.loading_ativo and not get_tree().paused, "Recurso ausente não trava a interface.")
	_check(SaveManager.concluir_partida() and not SaveManager.precisa_cutscene_inicio()
		and SaveManager.caminho_cena_partida() == SaveManager.CENA_CREDITOS,
		"Save concluído mantém o caminho direto para os créditos.")
