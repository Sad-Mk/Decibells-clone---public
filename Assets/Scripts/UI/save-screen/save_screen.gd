extends Control

const MAX_PAGINAS: int = 3
const TEMPO_MENSAGEM: float = 1.2
const TAMANHO_ICONE_ITEM: int = 28

var pagina_atual: int = 1
var slot_para_excluir: int = 0
var _focus_before_confirmation: Control
var _confirmation_focus_modes: Dictionary = {}

@onready var pagina_esquerda: Control = $PaginaEsquerda
@onready var pagina_direita: Control = $PaginaDireita

@onready var label_titulo_esq: Label = $PaginaEsquerda/SlotUI_Esquerda/LabelTitulo
@onready var container_existente_esq: Control = $PaginaEsquerda/SlotUI_Esquerda/ContainerSaveExistente
@onready var btn_criar_esq: Button = $PaginaEsquerda/SlotUI_Esquerda/BtnCriarSave
@onready var btn_continuar_esq: Button = $PaginaEsquerda/SlotUI_Esquerda/ContainerSaveExistente/BtnContinuar
@onready var btn_excluir_esq: Button = $PaginaEsquerda/SlotUI_Esquerda/ContainerSaveExistente/BtnExcluir

@onready var label_titulo_dir: Label = $PaginaDireita/SlotUI_Direita/LabelTitulo
@onready var container_existente_dir: Control = $PaginaDireita/SlotUI_Direita/ContainerSaveExistente
@onready var btn_criar_dir: Button = $PaginaDireita/SlotUI_Direita/BtnCriarSave
@onready var btn_continuar_dir: Button = $PaginaDireita/SlotUI_Direita/ContainerSaveExistente/BtnContinuar
@onready var btn_excluir_dir: Button = $PaginaDireita/SlotUI_Direita/ContainerSaveExistente/BtnExcluir

@onready var btn_pagina_anterior: Button = $NavNavegacao/BtnPaginaAnterior
@onready var btn_proxima_pagina: Button = $NavNavegacao/BtnProximaPagina
@onready var label_pagina_atual: Label = $NavNavegacao/LabelPaginaAtual
@onready var animated_sprite_2d_book: AnimatedSprite2D = $AnimatedSprite2D_Book

@onready var confirmacao: CanvasLayer = $Confirmacao
@onready var msg_sucesso: CanvasLayer = $"Msg-sucesso"
@onready var timer_mensagem: Timer = $"Msg-sucesso/timer-mensagem"
@onready var voltar: Button = $voltar


func _ready() -> void:
	_configurar_interface()
	_conectar_sinais()
	atualizar_livro()


func _configurar_interface() -> void:
	confirmacao.visible = false
	msg_sucesso.visible = false


func _conectar_sinais() -> void:
	# Navegação
	btn_proxima_pagina.pressed.connect(_on_btn_proxima_pagina_pressed)
	btn_pagina_anterior.pressed.connect(_on_btn_pagina_anterior_pressed)

	# Página esquerda
	btn_criar_esq.pressed.connect(_on_btn_criar_esquerda_pressed)
	btn_continuar_esq.pressed.connect(_on_btn_continuar_esquerda_pressed)
	btn_excluir_esq.pressed.connect(_on_btn_excluir_esquerda_pressed)

	# Página direita
	btn_criar_dir.pressed.connect(_on_btn_criar_direita_pressed)
	btn_continuar_dir.pressed.connect(_on_btn_continuar_direita_pressed)
	btn_excluir_dir.pressed.connect(_on_btn_excluir_direita_pressed)

	# Confirmação
	var btn_cancelar_confirmacao: Button = confirmacao.get_node_or_null(
		"Panel-confirmacao/buttons/cancelar"
	)

	var btn_excluir_confirmacao: Button = confirmacao.get_node_or_null(
		"Panel-confirmacao/buttons/excluir"
	)

	if btn_cancelar_confirmacao:
		btn_cancelar_confirmacao.pressed.connect(
			_on_cancelar_confirmacao_pressed
		)

	if btn_excluir_confirmacao:
		btn_excluir_confirmacao.pressed.connect(
			_on_excluir_confirmado_pressed
		)

	# Mensagem
	if timer_mensagem:
		timer_mensagem.timeout.connect(
			_on_timer_mensagem_timeout
		)

	# Voltar
	voltar.pressed.connect(_on_voltar_pressed)


func obter_slot_esquerdo() -> int:
	return (pagina_atual * 2) - 1


func obter_slot_direito() -> int:
	return pagina_atual * 2


func atualizar_livro() -> void:
	label_pagina_atual.text = "Página %d / %d" % [pagina_atual, MAX_PAGINAS]
	btn_pagina_anterior.visible = pagina_atual > 1
	btn_proxima_pagina.visible = pagina_atual < MAX_PAGINAS
	btn_pagina_anterior.disabled = false
	btn_proxima_pagina.disabled = false

	atualizar_slot_ui(
		obter_slot_esquerdo(), label_titulo_esq, container_existente_esq, btn_criar_esq
	)
	atualizar_slot_ui(
		obter_slot_direito(), label_titulo_dir, container_existente_dir, btn_criar_dir
	)


func atualizar_slot_ui(
	slot_num: int,
	label_titulo: Label,
	container_existente: Control,
	btn_criar: Button
) -> void:
	label_titulo.text = "Espaço %d" % slot_num
	var tem_save: bool = SaveManager.save_exists(slot_num)
	container_existente.visible = tem_save
	btn_criar.visible = not tem_save

	# Lê o próprio slot, sem carregar seus dados na partida em andamento.
	var dados_save: Dictionary = _ler_dados_save(slot_num) if tem_save else {}
	var run: Dictionary = _subdicionario(dados_save, "run")
	var conclusao: Variant = run.get("concluida", false)
	var concluida: bool = conclusao is bool and conclusao
	var btn_continuar: Button = container_existente.get_node("BtnContinuar")
	var label_tempo: Label = container_existente.get_node("LabelTempoDeJogo")
	if concluida:
		label_titulo.text += " — Concluído"
	btn_continuar.text = "Créditos" if concluida else "Jogar"
	btn_continuar.tooltip_text = "Exclua este save para iniciar uma nova partida." if concluida else ""
	label_tempo.text = "Tempo final:" if concluida else "Tempo de jogo:"
	var melhorias: Dictionary = _subdicionario(dados_save, "melhorias")
	var tempo: Label = container_existente.get_node("LabelTempoDeJogo/valor_tempoDeJogo")
	tempo.text = _formatar_tempo(float(run.get("tempo_jogo", 0.0)))

	var nivel_folego: Label = container_existente.get_node("Melhorias/NivelFolego")
	var nivel_ritmo: Label = container_existente.get_node("Melhorias/NivelRitmo")
	var nivel_finesse: Label = container_existente.get_node("Melhorias/NivelFinesse")
	nivel_folego.text = "Nível Fôlego: %d" % _obter_nivel_categoria(melhorias, "folego")
	nivel_ritmo.text = "Nível Ritmo: %d" % _obter_nivel_categoria(melhorias, "ritmo")
	nivel_finesse.text = "Nível Finesse: %d" % _obter_nivel_categoria(melhorias, "finesse")
	_atualizar_itens(container_existente, dados_save)


func _obter_nivel_categoria(melhorias: Dictionary, categoria: String) -> int:
	var nivel: Variant = melhorias.get(categoria, 0)
	if nivel is int or nivel is float:
		return maxi(0, int(nivel))
	return 0


func _atualizar_itens(container_existente: Control, dados_save: Dictionary) -> void:
	var rolagem: ScrollContainer = container_existente.get_node("ItensComprados/Rolagem")
	var grade: GridContainer = rolagem.get_node("Grade")
	var vazio: Label = container_existente.get_node("ItensComprados/Vazio")
	for filho in grade.get_children():
		grade.remove_child(filho)
		filho.queue_free()
	rolagem.scroll_vertical = 0

	var inventario: Dictionary = _subdicionario(dados_save, "inventory")
	var itens: Variant = inventario.get("itens", [])
	if itens is Array:
		for id in itens:
			if not (id is String or id is StringName):
				continue
			var item: ItemLoja = InventarioManager.CATALOGO.obter_item(StringName(id))
			var celula: Button = Button.new()
			celula.custom_minimum_size = Vector2(TAMANHO_ICONE_ITEM + 8, TAMANHO_ICONE_ITEM + 8)
			celula.expand_icon = true
			celula.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			celula.focus_mode = Control.FOCUS_NONE
			celula.add_theme_constant_override("icon_max_width", TAMANHO_ICONE_ITEM)
			if item != null:
				celula.icon = item.obter_icone()
				celula.tooltip_text = item.nome + "\n" + item.descricao
				if celula.icon == null:
					celula.text = "?"
			else:
				celula.text = "?"
				celula.tooltip_text = "Item indisponível: " + String(id)
			grade.add_child(celula)

	vazio.visible = grade.get_child_count() == 0
	rolagem.visible = not vazio.visible


func _formatar_tempo(tempo: float) -> String:
	var total_segundos: int = maxi(0, int(tempo))
	return "%02d:%02d" % [floori(float(total_segundos) / 60.0), total_segundos % 60]


func _ler_dados_save(slot_num: int) -> Dictionary:
	var caminho: String = SaveManager.get_save_path(slot_num)
	if not FileAccess.file_exists(caminho):
		return {}
	var arquivo: FileAccess = FileAccess.open(caminho, FileAccess.READ)
	if arquivo == null:
		return {}
	var dados: Variant = JSON.parse_string(arquivo.get_as_text())
	arquivo.close()
	if dados is Dictionary:
		return dados
	return {}


func _subdicionario(dados: Dictionary, chave: String) -> Dictionary:
	var valor: Variant = dados.get(chave, {})
	if valor is Dictionary:
		return valor
	return {}


# ============================================================
# NAVEGAÇÃO ENTRE PÁGINAS
# ============================================================

func _on_btn_proxima_pagina_pressed() -> void:
	if pagina_atual >= MAX_PAGINAS:
		return

	pagina_atual += 1
	transicionar_pagina("pagenext")

func _on_btn_pagina_anterior_pressed() -> void:
	if pagina_atual <= 1:
		return

	pagina_atual -= 1
	transicionar_pagina("pageback")

func transicionar_pagina(nome_animacao: String) -> void:
	desabilitar_navegacao()

	await _fade_out_paginas()

	# Esconde as páginas durante a animação do livro
	pagina_esquerda.visible = false
	pagina_direita.visible = false

	# Animação do livro
	if _animacao_do_livro_existe(nome_animacao):
		animated_sprite_2d_book.play(nome_animacao)
		await animated_sprite_2d_book.animation_finished

	# Atualiza os slots
	atualizar_livro()

	# Mostra novamente as páginas
	pagina_esquerda.visible = true
	pagina_direita.visible = true

	await _fade_in_paginas()

func desabilitar_navegacao() -> void:
	btn_pagina_anterior.disabled = true
	btn_proxima_pagina.disabled = true

	btn_pagina_anterior.visible = false
	btn_proxima_pagina.visible = false

func _animacao_do_livro_existe(nome_animacao: String) -> bool:
	return (
		animated_sprite_2d_book
		and animated_sprite_2d_book.sprite_frames
		and animated_sprite_2d_book.sprite_frames.has_animation(nome_animacao)
	)

func _fade_out_paginas() -> Signal:
	var tween := create_tween().set_parallel(true)

	tween.tween_property(
		pagina_esquerda,
		"modulate:a",
		0.0,
		0.25
	)

	tween.tween_property(
		pagina_direita,
		"modulate:a",
		0.0,
		0.25
	)

	return tween.finished

func _fade_in_paginas() -> Signal:
	var tween := create_tween().set_parallel(true)

	tween.tween_property(
		pagina_esquerda,
		"modulate:a",
		1.0,
		0.25
	)

	tween.tween_property(
		pagina_direita,
		"modulate:a",
		1.0,
		0.25
	)

	return tween.finished


# ============================================================
# CRIAÇÃO DE SAVE
# ============================================================

func _on_btn_criar_esquerda_pressed() -> void:
	criar_novo_save_no_slot(obter_slot_esquerdo())

func _on_btn_criar_direita_pressed() -> void:
	criar_novo_save_no_slot(obter_slot_direito())


func criar_novo_save_no_slot(slot_num: int) -> void:
	if not SaveManager.criar_novo_save(slot_num):
		push_error(
			"Não foi possível criar o save no slot %d." % slot_num
		)
		return

	atualizar_livro()



# ============================================================
# CONTINUAR SAVE
# ============================================================

func _on_btn_continuar_esquerda_pressed() -> void:
	carregar_slot(obter_slot_esquerdo())

func _on_btn_continuar_direita_pressed() -> void:
	carregar_slot(obter_slot_direito())

func carregar_slot(slot_num: int) -> void:
	if LoadingScreen.loading_ativo:
		return

	# ========================================================
	# CARREGAR O SAVE
	# ========================================================

	if not SaveManager.carregar(slot_num):
		push_error(
			"Não foi possível carregar o slot %d." % slot_num
		)
		return

	# Garante que o gerador salve no slot correto.
	Global.current_slot = slot_num

	print("Save carregado com sucesso: slot ", slot_num)

	# ========================================================
	# CONFERIR A SEED SALVA
	# ========================================================

	var run_data: Variant = Global.save_data.get("run", {})
	var seed_salva: int = 0

	if run_data is Dictionary:
		seed_salva = int(run_data.get("seed", 0))

	if not Global.partida_concluida():
		print("Seed antes de abrir game3d: ", seed_salva)

		if seed_salva == 0:
			push_warning(
				"O save não possui uma seed válida. "
				+ "O gerador poderá criar um novo mapa."
			)

	# ========================================================
	# ABRIR O JOGO
	# ========================================================

	var caminho_cena: String = SaveManager.caminho_cena_partida()
	var erro: Error = SaveManager.abrir_partida()

	if erro != OK:
		push_error(
			"Falha ao abrir a cena %s. Código: %d"
			% [caminho_cena, erro]
		)


# ============================================================
# EXCLUSÃO DE SAVE
# ============================================================

func _on_btn_excluir_esquerda_pressed() -> void:
	solicitar_exclusao(obter_slot_esquerdo())

func _on_btn_excluir_direita_pressed() -> void:
	solicitar_exclusao(obter_slot_direito())

func solicitar_exclusao(slot_num: int) -> void:
	slot_para_excluir = slot_num
	mostrar_confirmacao()

func _on_excluir_confirmado_pressed() -> void:
	var excluido: bool = SaveManager.deletar_save(slot_para_excluir)

	ocultar_confirmacao()
	if excluido:
		mostrar_mensagem()
	atualizar_livro()


# ============================================================
# CONFIRMAÇÃO
# ============================================================

func mostrar_confirmacao() -> void:
	if confirmacao.visible:
		return
	_focus_before_confirmation = get_viewport().gui_get_focus_owner()
	_confirmation_focus_modes.clear()
	for child in find_children("*", "BaseButton", true, false):
		var button := child as BaseButton
		if not confirmacao.is_ancestor_of(button):
			_confirmation_focus_modes[button] = button.focus_mode
			button.focus_mode = Control.FOCUS_NONE
	confirmacao.visible = true
	voltar.visible = false
	confirmacao.get_node("Panel-confirmacao/buttons/cancelar").grab_focus()

func ocultar_confirmacao() -> void:
	confirmacao.visible = false
	voltar.visible = true
	for button in _confirmation_focus_modes:
		if is_instance_valid(button):
			button.focus_mode = _confirmation_focus_modes[button]
	_confirmation_focus_modes.clear()
	if is_instance_valid(_focus_before_confirmation) and _focus_before_confirmation.is_visible_in_tree():
		_focus_before_confirmation.grab_focus()
	elif SettingsManager.using_controller:
		SettingsManager.focus_first(self)
	_focus_before_confirmation = null

func _on_cancelar_confirmacao_pressed() -> void:
	ocultar_confirmacao()

# ============================================================
# BOTÃO VOLTAR
# ============================================================

func _on_voltar_pressed() -> void:
	get_tree().change_scene_to_file(
		"res://Assets/Scenes/UI/Interface/Tela-inicial/initial_screen.tscn"
	)

# ============================================================
# MENSAGEM DE SUCESSO
# ============================================================

func mostrar_mensagem() -> void:
	msg_sucesso.visible = true
	timer_mensagem.start(TEMPO_MENSAGEM)

func _on_timer_mensagem_timeout() -> void:
	msg_sucesso.visible = false
