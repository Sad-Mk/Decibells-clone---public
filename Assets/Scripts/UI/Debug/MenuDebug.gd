extends CanvasLayer

@export var tecla_atalho: Key = KEY_F2
const LINHA: PackedScene = preload("res://Assets/Scenes/UI/Debug/LinhaDebug.tscn")

@onready var painel: Control = $Control
@onready var lista_itens: VBoxContainer = $Control/Painel/Margem/Coluna/Abas/Itens/Rolagem/Lista
@onready var lista_melhorias: VBoxContainer = $Control/Painel/Margem/Coluna/Abas/Melhorias/Lista
@onready var cartas_label: Label = $Control/Painel/Margem/Coluna/Cartas
@onready var status_label: Label = $Control/Painel/Margem/Coluna/Status

var jogador: Node3D
var aberta: bool = false
var _pausa_anterior: bool = false
var _havia_pausa_interface: bool = false
var _mouse_anterior: Input.MouseMode
var _cena_anterior: Node
var linhas_itens: Dictionary = {}
var linhas_melhorias: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	painel.hide()
	set_process(false)
	if not OS.is_debug_build():
		queue_free()
		return
	jogador = get_parent() as Node3D
	painel.add_to_group(&"cursor_menu")
	for item in InventarioManager.CATALOGO.itens:
		if item == null:
			continue
		var linha: HBoxContainer = LINHA.instantiate()
		lista_itens.add_child(linha)
		linha.configurar(item.id_item, item.nome, InventarioManager.obter_quantidade(item.id_item), item.obter_icone())
		linha.quantidade_alterada.connect(_alterar_quantidade.bind("item"))
		linhas_itens[item.id_item] = linha
	var nomes: Dictionary = {"folego": "Fôlego", "ritmo": "Ritmo", "finesse": "Finesse"}
	for categoria in AjustesDebug.CATEGORIAS:
		var linha: HBoxContainer = LINHA.instantiate()
		lista_melhorias.add_child(linha)
		linha.configurar(StringName(categoria), nomes[categoria], ProgressionManager.obter_nivel_categoria(categoria))
		linha.quantidade_alterada.connect(_alterar_quantidade.bind("melhoria"))
		linhas_melhorias[StringName(categoria)] = linha
	$Control/Painel/Margem/Coluna/Cabecalho/Fechar.pressed.connect(fechar)
	$Control/Painel/Margem/Coluna/Acoes/LimparItens.pressed.connect(_limpar_itens)
	$Control/Painel/Margem/Coluna/Acoes/ZerarMelhorias.pressed.connect(_zerar_melhorias)
	$Control/Painel/Margem/Coluna/Acoes/Reaplicar.pressed.connect(_reaplicar_sala)
	InventarioManager.inventario_alterado.connect(_atualizar)
	ProgressionManager.melhoria_categoria_alterada.connect(_melhoria_alterada)
	_atualizar()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event.keycode == tecla_atalho or event.physical_keycode == tecla_atalho):
		if aberta:
			fechar()
		else:
			abrir()
		get_viewport().set_input_as_handled()


func abrir() -> bool:
	if LoadingScreen.loading_ativo or aberta or not OS.is_debug_build() or not is_instance_valid(jogador) or jogador.get("morto") == true:
		return false
	_pausa_anterior = get_tree().paused
	_havia_pausa_interface = _pausa_interface()
	_mouse_anterior = Input.mouse_mode
	_cena_anterior = get_tree().current_scene
	aberta = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show()
	painel.show()
	set_process(true)
	_atualizar()
	status_label.text = "Digite a quantidade e confirme com Enter, ou use os botões."
	return true


func _process(_delta: float) -> void:
	# O debug conserva sua pausa mesmo se outro menu responder ao ESC.
	if aberta:
		get_tree().paused = true


func _pausa_interface() -> bool:
	if get_tree().has_group(&"loja_aberta"):
		return true
	# O popup de melhorias permanece nesse grupo mesmo fechado.
	for popup in get_tree().get_nodes_in_group(&"upgrade_popup"):
		var raiz: Control = popup.get("raiz") as Control
		if is_instance_valid(raiz) and raiz.is_visible_in_tree() and popup.get("pausar_jogo_ao_abrir") == true:
			return true
	var cena: Node = get_tree().current_scene
	if is_instance_valid(cena):
		for no in cena.find_children("*", "Control", true, false):
			if no.get("is_paused") == true:
				return true
	return false


func fechar() -> void:
	if not aberta:
		return
	aberta = false
	hide()
	painel.hide()
	set_process(false)
	if _cena_anterior == get_tree().current_scene:
		var externa: bool = _pausa_interface()
		get_tree().paused = externa or (_pausa_anterior and not _havia_pausa_interface)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if externa else _mouse_anterior


func _alterar_quantidade(id: StringName, quantidade: int, tipo: String) -> void:
	var sucesso: bool = AjustesDebug.definir_item(jogador, id, quantidade) if tipo == "item" else AjustesDebug.definir_nivel(String(id), quantidade)
	_atualizar()
	status_label.text = "Atualizado: %s → %d." % [String(id), quantidade] if sucesso else "Não foi possível alterar este valor."


func _atualizar() -> void:
	for id in linhas_itens:
		linhas_itens[id].mostrar_quantidade(InventarioManager.obter_quantidade(id))
	for categoria in linhas_melhorias:
		linhas_melhorias[categoria].mostrar_quantidade(ProgressionManager.obter_nivel_categoria(String(categoria)))
	var nomes: PackedStringArray = PackedStringArray()
	for carta in BaralhoCartas.obter_cartas():
		nomes.append("%s de %s" % [carta.get("valor", "?"), carta.get("naipe", "?")])
	cartas_label.text = "Cartas: " + (", ".join(nomes) if not nomes.is_empty() else "nenhuma ativa")


func _melhoria_alterada(_categoria: String, _nivel: int) -> void:
	_atualizar()


func _limpar_itens() -> void:
	AjustesDebug.limpar_itens(jogador)
	status_label.text = "Inventário limpo."


func _zerar_melhorias() -> void:
	AjustesDebug.zerar_melhorias()
	_atualizar()
	status_label.text = "Níveis das três melhorias zerados."


func _reaplicar_sala() -> void:
	var sucesso: bool = AjustesDebug.reaplicar_sala(jogador)
	_atualizar()
	status_label.text = "Itens da sala recriados e Baralho sorteado novamente." if sucesso else "Entre em uma sala para reaplicar os itens."


func _exit_tree() -> void:
	if aberta:
		fechar()
