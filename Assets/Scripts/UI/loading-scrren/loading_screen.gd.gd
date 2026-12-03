extends CanvasLayer

const CENA_INTRO := "res://Assets/Scenes/Cutscenes/cutscene.tscn"
const ANIMACAO_INTRO := &"transicao"
const CENA_SLOTS := "res://Assets/Scenes/UI/Interface/Save-sreen/save_screen.tscn"
# As mesmas pastas de templates utilizadas pelo WorldGenerator3D.
const PASTAS_SALAS := [
	"res://Assets/Scenes/3D/Mapa/rooms/combat/Sala-Grande",
	"res://Assets/Scenes/3D/Mapa/rooms/combat/Sala-Pequena",
	"res://Assets/Scenes/3D/Mapa/rooms/boss/pre-boss-room",
	"res://Assets/Scenes/3D/Mapa/rooms/boss/boss-link",
	"res://Assets/Scenes/3D/Mapa/rooms/upgrade",
]
const DURACAO_FADE := 0.35

@onready var tela: Control = $Tela
@onready var padrao: Control = $Tela/Padrao
@onready var barra: ProgressBar = $Tela/Padrao/ProgressBar
@onready var valor_progress: Label = $"Tela/Padrao/ProgressBar/valor-progress"

var loading_ativo: bool = false
var finalizacao_iniciada: bool = false
var _trocou_cena := false
var _retornando := false
var _pausa_anterior := false
var _foco_anterior: Control
var _intro: Control
var _animacao_intro: AnimationPlayer
var _tween: Tween
# Mantém as cenas no cache até o gerador consumir os templates.
var _recursos_salas: Array[PackedScene] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 200
	tela.hide()
	set_process_input(false)
	_atualizar_progresso(0.0)


func mostrar(caminho_cena: String, usar_cutscene: bool) -> Error:
	if loading_ativo:
		return ERR_BUSY
	if not ResourceLoader.exists(caminho_cena, "PackedScene"):
		return ERR_FILE_NOT_FOUND

	loading_ativo = true
	finalizacao_iniciada = false
	_trocou_cena = false
	_retornando = false
	_pausa_anterior = get_tree().paused
	_foco_anterior = get_viewport().gui_get_focus_owner()
	if is_instance_valid(_foco_anterior):
		_foco_anterior.release_focus()

	# Bloqueia o menu e o relógio enquanto o autoload continua processando.
	get_tree().paused = true
	Global.contando_tempo = false
	set_process_input(true)
	tela.modulate.a = 1.0
	padrao.visible = not usar_cutscene
	tela.show()
	barra.value = 0.0
	_atualizar_progresso(0.0)
	_carregar_partida.call_deferred(caminho_cena, usar_cutscene)
	return OK


func _input(_event: InputEvent) -> void:
	if loading_ativo:
		get_viewport().set_input_as_handled()


func _carregar_partida(caminho_cena: String, usar_cutscene: bool) -> void:
	# Dá tempo para desenhar a cobertura antes de começar a carregar.
	await get_tree().process_frame
	await get_tree().process_frame

	if usar_cutscene:
		var cena_intro: PackedScene = await _carregar_cena(CENA_INTRO, 0.0, 0.0)
		if not _iniciar_cutscene(cena_intro):
			push_warning("LoadingScreen: cutscene indisponível; usando a tela padrão.")
			padrao.show()

	# Os recursos são lidos em segundo plano, sem bloquear a animação.
	var cena: PackedScene = await _carregar_cena(caminho_cena, 0.0, 50.0)
	if cena == null:
		push_error("LoadingScreen: não foi possível carregar " + caminho_cena)
		ocultar()
		return

	# Além do game3d, as salas são carregadas sob demanda pelo gerador.
	# Antecipar esses recursos evita leituras pesadas depois da cutscene.
	if caminho_cena == SaveManager.CENA_JOGO:
		await _precarregar_salas()
	_atualizar_progresso(90.0)

	# Mesmo que o disco termine antes, a abertura transicao toca por inteiro.
	while is_instance_valid(_animacao_intro) and _animacao_intro.is_playing():
		await get_tree().process_frame

	# A última imagem da animação é preta. A materialização dos nós e a
	# geração procedural acontecem sob essa cobertura, na thread principal.
	await get_tree().process_frame
	await get_tree().process_frame
	var erro: Error = get_tree().change_scene_to_packed(cena)
	if erro != OK:
		push_error("LoadingScreen: falha na troca de cena: " + error_string(erro))
		ocultar()
		return

	_trocou_cena = true
	# O gerador precisa de um passo de física para validar o spawn seguro.
	# Ele chamará finalizar() assim que o jogador estiver posicionado.
	get_tree().paused = false


func _iniciar_cutscene(cena: PackedScene) -> bool:
	if cena == null:
		return false
	var instancia: Node = cena.instantiate()
	var controle := instancia as Control
	if controle == null:
		instancia.free()
		return false
	var animacao := controle.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if animacao == null or not animacao.has_animation(ANIMACAO_INTRO):
		instancia.free()
		return false
	if animacao.get_animation(ANIMACAO_INTRO).loop_mode != Animation.LOOP_NONE:
		instancia.free()
		return false

	_intro = controle
	_animacao_intro = animacao
	tela.add_child(_intro)
	_intro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	padrao.hide()
	_animacao_intro.play(ANIMACAO_INTRO)
	_animacao_intro.advance(0.0)
	return true


func _carregar_cena(caminho: String, inicio: float, fim: float) -> PackedScene:
	if not ResourceLoader.exists(caminho, "PackedScene"):
		return null
	var erro: Error = ResourceLoader.load_threaded_request(caminho, "PackedScene")
	if erro != OK:
		return null

	var progresso: Array = []
	while true:
		var estado := ResourceLoader.load_threaded_get_status(caminho, progresso)
		match estado:
			ResourceLoader.THREAD_LOAD_LOADED:
				_atualizar_progresso(fim)
				return ResourceLoader.load_threaded_get(caminho) as PackedScene
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				if not progresso.is_empty():
					_atualizar_progresso(lerpf(inicio, fim, clampf(float(progresso[0]), 0.0, 1.0)))
				await get_tree().process_frame
			ResourceLoader.THREAD_LOAD_FAILED:
				# Libera a solicitação concluída (sem esperar pela thread).
				ResourceLoader.load_threaded_get(caminho)
				return null
			_:
				return null
	return null


func _listar_cenas(pasta: String) -> PackedStringArray:
	var cenas := PackedStringArray()
	for entrada in ResourceLoader.list_directory(pasta):
		if entrada.ends_with("/"):
			cenas.append_array(_listar_cenas(pasta.path_join(entrada.trim_suffix("/"))))
		elif entrada.to_lower().ends_with(".tscn") or entrada.to_lower().ends_with(".scn"):
			cenas.append(pasta.path_join(entrada))
	return cenas


func _precarregar_salas() -> void:
	var caminhos := PackedStringArray()
	for pasta in PASTAS_SALAS:
		caminhos.append_array(_listar_cenas(pasta))
	caminhos.sort()
	for indice in range(caminhos.size()):
		var inicio: float = lerpf(50.0, 90.0, float(indice) / caminhos.size())
		var fim: float = lerpf(50.0, 90.0, float(indice + 1) / caminhos.size())
		var cena: PackedScene = await _carregar_cena(caminhos[indice], inicio, fim)
		if cena != null:
			_recursos_salas.append(cena)
		else:
			# O gerador já sabe descartar templates inválidos.
			push_warning("LoadingScreen: não foi possível antecipar " + caminhos[indice])


func _atualizar_progresso(valor: float) -> void:
	barra.value = maxf(barra.value, valor)
	valor_progress.text = "%d%%" % roundi(barra.value)


func finalizar() -> void:
	if not loading_ativo or finalizacao_iniciada or _retornando or not _trocou_cena:
		return
	finalizacao_iniciada = true
	# O spawn e a câmera já estão prontos. Mantém a partida congelada
	# até que a cobertura desapareça, sem contar tempo nem aceitar comandos.
	get_tree().paused = true
	Global.contando_tempo = false
	SaveManager.registrar_inicio_partida()
	_atualizar_progresso(100.0)
	_recursos_salas.clear()
	_finalizar_com_fade.call_deferred()


func _finalizar_com_fade() -> void:
	await get_tree().process_frame
	_tween = create_tween()
	_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.tween_property(tela, "modulate:a", 0.0, DURACAO_FADE)
	await _tween.finished
	_limpar()
	get_tree().paused = false
	Global.contando_tempo = not Global.partida_concluida()


func ocultar() -> void:
	# Chamado quando falha o recurso, a geração ou o spawn. A pendência
	# da primeira entrada só é consumida após um spawn bem-sucedido.
	if not loading_ativo or _retornando:
		return
	_retornando = true
	Global.contando_tempo = false
	if _trocou_cena:
		get_tree().paused = true
		_voltar_aos_saves.call_deferred()
	else:
		var foco := _foco_anterior
		var estava_pausado := _pausa_anterior
		_limpar()
		get_tree().paused = estava_pausado
		if is_instance_valid(foco) and foco.is_visible_in_tree():
			foco.grab_focus()


func _voltar_aos_saves() -> void:
	var erro: Error = get_tree().change_scene_to_file(CENA_SLOTS)
	if erro != OK:
		push_error("LoadingScreen: falha ao voltar aos saves: " + error_string(erro))
	_limpar()
	get_tree().paused = false


func _limpar() -> void:
	if _tween != null and _tween.is_running():
		_tween.kill()
	_tween = null
	if is_instance_valid(_intro):
		tela.remove_child(_intro)
		_intro.queue_free()
	_intro = null
	_animacao_intro = null
	_recursos_salas.clear()
	tela.hide()
	tela.modulate.a = 1.0
	padrao.show()
	loading_ativo = false
	finalizacao_iniciada = false
	_trocou_cena = false
	_retornando = false
	_foco_anterior = null
	set_process_input(false)
