
extends CanvasLayer

# ============================================================
# SINAIS
# ============================================================

signal melhoria_comprada(
	categoria: String,
	id: String,
	novo_nivel: int
)


# ============================================================
# CONFIGURAÇÕES
# ============================================================

@export_group("Configurações gerais")

@export var pausar_jogo_ao_abrir: bool = true
@export var abrir_ao_iniciar_para_teste: bool = false

# ============================================================
# DADOS DAS CATEGORIAS
# ============================================================

const CATEGORIAS: Dictionary = {
	"folego": {
		"nome": "FÔLEGO",
		"arma": "Trompete",
		"descricao": "Aprimora o Trompete e reduz a espera para recuperar Fôlego."
	},

	"ritmo": {
		"nome": "RITMO",
		"arma": "Pandeiro",
		"descricao": "Aprimora o Pandeiro e amplia a tolerância de tempo do ritmo."
	},

	"finesse": {
		"nome": "FINESSE",
		"arma": "Violino",
		"descricao": "Aprimora o Violino e reduz a espera após o Dash."
	}
}


# ============================================================
# REFERÊNCIAS DA INTERFACE
# ============================================================

@onready var raiz: Control = $Raiz

@onready var titulo: Label = $Raiz/Centralizador/Painel/Margem/Conteudo/Cabecalho/Titulo
@onready var pontos_label: Label = $Raiz/Centralizador/Painel/Margem/Conteudo/Cabecalho/PontosLabel
@onready var fechar_button: Button = $Raiz/Centralizador/Painel/Margem/Conteudo/Cabecalho/FecharButton

# Cards.
@onready var folego_card: PanelContainer = $Raiz/Centralizador/Painel/Margem/Conteudo/Cards/FolegoCard
@onready var ritmo_card: PanelContainer = $Raiz/Centralizador/Painel/Margem/Conteudo/Cards/RitmoCard
@onready var finesse_card: PanelContainer = $Raiz/Centralizador/Painel/Margem/Conteudo/Cards/FinesseCard

# Botões de melhoria.
@onready var folego_melhorar_button: Button = $Raiz/Centralizador/Painel/Margem/Conteudo/Cards/FolegoCard/Conteudo/MelhorarButton
@onready var ritmo_melhorar_button: Button = $Raiz/Centralizador/Painel/Margem/Conteudo/Cards/RitmoCard/Conteudo/MelhorarButton
@onready var finesse_melhorar_button: Button = $Raiz/Centralizador/Painel/Margem/Conteudo/Cards/FinesseCard/Conteudo/MelhorarButton

# Rodapé.
@onready var status_label: Label = $Raiz/Centralizador/Painel/Margem/Conteudo/Rodape/StatusLabel
@onready var texto_ajuda: Label = $Raiz/Centralizador/Painel/Margem/Conteudo/Rodape/TextoAjuda


# ============================================================
# ESTADO INTERNO
# ============================================================

var jogo_estava_pausado: bool = false
var modo_mouse_anterior: int = Input.MOUSE_MODE_VISIBLE


# ============================================================
# INICIALIZAÇÃO
# ============================================================

func _ready() -> void:

	add_to_group("upgrade_popup")
	process_mode = Node.PROCESS_MODE_ALWAYS
	raiz.add_to_group(&"cursor_menu")

	_conectar_botoes()
	_conectar_progression_manager()

	titulo.text = "MELHORIAS"
	fechar_button.text = "Fechar"

	texto_ajuda.text = (
		"Escolha uma categoria para investir seus pontos."
		+ "\nCada nível melhora todos os benefícios da categoria."
	)

	raiz.visible = false

	_atualizar_tela()

	if abrir_ao_iniciar_para_teste:
		abrir()


# ============================================================
# CONEXÃO DOS BOTÕES
# ============================================================

func _conectar_botoes() -> void:

	fechar_button.pressed.connect(fechar)

	folego_melhorar_button.pressed.connect(
		_comprar_categoria.bind("folego")
	)

	ritmo_melhorar_button.pressed.connect(
		_comprar_categoria.bind("ritmo")
	)

	finesse_melhorar_button.pressed.connect(
		_comprar_categoria.bind("finesse")
	)


func _conectar_progression_manager() -> void:

	if not ProgressionManager.pontos_melhoria_alterados.is_connected(
		_ao_pontos_alterados
	):
		ProgressionManager.pontos_melhoria_alterados.connect(
			_ao_pontos_alterados
		)

	if not ProgressionManager.melhoria_categoria_alterada.is_connected(
		_ao_categoria_alterada
	):
		ProgressionManager.melhoria_categoria_alterada.connect(
			_ao_categoria_alterada
		)


# ============================================================
# ATUALIZAÇÃO GERAL
# ============================================================

func _atualizar_tela() -> void:

	var pontos: int = ProgressionManager.obter_pontos_melhoria()

	pontos_label.text = "Pontos disponíveis: %d" % pontos

	_atualizar_cartao(
		"folego",
		folego_card,
		folego_melhorar_button,
		pontos
	)

	_atualizar_cartao(
		"ritmo",
		ritmo_card,
		ritmo_melhorar_button,
		pontos
	)

	_atualizar_cartao(
		"finesse",
		finesse_card,
		finesse_melhorar_button,
		pontos
	)


# ============================================================
# ATUALIZAÇÃO INDIVIDUAL DOS CARDS
# ============================================================

func _atualizar_cartao(
	categoria: String,
	card: PanelContainer,
	botao: Button,
	pontos: int
) -> void:

	var conteudo: VBoxContainer = card.get_node(
		"Conteudo"
	) as VBoxContainer

	var configuracao: Dictionary = CATEGORIAS.get(
		categoria,
		{}
	)

	var nivel: int = ProgressionManager.obter_nivel_categoria(
		categoria
	)

	var arma: String = str(configuracao.get("arma", ""))

	# Referências internas do card.
	var nome_label: Label = conteudo.get_node("NomeLabel") as Label
	var descricao_label: Label = conteudo.get_node("DescricaoLabel") as Label
	var nivel_label: Label = conteudo.get_node("NivelLabel") as Label
	var dano_label: Label = conteudo.get_node("DanoLabel") as Label
	var secundario_label: Label = conteudo.get_node("BeneficioSecundarioLabel") as Label
	var alcance_label: Label = conteudo.get_node("AlcanceLabel") as Label
	var proximo_label: Label = conteudo.get_node("ProximoNivelLabel") as Label

	# Informações principais.
	nome_label.text = str(configuracao.get("nome", ""))
	descricao_label.text = str(configuracao.get("descricao", ""))

	nivel_label.text = "Nível atual: %d" % nivel

	# Bônus acumulados.
	var bonus_dano: float = ProgressionManager.obter_bonus_categoria(
		categoria,
		"dano"
	)

	var bonus_secundario: float = _obter_bonus_secundario(
		categoria
	)

	var bonus_alcance: float = ProgressionManager.obter_bonus_categoria(
		categoria,
		"alcance"
	)

	dano_label.text = (
		"Dano do %s: +%s%%"
		% [arma, _formatar_decimal(bonus_dano)]
	)

	secundario_label.text = _texto_beneficio_secundario(
		categoria,
		bonus_secundario
	)

	alcance_label.text = (
		"Alcance do %s: +%s unidades"
		% [arma, _formatar_decimal(bonus_alcance)]
	)

	# Próximo nível.
	proximo_label.text = _texto_proximo_nivel(categoria)

	# Botão.
	botao.text = (
		"MELHORAR %s — 1 PONTO"
		% str(configuracao.get("nome", ""))
	)

	botao.disabled = pontos < 1

# ============================================================
# BENEFÍCIOS SECUNDÁRIOS
# ============================================================

func _obter_bonus_secundario(categoria: String) -> float:

	match categoria:

		"folego":
			return ProgressionManager.obter_bonus_categoria(
				categoria,
				"recuperacao_folego"
			)

		"ritmo":
			return ProgressionManager.obter_bonus_categoria(
				categoria,
				"margem_erro"
			)

		"finesse":
			return ProgressionManager.obter_bonus_categoria(
				categoria,
				"recarga_dash"
			)

	return 0.0


func _texto_beneficio_secundario(
	categoria: String,
	valor: float
) -> String:

	match categoria:

		"folego":
			return (
				"Espera para recuperar Fôlego: %s s\nRedução acumulada: %s s"
				% [_formatar_decimal(ProgressionManager.obter_espera_folego()), _formatar_decimal(valor)]
			)

		"ritmo":
			return (
				"Margem de erro: +%s s"
				% _formatar_decimal(valor)
			)

		"finesse":
			return (
				"Espera após o Dash: %s s\nRedução acumulada: %s s"
				% [_formatar_decimal(ProgressionManager.obter_recarga_dash()), _formatar_decimal(valor)]
			)

	return ""


# ============================================================
# BENEFÍCIOS DO PRÓXIMO NÍVEL
# ============================================================

func _texto_proximo_nivel(categoria: String) -> String:

	var dano: float = ProgressionManager.obter_incremento_categoria(categoria, "dano")
	var alcance: float = ProgressionManager.obter_incremento_categoria(categoria, "alcance")

	var secundario: float = _obter_valor_secundario_por_nivel(
		categoria
	)

	var texto: String = (
		"PRÓXIMO NÍVEL:\n+%s%% de dano\n"
		% _formatar_decimal(dano)
	)

	match categoria:

		"folego":
			if is_zero_approx(secundario):
				texto += "Espera de Fôlego já está em 0 s\n"
			else:
				texto += "-%s s de espera para recuperar Fôlego\n" % _formatar_decimal(secundario)

		"ritmo":
			texto += (
				"+%s s de margem de erro\n"
				% _formatar_decimal(secundario)
			)

		"finesse":
			if is_zero_approx(secundario):
				texto += "Espera após o Dash já está em 0 s\n"
			else:
				texto += "-%s s de espera após o Dash\n" % _formatar_decimal(secundario)

	texto += (
		"+%s unidades de alcance"
		% _formatar_decimal(alcance)
	)

	return texto


func _obter_valor_secundario_por_nivel(
	categoria: String
) -> float:

	match categoria:

		"folego":
			return ProgressionManager.obter_incremento_categoria(categoria, "recuperacao_folego")

		"ritmo":
			return ProgressionManager.obter_incremento_categoria(categoria, "margem_erro")

		"finesse":
			return ProgressionManager.obter_incremento_categoria(categoria, "recarga_dash")

	return 0.0


# ============================================================
# COMPRA DE MELHORIAS
# ============================================================

func _comprar_categoria(categoria: String) -> void:

	var sucesso: bool = ProgressionManager.investir_ponto_categoria(
		categoria
	)

	if not sucesso:
		status_label.text = ProgressionManager.ultimo_erro_melhoria
		_atualizar_tela()
		return

	var novo_nivel: int = ProgressionManager.obter_nivel_categoria(
		categoria
	)

	melhoria_comprada.emit(
		categoria,
		"nivel_categoria",
		novo_nivel
	)

	status_label.text = (
		"Melhoria %s adquirida! Novo nível: %d."
		% [
			CATEGORIAS[categoria]["nome"],
			novo_nivel
		]
	)

	_atualizar_tela()


# ============================================================
# ATUALIZAÇÃO DOS SINAIS
# ============================================================

func _ao_pontos_alterados(_novo_total: int) -> void:
	_atualizar_tela()


func _ao_categoria_alterada(
	_categoria: String,
	_novo_nivel: int
) -> void:
	_atualizar_tela()


# ============================================================
# COMPATIBILIDADE COM SCRIPTS ANTIGOS
# ============================================================

func obter_nivel_melhoria(
	categoria: String,
	_id: String
) -> int:

	if not CATEGORIAS.has(categoria):
		return 0

	return ProgressionManager.obter_nivel_categoria(
		categoria
	)


func obter_bonus_atual(
	categoria: String,
	id: String,
	_parte: String = "principal"
) -> float:

	var atributo: String = ""

	match id:

		"dano":
			atributo = "dano"

		"recuperacao_folego", "tempo_recuperacao_folego":
			atributo = "recuperacao_folego"

		"margem_erro":
			atributo = "margem_erro"

		"recarga_esquiva", "recarga_dash":
			atributo = "recarga_dash"

		"alcance", "alcance_armas":
			atributo = "alcance"

		_:
			return 0.0

	return ProgressionManager.obter_bonus_categoria(
		categoria,
		atributo
	)


# ============================================================
# ABRIR E FECHAR
# ============================================================

func abrir() -> void:

	if raiz.visible:
		_atualizar_tela()
		return

	jogo_estava_pausado = get_tree().paused
	modo_mouse_anterior = Input.mouse_mode

	_atualizar_tela()

	raiz.visible = true

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	fechar_button.grab_focus()

	if pausar_jogo_ao_abrir:
		get_tree().paused = true


func fechar() -> void:

	if not raiz.visible:
		return

	raiz.visible = false

	if pausar_jogo_ao_abrir and not jogo_estava_pausado:
		get_tree().paused = false

	Input.mouse_mode = modo_mouse_anterior


func _input(event: InputEvent) -> void:

	if not raiz.visible:
		return

	if event.is_action_pressed("ui_cancel"):
		fechar()
		get_viewport().set_input_as_handled()


# ============================================================
# FORMATAÇÃO DE NÚMEROS
# ============================================================

func _formatar_decimal(valor: float) -> String:

	if is_equal_approx(valor, roundf(valor)):
		return str(int(roundf(valor)))

	return ("%.2f" % valor).replace(".", ",")
