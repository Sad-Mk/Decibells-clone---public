
extends Node

# ============================================================
# CONFIGURAÇÃO DAS RECOMPENSAS
# Os valores podem ser definidos individualmente no Inspetor.
# ============================================================

@export_group("Dinheiro")

@export_range(0, 100000, 1)
var dinheiro_minimo: int = 0

@export_range(0, 100000, 1)
var dinheiro_maximo: int = 0

## Multiplica a chance implícita no intervalo. 100 mantém a distribuição antiga.
@export_range(0.0, 100.0, 0.5)
var chance_dinheiro_percentual: float = 100.0


@export_group("Experiência")

@export_range(0, 100000, 1)
var xp_concedido: int = 0


# ============================================================
# CONTROLE DA RECOMPENSA
# Impede que o mesmo inimigo entregue recompensas duas vezes.
# ============================================================

var recompensa_entregue: bool = false


# ============================================================
# ENTREGAR RECOMPENSA
# Esta função será chamada quando o inimigo morrer.
# ============================================================

func entregar_recompensa() -> void:

	# Impede recompensas duplicadas.
	if recompensa_entregue:
		return

	recompensa_entregue = true

	# --------------------------------------------------------
	# CALCULAR DINHEIRO
	# --------------------------------------------------------

	var dinheiro_recebido: int = sortear_dinheiro()

	# --------------------------------------------------------
	# ENTREGAR DINHEIRO
	# --------------------------------------------------------

	if dinheiro_recebido > 0:
		ProgressionManager.adicionar_dinheiro(
			dinheiro_recebido
		)

	# --------------------------------------------------------
	# ENTREGAR EXPERIÊNCIA
	# --------------------------------------------------------

	var experiencia: int = maxi(0, xp_concedido)

	if experiencia > 0:
		ProgressionManager.adicionar_xp(experiencia)

	# --------------------------------------------------------
	# DEBUG
	# --------------------------------------------------------

	print(
		"Recompensa entregue | Dinheiro: %d | XP: %d"
		% [dinheiro_recebido, experiencia]
	)


func calcular_chance_dinheiro() -> float:
	var minimo: int = maxi(0, dinheiro_minimo)
	var maximo: int = maxi(minimo, dinheiro_maximo)
	if maximo <= 0:
		return 0.0
	# Zero continua sendo um resultado sem dinheiro, como no sorteio original.
	var positivos: int = maximo - maxi(1, minimo) + 1
	var chance: float = float(positivos) / float(maximo - minimo + 1)
	chance *= clampf(chance_dinheiro_percentual, 0.0, 100.0)
	return clampf(chance + BaralhoCartas.obter_bonus_dinheiro(), 0.0, 100.0)


func sortear_dinheiro() -> int:
	var chance: float = calcular_chance_dinheiro()
	if chance <= 0.0:
		return 0
	if chance < 100.0 and randf() >= chance / 100.0:
		return 0
	var minimo: int = maxi(0, dinheiro_minimo)
	return randi_range(maxi(1, minimo), maxi(minimo, dinheiro_maximo))
