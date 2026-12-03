
extends CanvasLayer

# ============================================================
# REFERÊNCIAS DA INTERFACE
# Os nós precisam estar marcados como nomes únicos na cena.
# ============================================================

@onready var label_nivel: Label = $Painel/Margem/Coluna/LinhaSuperior/LabelNivel
@onready var label_dinheiro: Label = $Painel/Margem/Coluna/LinhaSuperior/LabelDinheiro
@onready var barra_xp: ProgressBar = $Painel/Margem/Coluna/BarraXP
@onready var label_xp: Label = $Painel/Margem/Coluna/LinhaInferior/LabelXP
@onready var label_pontos_upgrade: Label = $Painel/Margem/Coluna/LinhaInferior/LabelPontosUpgrade


# ============================================================
# INICIALIZAÇÃO
# ============================================================

func _ready() -> void:

	# Conecta a HUD às alterações da progressão.

	var callback_dinheiro := Callable(
		self,
		"_on_dinheiro_alterado"
	)

	var callback_xp := Callable(
		self,
		"_on_xp_alterado"
	)

	var callback_nivel := Callable(
		self,
		"_on_nivel_alterado"
	)

	var callback_pontos := Callable(
		self,
		"_on_pontos_melhoria_alterados"
	)

	if not ProgressionManager.dinheiro_alterado.is_connected(
		callback_dinheiro
	):
		ProgressionManager.dinheiro_alterado.connect(
			callback_dinheiro
		)

	if not ProgressionManager.xp_alterado.is_connected(
		callback_xp
	):
		ProgressionManager.xp_alterado.connect(
			callback_xp
		)

	if not ProgressionManager.nivel_alterado.is_connected(
		callback_nivel
	):
		ProgressionManager.nivel_alterado.connect(
			callback_nivel
		)

	if not ProgressionManager.pontos_melhoria_alterados.is_connected(
		callback_pontos
	):
		ProgressionManager.pontos_melhoria_alterados.connect(
			callback_pontos
		)

	# Apresenta os valores atuais ao abrir a cena.
	_atualizar_hud()


# ============================================================
# ATUALIZAR VALORES
# ============================================================

func _atualizar_hud() -> void:

	var dinheiro: int = ProgressionManager.obter_dinheiro()
	var xp: int = ProgressionManager.obter_xp()
	var nivel: int = ProgressionManager.obter_nivel()

	var xp_necessario: int = (
		ProgressionManager.obter_xp_necessario_proximo_nivel()
	)

	var pontos_upgrade: int = (
		ProgressionManager.obter_pontos_melhoria()
	)

	# Nível e dinheiro.
	label_nivel.text = "NÍVEL %d" % nivel
	label_dinheiro.text = "Moedas: %d" % dinheiro

	# Barra de experiência.
	barra_xp.min_value = 0
	barra_xp.max_value = maxi(1, xp_necessario)
	barra_xp.value = clampi(xp, 0, xp_necessario)

	# Texto da experiência.
	label_xp.text = "XP: %d / %d" % [
		xp,
		xp_necessario
	]

	# Pontos disponíveis para melhorias.
	label_pontos_upgrade.text = (
		"Pontos de upgrade: %d" % pontos_upgrade
	)


# ============================================================
# EVENTOS DO PROGRESSIONMANAGER
# ============================================================

func _on_dinheiro_alterado(_novo_total: int) -> void:
	_atualizar_hud()

func _on_xp_alterado(
	_xp_atual: int,
	_xp_necessario: int
	) -> void:
	_atualizar_hud()

func _on_nivel_alterado(_novo_nivel: int) -> void:
	_atualizar_hud()

func _on_pontos_melhoria_alterados(
	_novo_total: int
	) -> void:
	_atualizar_hud()
