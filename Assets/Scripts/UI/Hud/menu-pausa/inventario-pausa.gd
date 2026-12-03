extends PanelContainer
## Uma célula por item, sem limite de quantidade; o excedente usa rolagem.

@export var configuracoes_path: NodePath

@onready var grade: GridContainer = $Margem/Coluna/Rolagem/Grade
@onready var quantidade: Label = $Margem/Coluna/Quantidade
@onready var vazio: Label = $Margem/Coluna/Vazio

var _configuracoes: Control
var _menu: CanvasLayer


func _ready() -> void:
	if not configuracoes_path.is_empty():
		_configuracoes = get_node_or_null(configuracoes_path) as Control
	if _configuracoes != null:
		_configuracoes.visibility_changed.connect(_atualizar_visibilidade)
	_menu = get_parent() as CanvasLayer
	if _menu != null:
		_menu.visibility_changed.connect(_ao_alterar_menu)
	InventarioManager.inventario_alterado.connect(_ao_alterar_inventario)
	_atualizar_visibilidade()


func _atualizar_visibilidade() -> void:
	visible = _configuracoes == null or not _configuracoes.is_visible_in_tree()
	if visible and (_menu == null or _menu.visible):
		_atualizar_itens()


func _ao_alterar_menu() -> void:
	if _menu.visible:
		_atualizar_visibilidade()


func _ao_alterar_inventario() -> void:
	if visible and (_menu == null or _menu.visible):
		_atualizar_itens()


func _atualizar_itens() -> void:
	for filho in grade.get_children():
		grade.remove_child(filho)
		filho.queue_free()
	var ids: Array[String] = InventarioManager.obter_itens()
	quantidade.text = "%d %s" % [ids.size(), "item" if ids.size() == 1 else "itens"]
	vazio.visible = ids.is_empty()
	for id in ids:
		var item: ItemLoja = InventarioManager.CATALOGO.obter_item(StringName(id))
		var celula: Button = Button.new()
		celula.custom_minimum_size = Vector2(80, 80)
		celula.expand_icon = true
		celula.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		celula.add_theme_constant_override("icon_max_width", 64)
		if item != null:
			celula.icon = item.obter_icone()
			celula.tooltip_text = item.nome + "\n" + item.descricao
			if celula.icon == null:
				celula.text = "?"
		else:
			celula.text = "?"
			celula.tooltip_text = "Item indisponível: " + id
		grade.add_child(celula)
