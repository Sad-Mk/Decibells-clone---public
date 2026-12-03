extends CanvasLayer

@onready var icone_dash: TextureRect = $Control/HBoxContainer/dash_icon
@onready var tempo_dash: Label = $Control/HBoxContainer/dash_icon/tempo_recarga


const COR_DISPONIVEL := Color.WHITE
const COR_RECARREGANDO := Color(0.35, 0.35, 0.35, 1.0)


func _ready() -> void:
	tempo_dash.visible = false
	await _conectar_ao_player()

func _conectar_ao_player() -> void:

	if not is_inside_tree():
		return

	var arvore: SceneTree = get_tree()
	var jogador: Node = arvore.get_first_node_in_group("Player3d")

	# Espera o jogador existir na cena.
	while jogador == null:

		if not is_inside_tree():
			return

		await arvore.process_frame

		# A cena pode ter sido encerrada durante a espera.
		if not is_inside_tree():
			return

		jogador = arvore.get_first_node_in_group("Player3d")

	# Conecta o sinal de disponibilidade.
	var callback_estado := Callable(
		self, "_atualizar_estado_dash"
	)

	if not jogador.is_connected(
		&"dash_estado_alterado", callback_estado
	):
		jogador.connect(
			&"dash_estado_alterado", callback_estado
		)

	# Conecta o sinal de progresso e tempo restante.
	var callback_recarga := Callable(
		self, "_atualizar_recarga_dash"
	)

	if not jogador.is_connected(
		&"dash_recarga_atualizada", callback_recarga
	):
		jogador.connect(
			&"dash_recarga_atualizada", callback_recarga
		)

	var disponivel: bool = bool(jogador.get("pode_esquivar"))

	_atualizar_estado_dash(disponivel)

	if not disponivel:
		_atualizar_recarga_dash(
			float(jogador.get("dash_tempo_restante")),
			0.0
		)

func _atualizar_estado_dash(disponivel: bool) -> void:
	if disponivel:
		icone_dash.modulate = COR_DISPONIVEL
		tempo_dash.visible = false
	else:
		icone_dash.modulate = COR_RECARREGANDO
		tempo_dash.visible = true

func _atualizar_recarga_dash(
	tempo_restante: float,
	progresso: float
	) -> void:
	# Mostra o tempo restante com uma casa decimal.
	tempo_dash.text = "%.1f s" % maxf(tempo_restante, 0.0)
	tempo_dash.visible = tempo_restante > 0.0

	# Recupera gradualmente a cor original do ícone.
	icone_dash.modulate = COR_RECARREGANDO.lerp(
		COR_DISPONIVEL,
		clampf(progresso, 0.0, 1.0)
	)
