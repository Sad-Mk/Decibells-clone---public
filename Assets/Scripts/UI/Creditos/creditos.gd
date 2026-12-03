extends Control

const MENU := "res://Assets/Scenes/UI/Interface/Tela-inicial/initial_screen.tscn"
const AREA_CREDITOS := Rect2(360.0, 335.0, 1200.0, 400.0)

@export_category("Apresentação dos créditos")
@export_range(10.0, 150.0, 1.0) var velocidade_rolagem: float = 42.0
@export_range(0.0, 10.0, 0.1) var tempo_mensagem_inicial: float = 3.0
@export_range(0.1, 3.0, 0.1) var tempo_transicao: float = 0.7

@onready var voltar: Button = %Voltar
@onready var fundo: TextureRect = %Fundo
@onready var mascara_mensagem: Polygon2D = %MascaraMensagem
@onready var janela_creditos: Control = %JanelaCreditos
@onready var conteudo: VBoxContainer = %Conteudo

var _rolando: bool = false
var _finalizado: bool = false
var _saindo: bool = false


func _ready() -> void:
	Global.contando_tempo = false
	CursorManager.usar_cursor_menu()
	voltar.grab_focus()
	set_process(false)
	mascara_mensagem.modulate.a = 0.0
	janela_creditos.hide()
	resized.connect(_ajustar_layout)
	_ajustar_layout()

	# O AudioManager já escolhe a faixa do menu ao entrar nesta cena.
	# Primeiro mostra a arte completa; depois esconde apenas a mensagem desenhada.
	var entrada := create_tween()
	entrada.tween_interval(tempo_mensagem_inicial)
	entrada.tween_property(mascara_mensagem, "modulate:a", 1.0, tempo_transicao)
	entrada.tween_callback(_iniciar_rolagem)


func _process(delta: float) -> void:
	if not _rolando or _saindo:
		return
	conteudo.position.y -= velocidade_rolagem * (size.y / 720.0) * delta
	if conteudo.position.y + conteudo.size.y <= 0.0:
		_finalizar_rolagem()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_on_voltar_pressed()


func _ajustar_layout() -> void:
	var progresso := 0.0
	if _rolando:
		var percurso := janela_creditos.size.y + conteudo.size.y
		progresso = (janela_creditos.size.y - conteudo.position.y) / maxf(percurso, 1.0)

	# A máscara acompanha o mesmo KEEP_ASPECT_COVERED usado pela imagem.
	var tamanho_imagem := fundo.texture.get_size()
	var escala := maxf(size.x / tamanho_imagem.x, size.y / tamanho_imagem.y)
	var origem := (size - tamanho_imagem * escala) * 0.5
	mascara_mensagem.position = origem
	mascara_mensagem.scale = Vector2.ONE * escala
	janela_creditos.position = origem + AREA_CREDITOS.position * escala
	janela_creditos.size = AREA_CREDITOS.size * escala
	conteudo.size.x = janela_creditos.size.x
	conteudo.size.y = conteudo.get_combined_minimum_size().y
	if not _finalizado:
		conteudo.position.y = lerpf(janela_creditos.size.y, -conteudo.size.y, progresso)


func _iniciar_rolagem() -> void:
	conteudo.position.y = janela_creditos.size.y
	janela_creditos.show()
	_rolando = true
	set_process(true)


func _finalizar_rolagem() -> void:
	_rolando = false
	_finalizado = true
	set_process(false)
	janela_creditos.hide()
	# Deixa a tela de parabéns visível até o jogador voltar ao menu.
	var saida := create_tween()
	saida.tween_property(mascara_mensagem, "modulate:a", 0.0, tempo_transicao)


func _on_voltar_pressed() -> void:
	if _saindo:
		return
	_saindo = true
	voltar.disabled = true
	var resultado := get_tree().change_scene_to_file(MENU)
	if resultado != OK:
		_saindo = false
		voltar.disabled = false
		push_error("Não foi possível voltar ao menu: %s" % error_string(resultado))

