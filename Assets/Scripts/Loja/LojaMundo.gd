extends Node3D
## Objeto 3D da loja. A interação usa o grupo que o player já possui.

@export var tela_loja_scene: PackedScene = preload("res://Assets/Scenes/Loja/TelaLoja.tscn")
@export_flags_3d_physics var mascara_jogador: int = 0xFFFFFFFF

@export_category("Visual da loja")
## Arte da loja inteira com o Mr. Timbre escondido.
@export var textura_loja_fechada: Texture2D
## Arte da loja inteira com o Mr. Timbre do lado de fora.
@export var textura_loja_aberta: Texture2D
## Desmarque para abrir o visual somente enquanto a tela 2D estiver aberta.
@export var abrir_ao_aproximar: bool = true

@onready var sprite: Sprite3D = $Sprite3D
@onready var placa_provisoria: Label3D = $PlacaProvisoria
@onready var area: Area3D = $AreaInteracao
@onready var indicador: Label3D = $IndicadorInteracao

var _sala: Node3D = null
var _jogador: Node3D = null
var _tela: Node = null
var _tela_aberta: bool = false
var _visual_aberto: bool = false
var _textura_original: Texture2D


func configurar_sala(sala: Node3D) -> void:
	_sala = sala


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_to_group(&"loja_mundo")
	area.collision_mask = mascara_jogador
	area.body_entered.connect(_ao_entrar)
	area.body_exited.connect(_ao_sair)
	_textura_original = sprite.texture
	_atualizar_visual()
	indicador.hide()
	set_process(false)
	if not InputMap.has_action(&"interact"):
		push_warning("Loja: crie a ação interact no Input Map.")


func _ao_entrar(body: Node3D) -> void:
	if not body.is_in_group(&"Player3d"):
		return
	_jogador = body
	set_process(true)
	_atualizar_indicador()
	_atualizar_visual()


func _ao_sair(body: Node3D) -> void:
	if body != _jogador:
		return
	_jogador = null
	indicador.hide()
	set_process(false)
	_atualizar_visual()


func _process(_delta: float) -> void:
	_atualizar_indicador()
	_atualizar_visual()


func _atualizar_visual() -> void:
	_visual_aberto = _tela_aberta or (
		abrir_ao_aproximar and is_instance_valid(_jogador) and _sala_liberada()
	)
	# Sem arte nova, conserva a textura que já estava no Sprite3D da cena.
	var textura: Texture2D = textura_loja_fechada
	if _visual_aberto and textura_loja_aberta != null:
		textura = textura_loja_aberta
	if textura == null:
		textura = _textura_original
	sprite.texture = textura
	placa_provisoria.visible = textura == null


func _ao_fechar_tela() -> void:
	_tela_aberta = false
	_atualizar_visual()


func _sala_liberada() -> bool:
	# Sem sala configurada, a cena também pode ser testada isoladamente.
	if not is_instance_valid(_sala):
		return true
	var sala: Room = _sala as Room
	if sala == null:
		return true
	# Salas sem combate podem continuar INACTIVE durante todo o andar.
	# Apenas um combate realmente ACTIVE impede a interação com a loja.
	return sala.state != Room.RoomState.ACTIVE


func _atualizar_indicador() -> void:
	if not is_instance_valid(_jogador):
		indicador.hide()
		set_process(false)
		return
	indicador.visible = not get_tree().has_group(&"loja_aberta")
	if _sala_liberada():
		var device := SettingsManager.CONTROLLER if SettingsManager.using_controller else SettingsManager.KEYBOARD
		var binding := SettingsManager.get_binding("interact", device)
		indicador.text = "%s: abrir loja" % SettingsManager.binding_label(binding)
	else:
		indicador.text = "Conclua o combate para entrar na loja"


func _unhandled_input(event: InputEvent) -> void:
	if not InputMap.has_action(&"interact"):
		return
	if not SettingsManager.action_pressed_once(event, &"interact"):
		return
	if get_tree().paused or not is_instance_valid(_jogador):
		return
	if not _sala_liberada() or get_tree().has_group(&"loja_aberta"):
		return
	if is_instance_valid(_tela):
		return
	if tela_loja_scene == null:
		push_warning("Loja: Tela Loja Scene não foi configurada.")
		return

	var nova_tela: Node = tela_loja_scene.instantiate()
	if not nova_tela.has_method("abrir"):
		push_error("Loja: a tela precisa implementar abrir().")
		nova_tela.free()
		return

	get_viewport().set_input_as_handled()
	_tela = nova_tela
	if nova_tela.has_signal(&"fechada"):
		nova_tela.connect(&"fechada", _ao_fechar_tela, CONNECT_ONE_SHOT)
	nova_tela.tree_exiting.connect(_ao_fechar_tela, CONNECT_ONE_SHOT)
	# A interface é adicionada por último para receber input antes dos menus antigos.
	var destino: Node = get_tree().current_scene
	if destino == null:
		destino = get_tree().root
	destino.add_child(nova_tela)
	_tela_aberta = bool(nova_tela.call("abrir"))
	if not _tela_aberta:
		nova_tela.queue_free()
	_atualizar_indicador()
	_atualizar_visual()


func _exit_tree() -> void:
	# Limpar/recriar o andar também remove a interface aberta.
	if is_instance_valid(_tela) and not _tela.is_queued_for_deletion():
		_tela.queue_free()
