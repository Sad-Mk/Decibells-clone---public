
extends Node

signal save_excluido(slot: int)

const CENA_JOGO := "res://Assets/Scenes/Game/game3d.tscn"
const CENA_CREDITOS := "res://Assets/Scenes/UI/Interface/Creditos/creditos.tscn"


func _enter_tree() -> void:
	add_to_group(&"audio_save")

# ============================================================
# CAMINHOS
# ============================================================

func get_save_path(slot: int) -> String:
	return "user://save_%s.json" % slot


func get_settings_path() -> String:
	return "user://settings.json"


# ============================================================
# VERIFICAR SAVE
# ============================================================

func save_exists(slot: int) -> bool:
	if slot < 0:
		return false

	return FileAccess.file_exists(get_save_path(slot))


func existe_save(slot: int) -> bool:
	return save_exists(slot)


# ============================================================
# CRIAR NOVA PARTIDA
# ============================================================

func criar_novo_save(slot: int) -> bool:
	if slot < 0:
		push_error("SaveManager: slot inválido.")
		return false

	# Uma partida vencida só pode dar lugar a outra após a exclusão explícita.
	if pegar_estatisticas(slot)["concluida"]:
		push_warning("SaveManager: exclua o save concluído antes de criar outro.")
		return false

	# Restaura todos os dados padrão do Global.
	Global.resetar_save_data()
	
	# Limpa a seed herdada de outro slot.
	if not Global.save_data.has("run") or typeof(Global.save_data["run"]) != TYPE_DICTIONARY:
		Global.save_data["run"] = {}

	Global.save_data["run"]["seed"] = 0
	Global.save_data["run"]["concluida"] = false
	Global.save_data["run"]["cutscene_inicio_pendente"] = true
	# Reinicia a economia e a progressão da nova partida.
	Global.save_data["run"]["dinheiro"] = 0
	Global.save_data["run"]["xp"] = 0
	Global.save_data["run"]["nivel"] = 1

	Global.current_slot = slot

	# Limpa dados temporários da partida anterior.
	Global.tempo_jogo = 0.0
	Global.contando_tempo = false
	Global.inimigos_mortos = 0

	return salvar(slot)


# ============================================================
# SALVAR PARTIDA
# ============================================================

func salvar(slot: int) -> bool:

	if slot < 0:
		push_error("SaveManager: slot inválido.")
		return false

	if not Global.save_data is Dictionary:
		push_error("SaveManager: save_data não é um Dictionary.")
		return false

	# ========================================================
	# SINCRONIZAR ESTATÍSTICAS DA PARTIDA
	# ========================================================

	var run_atual: Variant = Global.save_data.get("run", {})

	if not run_atual is Dictionary:
		run_atual = {}

	# Preserva o arquivo da vitória, inclusive se outro sistema tentar salvar
	# novamente durante a animação de morte do chefe ou nos créditos.
	var estatisticas_salvas: Dictionary = pegar_estatisticas(slot)
	if estatisticas_salvas["concluida"]:
		if not Global.partida_concluida() or slot != Global.current_slot:
			push_warning("SaveManager: não é permitido sobrescrever um save concluído.")
			return false
		Global.contando_tempo = false
		Global.tempo_jogo = float(estatisticas_salvas["tempo_jogo"])
		run_atual["tempo_jogo"] = Global.tempo_jogo
		return true

	if Global.partida_concluida():
		Global.contando_tempo = false
		Global.tempo_jogo = maxf(0.0, float(run_atual.get("tempo_jogo", Global.tempo_jogo)))

	# Tempo acumulado da partida.
	run_atual["tempo_jogo"] = Global.tempo_jogo

	# Quantidade de inimigos abatidos.
	run_atual["inimigos_mortos"] = int(Global.inimigos_mortos)

	Global.save_data["run"] = run_atual

	# ========================================================
	# PREPARAR DADOS PARA SALVAR
	# ========================================================

	# Cria uma cópia para não alterar os dados em memória.
	var dados_para_salvar: Dictionary = (
		Global.save_data.duplicate(true)
	)

	# A seed é armazenada como texto no JSON para preservar
	# os dígitos do inteiro de 64 bits.
	var run_data: Variant = dados_para_salvar.get("run", {})

	if run_data is Dictionary:
		if run_data.has("seed"):
			run_data["seed"] = str(run_data["seed"])

		dados_para_salvar["run"] = run_data

	# ========================================================
	# GRAVAR ARQUIVO
	# ========================================================

	var path: String = get_save_path(slot)
	var file := FileAccess.open(path, FileAccess.WRITE)

	if file == null:
		push_error(
			"SaveManager: não foi possível abrir o arquivo. Erro: "
			+ str(FileAccess.get_open_error())
		)
		return false

	var conteudo: String = JSON.stringify(
		dados_para_salvar,
		"\t",
		true
	)

	file.store_string(conteudo)
	file.flush()

	var erro: Error = file.get_error()
	file.close()

	if erro != OK:
		push_error(
			"SaveManager: erro ao gravar o slot %s: %s"
			% [slot, erro]
		)
		return false

	if not FileAccess.file_exists(path):
		push_error(
			"SaveManager: arquivo não encontrado após salvar."
		)
		return false

	Global.current_slot = slot

	print("SaveManager: slot %s salvo com sucesso." % slot)
	print("Tempo salvo: ", Global.tempo_jogo)
	print("Kills salvos: ", int(Global.inimigos_mortos))

	return true


# ============================================================
# CONCLUIR PARTIDA POR VITÓRIA
# ============================================================

func concluir_partida() -> bool:
	Global.contando_tempo = false

	var run_atual: Variant = Global.save_data.get("run", {})
	if not run_atual is Dictionary:
		run_atual = {}

	# Registra o tempo do golpe final apenas uma vez, mesmo em novas
	# tentativas de salvar antes da transição para os créditos.
	if not Global.partida_concluida():
		run_atual["tempo_jogo"] = maxf(0.0, Global.tempo_jogo)
		run_atual["concluida"] = true
	Global.tempo_jogo = maxf(0.0, float(run_atual.get("tempo_jogo", 0.0)))
	Global.save_data["run"] = run_atual

	# Permite testar a luta sem um arquivo de save ativo.
	if Global.current_slot < 0:
		return true
	return salvar(Global.current_slot)


func caminho_cena_partida() -> String:
	return CENA_CREDITOS if Global.partida_concluida() else CENA_JOGO


func precisa_cutscene_inicio() -> bool:
	return (
		not Global.partida_concluida()
		and bool(Global.save_data.get("run", {}).get("cutscene_inicio_pendente", false))
	)


func registrar_inicio_partida() -> void:
	# Independente da configuração do tutorial e da sala em que Sonata está.
	if not precisa_cutscene_inicio():
		return
	Global.save_data["run"]["cutscene_inicio_pendente"] = false
	if Global.current_slot >= 0 and not salvar(Global.current_slot):
		push_warning("SaveManager: não foi possível registrar a primeira entrada.")


func abrir_partida() -> Error:
	if LoadingScreen.loading_ativo:
		return ERR_BUSY
	var caminho := caminho_cena_partida()
	if not ResourceLoader.exists(caminho):
		return ERR_FILE_NOT_FOUND
	# Slots já concluídos continuam abrindo os créditos diretamente.
	if Global.partida_concluida():
		get_tree().paused = false
		return get_tree().change_scene_to_file(caminho)
	return LoadingScreen.mostrar(caminho, precisa_cutscene_inicio())

# ============================================================
# PROGRESSO DAS SALAS
# ============================================================

func registrar_progresso_sala(
	room_id: int,
	explorada: bool = false,
	limpa: bool = false
	) -> bool:

	if room_id < 0:
		push_warning("SaveManager: ID de sala inválido.")
		return false

	if Global.current_slot < 0:
		push_warning(
		    "SaveManager: nenhum slot válido para salvar a sala."
		)
		return false

	# Recupera os dados da partida.
	var run_data: Dictionary = {}
	var run_salvo: Variant = Global.save_data.get("run", {})

	if run_salvo is Dictionary:
		run_data = run_salvo

	# Recupera o progresso das salas.
	var progresso: Dictionary = {}
	var progresso_salvo: Variant = run_data.get(
		"room_progress",
		{}
	)

	if progresso_salvo is Dictionary:
		progresso = progresso_salvo

	# O ID é convertido em texto porque as chaves do JSON
	# são armazenadas como strings.
	var chave_sala: String = str(room_id)

	var sala_data: Dictionary = {}
	var sala_salva: Variant = progresso.get(chave_sala, {})

	if sala_salva is Dictionary:
		sala_data = sala_salva.duplicate(true)

	# O progresso é cumulativo: uma sala já explorada ou limpa
	# não volta para o estado anterior durante a mesma partida.
	sala_data["explored"] = (
		bool(sala_data.get("explored", false))
		or explorada
		or limpa
	)

	sala_data["cleared"] = (
		bool(sala_data.get("cleared", false))
		or limpa
	)

	progresso[chave_sala] = sala_data

	run_data["room_progress"] = progresso
	Global.save_data["run"] = run_data

	# Utiliza o sistema de salvamento que já existe.
	return salvar(Global.current_slot)

func pegar_progresso_sala(room_id: int) -> Dictionary:
	# Estado padrão para salas ainda sem progresso salvo.
	var resultado: Dictionary = {
		"explored": false,
		"cleared": false
	}

	if room_id < 0:
		return resultado

	var run_salvo: Variant = Global.save_data.get("run", {})

	if not run_salvo is Dictionary:
		return resultado

	var progresso_salvo: Variant = run_salvo.get(
		"room_progress",
		{}
	)

	if not progresso_salvo is Dictionary:
		return resultado

	var sala_salva: Variant = progresso_salvo.get(
		str(room_id),
		{}
	)

	if not sala_salva is Dictionary:
		return resultado

	resultado["explored"] = bool(
		sala_salva.get("explored", false)
	)

	resultado["cleared"] = bool(
		sala_salva.get("cleared", false)
	)

	# Uma sala limpa necessariamente foi explorada.
	if resultado["cleared"]:
		resultado["explored"] = true

	return resultado


# ============================================================
# CARREGAR PARTIDA
# ============================================================

func carregar(slot: int) -> bool:

	if slot < 0:
		push_error("SaveManager: slot inválido.")
		return false

	var path: String = get_save_path(slot)

	if not FileAccess.file_exists(path):
		push_error(
			"SaveManager: não existe save no slot %d." % slot
		)
		return false

	var file := FileAccess.open(path, FileAccess.READ)

	if file == null:
		push_error(
			"SaveManager: não foi possível ler o arquivo. Erro: "
			+ str(FileAccess.get_open_error())
		)
		return false

	var conteudo: String = file.get_as_text()
	file.close()

	var json := JSON.new()
	var erro_parse: Error = json.parse(conteudo)

	if erro_parse != OK:
		push_error(
			"SaveManager: JSON inválido na linha %s: %s"
			% [
				json.get_error_line(),
				json.get_error_message()
			]
		)
		return false

	var dados: Variant = json.data

	if not dados is Dictionary:
		push_error(
			"SaveManager: o arquivo não contém um Dictionary."
		)
		return false

	# ========================================================
	# RECUPERAR A SEED EXATA ANTES DE MESCLAR O SAVE
	# ========================================================

	var seed_texto: String = "0"
	var run_salvo: Variant = dados.get("run", {})

	if run_salvo is Dictionary:

		var seed_original: Variant = run_salvo.get("seed", "0")

		if seed_original is String:

			seed_texto = seed_original

		elif typeof(seed_original) == TYPE_INT:

			# Compatibilidade com saves antigos que
			# armazenavam a seed como inteiro.
			seed_texto = str(seed_original)

		elif typeof(seed_original) == TYPE_FLOAT:

			# Um save antigo pode já ter perdido precisão.
			# Não é possível recuperar os dígitos perdidos
			# apenas convertendo o número novamente.
			push_warning(
				"SaveManager: seed de save antigo foi armazenada "
				+ "como float. Verifique se ela perdeu precisão."
			)

			seed_texto = str(int(seed_original))

	# ========================================================
	# MESCLAR COM OS DADOS PADRÃO
	# ========================================================

	var padrao: Dictionary = Global.save_data_padrao

	Global.save_data = _mesclar_com_padrao(
		padrao,
		dados
	)

	# ========================================================
	# RESTAURAR A SEED COMO INTEIRO
	# ========================================================

	var run_carregado: Variant = Global.save_data.get("run", {})

	if not run_carregado is Dictionary:
		run_carregado = {}

	# Saves anteriores ao tutorial já são partidas em andamento.
	# Só uma run criada agora (ou ainda pendente) deve abrir a tela.
	if not run_salvo is Dictionary or not run_salvo.get("tutorial_inicio_pendente") is bool:
		run_carregado["tutorial_inicio_pendente"] = false

	if seed_texto.is_valid_int():

		run_carregado["seed"] = seed_texto.to_int()

	else:

		run_carregado["seed"] = 0

		push_warning(
			"SaveManager: seed inválida no arquivo."
		)

	# Saves antigos não tinham a flag. Um slot criado mas nunca iniciado
	# ainda deve ver a abertura; partidas com mapa/progresso não a repetem.
	if not run_salvo is Dictionary or not run_salvo.get("cutscene_inicio_pendente") is bool:
		run_carregado["cutscene_inicio_pendente"] = (
			not bool(run_carregado.get("concluida", false))
			and int(run_carregado.get("seed", 0)) == 0
			and float(run_carregado.get("tempo_jogo", 0.0)) <= 0.0
			and int(run_carregado.get("inimigos_mortos", 0)) == 0
			and run_carregado.get("room_progress", {}).is_empty()
		)

	Global.save_data["run"] = run_carregado
	# Restaura o tempo acumulado da partida.
	Global.tempo_jogo = maxf(
		0.0,
		float(run_carregado.get("tempo_jogo", 0.0))
	)

	# A contagem só será reativada em uma partida ainda em andamento.
	Global.contando_tempo = false

	print(
		"Tempo da partida restaurado: ",
		Global.tempo_jogo,
		" segundos"
	)
	Global.inimigos_mortos = maxf(
		0.0,
		float(run_carregado.get("inimigos_mortos", 0))
	)

	# ========================================================
	# CORREÇÃO DE DADOS ANTIGOS DO VIOLINO
	# ========================================================

	var violino: Dictionary = (
		Global.save_data["weapons"]["violino"]["projetil"]
	)

	if (
		violino["velocidade"] == 0.0
		and violino["alcance"] == 0.0
	):
		violino["velocidade"] = 12.0
		violino["alcance"] = 12.0
		violino["dispersao"] = 1.0

	Global.current_slot = slot

	# ========================================================
	# CONFERÊNCIA
	# ========================================================

	var seed_carregada: int = int(
		Global.save_data["run"]["seed"]
	)

	print("====================================")
	print("SAVE CARREGADO: SLOT ", slot)
	print("Arquivo: ", path)
	print("Seed recuperada: ", seed_carregada)

	if seed_carregada == 0 and not Global.partida_concluida():

		push_warning(
			"SaveManager: a seed está zerada. "
			+ "Verifique se ela foi salva no arquivo JSON."
		)

	elif seed_carregada != 0:

		print("Seed válida recuperada do save.")

	print("====================================")

	return true

# ============================================================
# COMPLETAR DADOS AUSENTES
# ============================================================

func _mesclar_com_padrao(
	padrao: Dictionary,
	salvo: Dictionary
	) -> Dictionary:
	var resultado: Dictionary = padrao.duplicate(true)

	for chave in salvo.keys():
		if not resultado.has(chave):
			# Preserva campos adicionais de saves mais recentes.
			resultado[chave] = salvo[chave]
			continue

		var valor_padrao = resultado[chave]
		var valor_salvo = salvo[chave]

		if valor_padrao is Dictionary and valor_salvo is Dictionary:
			resultado[chave] = _mesclar_com_padrao(
				valor_padrao,
				valor_salvo
			)

		elif typeof(valor_padrao) == typeof(valor_salvo):
			resultado[chave] = valor_salvo

		elif (
			typeof(valor_padrao) in [TYPE_INT, TYPE_FLOAT]
			and typeof(valor_salvo) in [TYPE_INT, TYPE_FLOAT]
		):
			resultado[chave] = valor_salvo

		# Se o tipo estiver incorreto, mantém o padrão.

	return resultado


# ============================================================
# DELETAR SAVE
# ============================================================

func deletar_save(slot: int) -> bool:
	if slot < 0:
		return false

	var path: String = get_save_path(slot)

	if not FileAccess.file_exists(path):
		return false

	var erro: Error = DirAccess.remove_absolute(
		ProjectSettings.globalize_path(path)
	)

	if erro != OK:
		push_error(
			"SaveManager: erro ao deletar o slot %s: %s"
			% [slot, erro]
		)
		return false

	print("SaveManager: slot %s deletado." % slot)
	if Global.current_slot == slot:
		Global.contando_tempo = false
		Global.current_slot = -1
	save_excluido.emit(slot)
	return true


# ============================================================
# ENCERRAR PARTIDA POR MORTE
# ============================================================

func encerrar_partida_por_morte() -> bool:
	var slot: int = Global.current_slot

	# Dano residual depois da vitória não deve apagar o tempo registrado.
	if Global.partida_concluida() or pegar_estatisticas(slot)["concluida"]:
		Global.contando_tempo = false
		return false

	if slot < 0:
		push_warning(
			"SaveManager: não há slot ativo para excluir."
		)
		return false

	# Apaga somente o save da partida atual.
	if not deletar_save(slot):
		push_warning(
			"SaveManager: não foi possível excluir o slot da partida."
		)
		return false

	# Impede que o jogo continue salvando a partida encerrada.
	Global.contando_tempo = false
	Global.current_slot = -1

	print(
		"SaveManager: partida encerrada por morte. Slot: ",
		slot
	)

	return true

# ============================================================
# CONSULTAR MORTES
# ============================================================

func pegar_mortes(slot: int) -> int:
	var path: String = get_save_path(slot)

	if not FileAccess.file_exists(path):
		return 0

	var file := FileAccess.open(path, FileAccess.READ)

	if file == null:
		return 0

	var conteudo: String = file.get_as_text()
	file.close()

	var dados = JSON.parse_string(conteudo)

	if not dados is Dictionary:
		return 0

	var run = dados.get("run", {})

	if not run is Dictionary:
		return 0

	return int(run.get("mortes", 0))

# ========================================================
# ESTATÍSTICAS DA PARTIDA PARA A TELA DE SLOTS
# ========================================================

func pegar_estatisticas(slot: int) -> Dictionary:

	var resultado: Dictionary = {
		"tempo_jogo": 0.0,
		"concluida": false,
		"kills": 0,
		"salas_limpas": 0
	}

	if slot < 0:
		return resultado

	var path: String = get_save_path(slot)

	if not FileAccess.file_exists(path):
		return resultado

	var file := FileAccess.open(path, FileAccess.READ)

	if file == null:
		return resultado

	var conteudo: String = file.get_as_text()
	file.close()

	var dados: Variant = JSON.parse_string(conteudo)

	if not dados is Dictionary:
		return resultado

	var run_data: Variant = dados.get("run", {})

	if not run_data is Dictionary:
		return resultado

	var conclusao: Variant = run_data.get("concluida", false)
	resultado["concluida"] = conclusao is bool and conclusao

	# Tempo total da partida.
	resultado["tempo_jogo"] = maxf(
		0.0,
		float(run_data.get("tempo_jogo", 0.0))
	)

	# Total de inimigos abatidos.
	resultado["kills"] = maxi(
		0,
		int(run_data.get("inimigos_mortos", 0))
	)

	# Conta apenas as salas realmente concluídas.
	var progresso: Variant = run_data.get(
		"room_progress",
		{}
	)

	var salas_limpas: int = 0

	if progresso is Dictionary:
		for registro in progresso.values():

			if not registro is Dictionary:
				continue

			if bool(registro.get("cleared", false)):
				salas_limpas += 1

	resultado["salas_limpas"] = salas_limpas

	return resultado

# ============================================================
# CONFIGURAÇÕES
# ============================================================

func salvar_config() -> bool:
	var file := FileAccess.open(
		get_settings_path(),
		FileAccess.WRITE
	)

	if file == null:
		push_error("SaveManager: não foi possível salvar as configurações.")
		return false

	file.store_string(JSON.stringify(Global.settings_data, "\t", true))
	file.flush()

	var erro: Error = file.get_error()
	file.close()

	return erro == OK


func carregar_config() -> bool:
	var path: String = get_settings_path()

	if not FileAccess.file_exists(path):
		return false

	var file := FileAccess.open(path, FileAccess.READ)

	if file == null:
		return false

	var conteudo: String = file.get_as_text()
	file.close()

	var dados = JSON.parse_string(conteudo)

	if not dados is Dictionary:
		push_error("SaveManager: configurações inválidas.")
		return false

	Global.settings_data = _mesclar_com_padrao(
		Global.settings_data,
		dados
	)

	return true
