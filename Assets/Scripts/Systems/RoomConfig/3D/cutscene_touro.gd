extends CanvasLayer
## Apresentação única por arena; o relógio do moveset comanda título e câmera.

const HUDS: Array[String] = [
	"RhythmSystem", "LifeAndBreath", "SkillsCooldown", "EconomiaHud",
	"MinimapUI", "RunTimeHUD"
]

@export_group("Título")
@export_range(0.0, 3.0, 0.05) var atraso_titulo: float = 0.65
@export_range(0.1, 2.0, 0.05) var fade_entrada: float = 0.8
@export_range(0.1, 2.0, 0.05) var fade_saida: float = 0.8
@export_group("Câmera")
@export_range(0.1, 2.0, 0.05) var duracao_retorno_camera: float = 0.65

@onready var _conteudo: Control = $Conteudo
@onready var _camera: Camera3D = get_parent().get_node_or_null("CameraAnchor/Camera3D") as Camera3D

var _jogador: Node3D
var _touro: Node3D
var _hud_visibilidade: Dictionary = {}
var _ativa: bool = false
var _iniciada: bool = false
var _concluida: bool = false
var _duracao: float = 0.0
var _prazo_restante: float = 0.0


func _ready() -> void:
	visible = false
	set_process(false)
	if get_parent().has_signal(&"combate_encerrado"):
		get_parent().connect(&"combate_encerrado", encerrar_apresentacao)


func preparar_entrada(jogador: Node3D) -> bool:
	if _concluida or not is_instance_valid(jogador) or jogador.get("morto") == true:
		return false
	if not jogador.has_method(&"definir_cutscene_touro_ativa"):
		return false
	var sala := get_parent()
	if sala.has_method(&"is_cleared") and bool(sala.call(&"is_cleared")):
		return false
	if _ativa:
		return _jogador == jogador
	if get_tree().has_group(&"cutscene_touro_ativa"):
		return false
	_jogador = jogador
	_ativa = true
	# Proteção contra arena/spawner mal configurado: jamais travar o jogo
	# esperando indefinidamente o chefe. O prazo é renovado no spawn.
	_prazo_restante = 4.0
	add_to_group(&"cutscene_touro_ativa")
	_jogador.call(&"definir_cutscene_touro_ativa", true)
	_ocultar_hud()
	set_process(true)
	return true


func iniciar_apresentacao(touro: Node3D, jogador: Node3D, duracao: float) -> bool:
	if _iniciada or not is_instance_valid(touro) or duracao <= 0.0:
		return false
	if not is_instance_valid(_camera) or not _camera.has_method(&"iniciar_foco_touro"):
		encerrar_apresentacao()
		return false
	if not preparar_entrada(jogador):
		return false
	_touro = touro
	_iniciada = true
	_duracao = duracao
	_prazo_restante = duracao + 2.0
	_conteudo.modulate.a = 0.0
	visible = true
	_camera.call(&"iniciar_foco_touro", touro)
	return true


func atualizar_apresentacao(tempo: float) -> void:
	if not _ativa or not _iniciada:
		return
	# O título aparece no começo do grito e desaparece antes do combate.
	var restante := maxf(0.0, _duracao - tempo)
	var entrada := smoothstep(0.0, fade_entrada, tempo - atraso_titulo)
	var saida := smoothstep(0.0, fade_saida, restante)
	_conteudo.modulate.a = entrada * saida
	if is_instance_valid(_camera):
		_camera.call(&"atualizar_foco_touro", smoothstep(0.0, duracao_retorno_camera, restante))


func apresentacao_ativa() -> bool:
	return _ativa and _iniciada


func _process(delta: float) -> void:
	_prazo_restante -= delta
	if (
		not is_instance_valid(_jogador)
		or not _jogador.is_inside_tree()
		or _jogador.get("morto") == true
		or (_iniciada and (
			not is_instance_valid(_touro) or not _touro.is_inside_tree()
			or _touro.is_queued_for_deletion()
		))
		or (_iniciada and (not is_instance_valid(_camera) or not _camera.is_inside_tree()))
		or _prazo_restante <= 0.0
	):
		encerrar_apresentacao()


func _ocultar_hud() -> void:
	var jogo := get_tree().current_scene
	if jogo == null:
		return
	for caminho in HUDS:
		var hud := jogo.get_node_or_null(caminho)
		if hud is CanvasLayer or hud is CanvasItem:
			_hud_visibilidade[hud] = hud.get("visible")
			hud.set("visible", false)


func encerrar_apresentacao() -> void:
	if not _ativa:
		return
	_ativa = false
	_concluida = true
	visible = false
	set_process(false)
	remove_from_group(&"cutscene_touro_ativa")
	if (
		is_instance_valid(_camera) and _camera.is_inside_tree()
		and _camera.has_method(&"encerrar_foco_touro")
	):
		_camera.call(&"encerrar_foco_touro")
	for hud in _hud_visibilidade:
		if is_instance_valid(hud) and hud.is_inside_tree():
			hud.set("visible", _hud_visibilidade[hud])
	_hud_visibilidade.clear()
	if is_instance_valid(_jogador) and _jogador.is_inside_tree():
		_jogador.call(&"definir_cutscene_touro_ativa", false)
	_jogador = null
	_touro = null


func _exit_tree() -> void:
	encerrar_apresentacao()
