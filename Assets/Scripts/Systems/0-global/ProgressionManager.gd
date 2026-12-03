
extends Node

# ============================================================
# SINAIS
# ============================================================

signal dinheiro_alterado(novo_total: int)
signal xp_alterado(xp_atual: int, xp_necessario: int)
signal nivel_alterado(novo_nivel: int)
signal pontos_melhoria_alterados(novo_total: int)

signal melhoria_categoria_alterada(
	categoria: String,
	novo_nivel: int
)

# ============================================================
# CONFIGURAÇÕES DE XP
# ============================================================

const XP_BASE_POR_NIVEL: int = 110

const XP_POR_INIMIGO: Dictionary = {
	"carcere": 10,
	"fantasma": 10,
	"mosqueteiro": 10,
	"toureiro": 10,
	"carcereiro": 150,
	"touro": 300
}


# ============================================================
# BÔNUS DAS CATEGORIAS - MVP
# Valores por nível.
# Dano é percentual; tempos são segundos e alcance é em unidades do mundo.
# ============================================================

const BONUS_POR_NIVEL: Dictionary = {
	"folego": {
		"dano": 30.0,
		"recuperacao_folego": 0.06,
		"alcance": 0.03
	},

	"ritmo": {
		"dano": 30.0,
		"margem_erro": 0.03,
		"alcance": 0.03
	},

	"finesse": {
		"dano": 30.0,
		"recarga_dash": 0.15,
		"alcance": 0.03
	}
}

const ESPERA_FOLEGO_BASE: float = 1.5
const RECARGA_DASH_BASE: float = 2.5

var ultimo_erro_melhoria: String = ""


# ============================================================
# ACESSO AOS DADOS
# ============================================================

func _obter_run() -> Dictionary:
	if not Global.save_data.has("run"):
		Global.save_data["run"] = {}

	if not Global.save_data["run"] is Dictionary:
		Global.save_data["run"] = {}

	var run: Dictionary = Global.save_data["run"]

	run["dinheiro"] = maxi(0, int(run.get("dinheiro", 0)))
	run["xp"] = maxi(0, int(run.get("xp", 0)))
	run["nivel"] = maxi(1, int(run.get("nivel", 1)))

	Global.save_data["run"] = run

	return run


func _obter_melhorias() -> Dictionary:
	var valor: Variant = Global.save_data.get("melhorias", {})
	var melhorias: Dictionary = {}

	if valor is Dictionary:
		melhorias = valor

	melhorias["pontos_disponiveis"] = maxi(
		0,
		int(melhorias.get("pontos_disponiveis", 0))
	)

	for categoria in ["folego", "ritmo", "finesse"]:
		melhorias[categoria] = maxi(
			0,
			int(melhorias.get(categoria, 0))
		)

	Global.save_data["melhorias"] = melhorias

	return melhorias


# ============================================================
# CONSULTAR VALORES
# ============================================================

func obter_dinheiro() -> int:
	var run: Dictionary = _obter_run()
	return int(run["dinheiro"])

func obter_xp() -> int:
	var run: Dictionary = _obter_run()
	return int(run["xp"])

func obter_nivel() -> int:
	var run: Dictionary = _obter_run()
	return int(run["nivel"])

func obter_pontos_melhoria() -> int:
	var melhorias: Dictionary = _obter_melhorias()
	return int(melhorias["pontos_disponiveis"])

func obter_nivel_categoria(categoria: String) -> int:
	var melhorias: Dictionary = _obter_melhorias()

	if not melhorias.has(categoria):
		return 0

	return int(melhorias[categoria])

func investir_ponto_categoria(categoria: String) -> bool:
	ultimo_erro_melhoria = ""

	if categoria not in ["folego", "ritmo", "finesse"]:
		ultimo_erro_melhoria = "Categoria de melhoria inválida."
		return false

	var melhorias: Dictionary = _obter_melhorias()

	var pontos: int = int(
		melhorias["pontos_disponiveis"]
	)

	if pontos < 1:
		ultimo_erro_melhoria = "Você não possui pontos suficientes."
		return false
	var melhorias_anteriores: Dictionary = melhorias.duplicate(true)

	# Aumenta o nível da categoria.
	var novo_nivel: int = (
		int(melhorias[categoria]) + 1
	)

	melhorias[categoria] = novo_nivel

	# Consome um ponto.
	melhorias["pontos_disponiveis"] = pontos - 1

	Global.save_data["melhorias"] = melhorias
	# Só notifica os consumidores depois que a compra foi gravada.
	if Global.current_slot >= 0 and not SaveManager.salvar(Global.current_slot):
		Global.save_data["melhorias"] = melhorias_anteriores
		ultimo_erro_melhoria = "Não foi possível salvar a melhoria. Tente novamente."
		return false

	# Notifica os outros sistemas.
	pontos_melhoria_alterados.emit(
		int(melhorias["pontos_disponiveis"])
	)

	melhoria_categoria_alterada.emit(
		categoria,
		novo_nivel
	)

	return true

	

# ============================================================
# CONSULTAR BÔNUS DAS MELHORIAS
# ============================================================

func obter_bonus_categoria(
	categoria: String,
	atributo: String
	) -> float:
	return calcular_bonus_categoria(categoria, atributo, obter_nivel_categoria(categoria))


func calcular_bonus_categoria(categoria: String, atributo: String, nivel: int) -> float:

	var configuracao: Dictionary = BONUS_POR_NIVEL.get(
		categoria,
		{}
	)

	if not configuracao.has(atributo):
		return 0.0

	var bonus_por_nivel: float = float(configuracao[atributo])
	var bonus: float = maxi(0, nivel) * bonus_por_nivel
	# Uma espera pode chegar a zero, mas nunca ficar negativa.
	if categoria == "folego" and atributo == "recuperacao_folego":
		return minf(bonus, ESPERA_FOLEGO_BASE)
	if categoria == "finesse" and atributo == "recarga_dash":
		return minf(bonus, RECARGA_DASH_BASE)
	return bonus


func obter_incremento_categoria(categoria: String, atributo: String) -> float:
	var nivel: int = obter_nivel_categoria(categoria)
	return calcular_bonus_categoria(categoria, atributo, nivel + 1) - calcular_bonus_categoria(categoria, atributo, nivel)


func obter_espera_folego() -> float:
	return ESPERA_FOLEGO_BASE - obter_bonus_categoria("folego", "recuperacao_folego")


func obter_recarga_dash() -> float:
	return maxf(0.0, RECARGA_DASH_BASE - obter_bonus_categoria("finesse", "recarga_dash") - BaralhoCartas.obter_bonus_dash())


# ============================================================
# CÁLCULO DO XP
# ============================================================

func _calcular_xp_nivel(nivel: int) -> int:
	nivel = maxi(1, nivel)

	var xp_base: float = float(nivel * XP_BASE_POR_NIVEL)

	var adicional: float = (
		xp_base * (float(nivel) / 100.0)
	)

	return maxi(1, roundi(xp_base + adicional))


func obter_xp_necessario_proximo_nivel() -> int:
	var run: Dictionary = _obter_run()
	return _calcular_xp_nivel(int(run["nivel"]))


# ============================================================
# ECONOMIA
# ============================================================

func adicionar_dinheiro(quantidade: int) -> void:
	if quantidade <= 0:
		return

	var run: Dictionary = _obter_run()

	run["dinheiro"] = int(run["dinheiro"]) + quantidade

	Global.save_data["run"] = run

	dinheiro_alterado.emit(int(run["dinheiro"]))


func gastar_dinheiro(quantidade: int) -> bool:
	if quantidade <= 0:
		return false

	var run: Dictionary = _obter_run()
	var saldo: int = int(run["dinheiro"])

	if saldo < quantidade:
		return false

	run["dinheiro"] = saldo - quantidade

	Global.save_data["run"] = run

	dinheiro_alterado.emit(int(run["dinheiro"]))

	return true


# ============================================================
# RECOMPENSA DE XP DOS INIMIGOS
# ============================================================

func recompensar_inimigo(tipo_inimigo: String) -> void:
	var tipo: String = tipo_inimigo.to_lower().strip_edges()

	var quantidade: int = int(
		XP_POR_INIMIGO.get(tipo, 0)
	)

	if quantidade <= 0:
		push_warning(
			"ProgressionManager: inimigo sem recompensa de XP: "
			+ tipo
		)
		return

	adicionar_xp(quantidade)


# ============================================================
# EXPERIÊNCIA E SUBIDA DE NÍVEL
# ============================================================

func adicionar_xp(quantidade: int) -> void:
	if quantidade <= 0:
		return

	var run: Dictionary = _obter_run()

	run["xp"] = int(run["xp"]) + quantidade

	var nivel: int = int(run["nivel"])
	var niveis_alcancados: Array[int] = []

	while int(run["xp"]) >= _calcular_xp_nivel(nivel):
		var xp_necessario: int = _calcular_xp_nivel(nivel)

		run["xp"] = int(run["xp"]) - xp_necessario

		nivel += 1
		run["nivel"] = nivel

		niveis_alcancados.append(nivel)

	Global.save_data["run"] = run

	# Um ponto por nível alcançado.
	if not niveis_alcancados.is_empty():
		var melhorias: Dictionary = _obter_melhorias()

		var pontos_atuais: int = int(
			melhorias["pontos_disponiveis"]
		)

		var pontos_ganhos: int = niveis_alcancados.size()

		var novos_pontos: int = pontos_atuais + pontos_ganhos

		melhorias["pontos_disponiveis"] = novos_pontos

		Global.save_data["melhorias"] = melhorias

		pontos_melhoria_alterados.emit(novos_pontos)

		print(
			"ProgressionManager: jogador subiu de nível. ",
			"Pontos ganhos: ",
			pontos_ganhos,
			" | Total: ",
			novos_pontos
		)

		for nivel_alcancado in niveis_alcancados:
			nivel_alterado.emit(nivel_alcancado)

	# Atualiza a HUD.
	xp_alterado.emit(
		int(run["xp"]),
		_calcular_xp_nivel(int(run["nivel"]))
	)


# ============================================================
# REINICIAR PROGRESSÃO DA PARTIDA
# ============================================================

func resetar_progressao_partida() -> void:
	var run: Dictionary = _obter_run()
	run["baralho"] = {}

	run["dinheiro"] = 0
	run["xp"] = 0
	run["nivel"] = 1

	Global.save_data["run"] = run

	# Reinicia os níveis e os pontos de melhoria.
	Global.save_data["melhorias"] = {
		"pontos_disponiveis": 0,
		"folego": 0,
		"ritmo": 0,
		"finesse": 0
	}

	dinheiro_alterado.emit(0)
	xp_alterado.emit(0, _calcular_xp_nivel(1))
	nivel_alterado.emit(1)
	pontos_melhoria_alterados.emit(0)

	print("ProgressionManager: progressão da partida reiniciada.")
