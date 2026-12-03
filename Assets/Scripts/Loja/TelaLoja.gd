extends CanvasLayer
## Inspeção e compra das ofertas, usando os ItemSlots presentes na cena.

signal fechada
signal item_inspecionado(item: ItemLoja)
signal item_comprado(item: ItemLoja)

const SHADER_DESTAQUE: String = """
shader_type canvas_item;
uniform float destaque : hint_range(0.0, 1.0) = 0.0;
uniform vec4 cor_destaque : source_color = vec4(1.0, 0.82, 0.28, 1.0);
uniform float largura : hint_range(0.0, 4.0) = 1.5;
varying vec4 modulacao;
void vertex() { modulacao = COLOR; }
void fragment() {
	vec4 base = texture(TEXTURE, UV);
	vec2 passo = TEXTURE_PIXEL_SIZE * largura;
	float vizinho = max(texture(TEXTURE, UV + vec2(passo.x, 0.0)).a,
		texture(TEXTURE, UV - vec2(passo.x, 0.0)).a);
	vizinho = max(vizinho, texture(TEXTURE, UV + vec2(0.0, passo.y)).a);
	vizinho = max(vizinho, texture(TEXTURE, UV - vec2(0.0, passo.y)).a);
	float borda = max(0.0, vizinho - base.a) * destaque;
	vec3 brilho = min(base.rgb * 1.15 + cor_destaque.rgb * 0.12, vec3(1.0));
	vec3 cor = mix(base.rgb, brilho, destaque);
	cor = mix(cor, cor_destaque.rgb, borda);
	COLOR = vec4(cor, max(base.a, borda)) * modulacao;
}
"""

@export var arte_loja: Texture2D
@export var arte_lojista: Texture2D

@export_category("Inspeção dos itens")
@export_range(1.0, 1.6, 0.01) var escala_inspecao: float = 1.12
@export_range(0.0, 30.0, 0.5) var amplitude_flutuacao: float = 5.0
@export_range(0.1, 10.0, 0.1) var velocidade_flutuacao: float = 2.5
@export_range(1.0, 30.0, 0.5) var suavidade_inspecao: float = 12.0
@export var cor_highlight: Color = Color(1.0, 0.82, 0.28, 1.0)
@export_range(0.0, 4.0, 0.25) var largura_highlight: float = 1.5
@export var tamanho_minimo_interacao: Vector2 = Vector2(32, 32)
@export var margem_interacao: Vector2 = Vector2(4, 4)

@onready var botao_voltar: Button = $Control/Margem/Layout/Voltar
@onready var imagem_loja: TextureRect = $Control/Fundo
@onready var painel_loja: Control = $Control
@onready var moedas_label: Label = $Control/Margem/Layout/Coins
@onready var speech_bubble: Panel = $Control/SpeechBubble
@onready var descricao_label: Label = $Control/SpeechBubble/ItemDescription

var _aberta: bool = false
var _mouse_guardado: bool = false
var _mouse_anterior: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _saldo_anterior: int = -1
var _selecionado: int = -1
var _tempo_flutuacao: float = 0.0
var _chave_loja: String = ""
var _comprados: Array = []
var _itens_expostos: Array[ItemLoja] = []
var _slots: Array[Dictionary] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	set_process(false)
	painel_loja.add_to_group(&"cursor_menu")
	botao_voltar.pressed.connect(fechar)
	if arte_loja != null:
		imagem_loja.texture = arte_loja
	descricao_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	speech_bubble.hide()
	var sprites: Array[AnimatedSprite2D] = _obter_sprites_slots()
	_preparar_estoque(sprites.size())
	_preparar_slots(sprites)
	_atualizar_ofertas_vendidas()
	_atualizar_moedas(true)


func abrir() -> bool:
	if _aberta or get_tree().paused or get_tree().has_group(&"loja_aberta"):
		return false
	_mouse_anterior = Input.mouse_mode
	_mouse_guardado = true
	_aberta = true
	add_to_group(&"loja_aberta")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_process(true)
	_atualizar_visibilidade()
	_atualizar_moedas(true)
	return true


func _process(delta: float) -> void:
	_atualizar_visibilidade()
	if not visible:
		return
	_atualizar_moedas()
	_tempo_flutuacao += delta
	var suavizacao: float = 1.0 - exp(-suavidade_inspecao * delta)
	for indice in range(_slots.size()):
		var slot: Dictionary = _slots[indice]
		var sprite: AnimatedSprite2D = slot["sprite"] as AnimatedSprite2D
		var alvo: float = 1.0 if indice == _selecionado else 0.0
		var forca: float = lerpf(float(slot["forca"]), alvo, suavizacao)
		slot["forca"] = forca
		var escala_base: Vector2 = slot["escala"]
		var posicao_base: Vector2 = slot["posicao"]
		sprite.scale = escala_base * lerpf(1.0, escala_inspecao, forca)
		var oscilacao: float = sin(_tempo_flutuacao * velocidade_flutuacao)
		sprite.position = posicao_base + Vector2(0, oscilacao * amplitude_flutuacao * forca)
		var material_item: ShaderMaterial = slot["material"] as ShaderMaterial
		material_item.set_shader_parameter(&"destaque", forca)


func _input(event: InputEvent) -> void:
	if _aberta and visible and not get_tree().paused and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		fechar()


func _atualizar_visibilidade() -> void:
	var deve_aparecer: bool = _aberta and not get_tree().paused
	if visible == deve_aparecer:
		return
	visible = deve_aparecer
	if deve_aparecer:
		botao_voltar.grab_focus()


func _atualizar_moedas(forcar: bool = false) -> void:
	var saldo: int = ProgressionManager.obter_dinheiro()
	if forcar or saldo != _saldo_anterior:
		_saldo_anterior = saldo
		moedas_label.text = "Moedas: %d" % saldo


func _obter_sprites_slots() -> Array[AnimatedSprite2D]:
	var sprites: Array[AnimatedSprite2D] = []
	for no in $Control/Margem/Layout.get_children():
		var sufixo: String = String(no.name).trim_prefix("ItemSlot")
		if no is AnimatedSprite2D and String(no.name).begins_with("ItemSlot") and sufixo.is_valid_int() and sufixo.to_int() > 0:
			sprites.append(no as AnimatedSprite2D)
	sprites.sort_custom(func(a: AnimatedSprite2D, b: AnimatedSprite2D) -> bool:
		return String(a.name).trim_prefix("ItemSlot").to_int() < String(b.name).trim_prefix("ItemSlot").to_int()
	)
	return sprites


func _preparar_estoque(quantidade: int) -> void:
	_chave_loja = InventarioManager.obter_chave_loja()
	var estoque: Dictionary = InventarioManager.obter_estoque_loja(quantidade)
	_comprados = estoque["comprados"]
	for id in estoque["ids"]:
		if _itens_expostos.size() >= quantidade:
			break
		var item: ItemLoja = InventarioManager.CATALOGO.obter_item(StringName(id))
		if item != null:
			_itens_expostos.append(item)


func _preparar_slots(sprites: Array[AnimatedSprite2D]) -> void:
	var shader: Shader = Shader.new()
	shader.code = SHADER_DESTAQUE
	for indice in range(sprites.size()):
		var sprite: AnimatedSprite2D = sprites[indice]
		if indice >= _itens_expostos.size():
			sprite.hide()
			continue
		var item: ItemLoja = _itens_expostos[indice]
		var material_item: ShaderMaterial = ShaderMaterial.new()
		material_item.shader = shader
		material_item.set_shader_parameter(&"cor_destaque", cor_highlight)
		material_item.set_shader_parameter(&"largura", largura_highlight)
		sprite.material = material_item
		var botao: Button = Button.new()
		botao.name = "InspecionarItem"
		botao.flat = true
		botao.mouse_default_cursor_shape = Control.CURSOR_ARROW
		var estilo_vazio: StyleBoxEmpty = StyleBoxEmpty.new()
		for estilo in ["normal", "hover", "pressed", "focus", "disabled"]:
			botao.add_theme_stylebox_override(estilo, estilo_vazio)
		sprite.add_child(botao)
		var vendido: Label = Label.new()
		vendido.name = "Vendido"
		vendido.text = "Vendido"
		vendido.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vendido.add_theme_color_override("font_color", cor_highlight)
		vendido.add_theme_color_override("font_shadow_color", Color.BLACK)
		vendido.add_theme_constant_override("shadow_offset_x", 2)
		vendido.add_theme_constant_override("shadow_offset_y", 2)
		vendido.add_theme_font_size_override("font_size", 22)
		vendido.scale = Vector2.ONE / sprite.scale
		vendido.position = Vector2(-38, 28) * vendido.scale
		sprite.add_child(vendido)
		var id_slot: int = _slots.size()
		_slots.append({
			"sprite": sprite, "botao": botao, "item": item, "material": material_item,
			"posicao": sprite.position, "escala": sprite.scale, "forca": 0.0,
			"vendido": vendido,
		})
		botao.mouse_entered.connect(_inspecionar_item.bind(id_slot))
		botao.focus_entered.connect(_inspecionar_item.bind(id_slot))
		botao.pressed.connect(_comprar_item.bind(id_slot))
		sprite.frame_changed.connect(_ajustar_area_interacao.bind(id_slot))
		var frames: SpriteFrames = item.sprite_frames if item.sprite_frames != null else sprite.sprite_frames
		if frames != null and not frames.get_animation_names().is_empty():
			frames = frames.duplicate() as SpriteFrames
			var animacao: StringName = item.animacao
			if not frames.has_animation(animacao):
				animacao = frames.get_animation_names()[0]
			frames.set_animation_loop(animacao, true)
			sprite.sprite_frames = frames
			sprite.play(animacao)
		_ajustar_area_interacao(id_slot)
	for indice in range(_slots.size()):
		var botao: Button = _slots[indice]["botao"] as Button
		var anterior: Button = _slots[posmod(indice - 1, _slots.size())]["botao"] as Button
		var proximo: Button = _slots[(indice + 1) % _slots.size()]["botao"] as Button
		botao.focus_neighbor_left = botao.get_path_to(anterior)
		botao.focus_neighbor_right = botao.get_path_to(proximo)
		botao.focus_neighbor_top = botao.get_path_to(botao_voltar)
	if not _slots.is_empty():
		botao_voltar.focus_neighbor_bottom = botao_voltar.get_path_to(_slots[0]["botao"] as Button)


func _ajustar_area_interacao(indice: int) -> void:
	if indice < 0 or indice >= _slots.size():
		return
	var sprite: AnimatedSprite2D = _slots[indice]["sprite"] as AnimatedSprite2D
	var botao: Button = _slots[indice]["botao"] as Button
	var tamanho: Vector2 = tamanho_minimo_interacao
	if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(sprite.animation):
		var frames: int = sprite.sprite_frames.get_frame_count(sprite.animation)
		if frames > 0:
			var imagem: Texture2D = sprite.sprite_frames.get_frame_texture(sprite.animation, mini(sprite.frame, frames - 1))
			if imagem != null:
				tamanho = imagem.get_size()
	var centro: Vector2 = sprite.offset if sprite.centered else sprite.offset + tamanho * 0.5
	var area: Vector2 = tamanho.max(tamanho_minimo_interacao) + margem_interacao * 2.0
	botao.position = centro - area * 0.5
	botao.size = area


func _inspecionar_item(indice: int) -> void:
	if not _aberta or not visible or indice < 0 or indice >= _slots.size():
		return
	if (_slots[indice]["botao"] as Button).disabled or indice == _selecionado:
		return
	_selecionado = indice
	var item: ItemLoja = _slots[indice]["item"] as ItemLoja
	var nome: String = item.nome if not item.nome.is_empty() else String(item.id_item)
	var efeitos: String = item.obter_descricao_efeitos()
	if efeitos.is_empty():
		efeitos = "—"
	var partes: Array[String] = [nome]
	if not item.descricao.is_empty():
		partes.append(item.descricao)
	partes.append("Preço: %d moedas\nEfeitos: %s" % [item.preco, efeitos])
	partes.append("Clique no item ou confirme para comprar.")
	descricao_label.text = "\n\n".join(partes)
	speech_bubble.show()
	item_inspecionado.emit(item)


func _comprar_item(indice: int) -> void:
	if not _aberta or not visible or get_tree().paused:
		return
	if indice < 0 or indice >= _slots.size():
		return
	var item: ItemLoja = _slots[indice]["item"] as ItemLoja
	var resultado: InventarioManager.ResultadoCompra = InventarioManager.comprar_item(_chave_loja, item.id_item)
	match resultado:
		InventarioManager.ResultadoCompra.SUCESSO:
			_comprados = InventarioManager.obter_estoque_loja()["comprados"]
			_selecionado = -1
			_atualizar_ofertas_vendidas()
			_atualizar_moedas(true)
			descricao_label.text = "%s comprado!\n\nVeja seus itens no inventário do menu de pausa." % item.nome
			speech_bubble.show()
			botao_voltar.grab_focus()
			item_comprado.emit(item)
		InventarioManager.ResultadoCompra.SALDO_INSUFICIENTE:
			_selecionado = -1
			_inspecionar_item(indice)
			descricao_label.text += "\n\nMoedas insuficientes. Faltam %d moedas." % (item.preco - ProgressionManager.obter_dinheiro())
		InventarioManager.ResultadoCompra.ERRO_AO_SALVAR:
			descricao_label.text = "Não foi possível salvar a compra. Tente novamente."
			speech_bubble.show()


func _atualizar_ofertas_vendidas() -> void:
	for slot in _slots:
		var item: ItemLoja = slot["item"] as ItemLoja
		var vendido: bool = _comprados.has(String(item.id_item))
		(slot["botao"] as Button).disabled = vendido
		(slot["vendido"] as Label).visible = vendido
		(slot["sprite"] as AnimatedSprite2D).self_modulate = Color(1, 1, 1, 0.25 if vendido else 1.0)


func obter_itens_expostos() -> Array[ItemLoja]:
	return _itens_expostos.duplicate()


func fechar() -> void:
	if not _aberta:
		return
	_aberta = false
	set_process(false)
	hide()
	_restaurar_mouse()
	if is_in_group(&"loja_aberta"):
		remove_from_group(&"loja_aberta")
	fechada.emit()
	queue_free()


func _restaurar_mouse() -> void:
	if not _mouse_guardado:
		return
	_mouse_guardado = false
	Input.mouse_mode = _mouse_anterior


func _exit_tree() -> void:
	_restaurar_mouse()
