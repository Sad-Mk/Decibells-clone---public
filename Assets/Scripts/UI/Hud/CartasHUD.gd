extends HBoxContainer
## Oito artes substituíveis no Inspetor; cartas iguais dividem um ícone com contador.

@export_group("Paus")
@export var paus_normal: Texture2D
@export var paus_figura: Texture2D
@export_group("Copas")
@export var copas_normal: Texture2D
@export var copas_figura: Texture2D
@export_group("Espadas")
@export var espadas_normal: Texture2D
@export var espadas_figura: Texture2D
@export_group("Ouros")
@export var ouros_normal: Texture2D
@export var ouros_figura: Texture2D

const CARTA: PackedScene = preload("res://Assets/Scenes/UI/hud/CartaAtiva.tscn")
var _ultimo_estado: Dictionary = {}
var _tempo: float = 0.0


func _ready() -> void:
	InventarioManager.baralho_ativado.connect(_baralho_ativado)
	InventarioManager.inventario_alterado.connect(atualizar)
	atualizar()


func _baralho_ativado(_cartas: Array[Dictionary]) -> void:
	atualizar()


func _estado() -> Dictionary:
	var run: Dictionary = Global.save_data.get("run", {})
	return {"baralho": run.get("baralho", {}), "seed": run.get("seed", 0), "andar": run.get("andar", {}).get("numero", 1)}


func _process(delta: float) -> void:
	# Cobre load/reset e entrada sem cartas, que não emitem ativação do Baralho.
	_tempo += delta
	if _tempo >= 0.2:
		_tempo = 0.0
		if _estado() != _ultimo_estado:
			atualizar()


func atualizar() -> void:
	_ultimo_estado = _estado().duplicate(true)
	for filho in get_children():
		remove_child(filho)
		filho.queue_free()
	var grupos: Dictionary = {}
	for carta in BaralhoCartas.obter_cartas():
		var naipe: String = str(carta.get("naipe", ""))
		if naipe not in BaralhoCartas.NAIPES:
			continue
		var figura: bool = bool(carta.get("figura", false))
		var chave: String = naipe + ("_figura" if figura else "_normal")
		if not grupos.has(chave):
			grupos[chave] = {"naipe": naipe, "figura": figura, "cartas": []}
		grupos[chave]["cartas"].append(carta)
	for chave in grupos:
		var grupo: Dictionary = grupos[chave]
		var celula: PanelContainer = CARTA.instantiate()
		add_child(celula)
		celula.configurar(grupo["naipe"], grupo["figura"], grupo["cartas"].size(), get(chave) as Texture2D, _descricao(grupo))
	visible = not grupos.is_empty()


func _descricao(grupo: Dictionary) -> String:
	var cartas: Array = grupo["cartas"]
	var nomes: PackedStringArray = PackedStringArray()
	var total: float = 0.0
	var atributo: String = {"paus": "reducao_dash", "copas": "cura_recebida", "espadas": "dano", "ouros": "chance_dinheiro"}[grupo["naipe"]]
	for carta in cartas:
		nomes.append(str(carta.get("valor", "?")))
		total += float(carta.get(atributo, 0.0))
	var efeito: String = {
		"paus": "Recarga do Dash: −%s s",
		"copas": "Vida restaurada nesta sala: %s HP",
		"espadas": "Dano das armas: +%s",
		"ouros": "Chance de dinheiro: +%s pontos percentuais"
	}[grupo["naipe"]] % String.num(total, 2).replace(".", ",")
	return "%s · %s ×%d\n%s\nCartas: %s" % [String(grupo["naipe"]).capitalize(), "Figura" if grupo["figura"] else "Normal", cartas.size(), efeito, ", ".join(nomes)]
