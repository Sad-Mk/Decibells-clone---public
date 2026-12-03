extends Node
## Regressão do catálogo real: substituir as artes não pode desativar os efeitos.

var _total: int = 0
var _falhas: int = 0


func _ready() -> void:
	_executar.call_deferred()


func _verificar(condicao: bool, mensagem: String) -> void:
	_total += 1
	if not condicao:
		_falhas += 1
		push_error("FALHOU: " + mensagem)


func _perto(atual: float, esperado: float, mensagem: String) -> void:
	_verificar(is_equal_approx(atual, esperado), "%s (%.4f / %.4f)" % [mensagem, atual, esperado])


func _copias(id: String, quantidade: int) -> void:
	var ids: Array[String] = []
	for indice in range(quantidade):
		ids.append(id)
	Global.save_data["inventory"]["itens"] = ids


func _executar() -> void:
	var dados: Dictionary = Global.save_data.duplicate(true)
	var slot: int = Global.current_slot
	var contando: bool = Global.contando_tempo
	Global.resetar_save_data()
	Global.current_slot = -1
	Global.contando_tempo = false
	_verificar_catalogo(InventarioManager.CATALOGO)
	_verificar_efeitos()
	_verificar_compra_vela()
	_verificar_serializacao()
	Global.save_data = dados
	Global.current_slot = slot
	Global.contando_tempo = contando
	print("Catálogo e efeitos: %d verificações, %d falhas." % [_total, _falhas])
	get_tree().quit(0 if _falhas == 0 else 1)


func _verificar_catalogo(catalogo: CatalogoItens) -> void:
	var ativadores: Dictionary = {
		"baralho_cartas": "sortear_cartas_por_sala",
		"espelho_estranho": "criar_espelhos_por_sala",
		"vitrola": "criar_vitrola_por_sala",
		"vela_dourada": "cura_ao_comprar",
		"manto_adagas": "dano_dash",
		"resina_breu": "duracao_perseguicao_violino",
		"parche_alta_qualidade": "repetir_onda_pandeiro",
		"bocal_ouro": "recuo_trompete",
	}
	_verificar(catalogo.itens.size() == 8, "Catálogo mantém os oito itens.")
	for id in ativadores:
		var item: ItemLoja = catalogo.obter_item(StringName(id))
		_verificar(item != null, "ID preservado: " + id)
		if item == null:
			continue
		var valor: Variant = item.get(ativadores[id])
		_verificar(bool(valor), "Efeito habilitado no recurso: " + id)
		var icone: Texture2D = item.obter_icone()
		_verificar(icone != null, "Arte disponível junto do efeito: " + id)
		if icone != null:
			_verificar(icone.get_image().get_used_rect().has_area(), "Arte contém pixels visíveis: " + id)
	var espelho: ItemLoja = catalogo.obter_item(&"espelho_estranho")
	var reducoes: Variant = espelho.reducoes_espelho
	_verificar(reducoes is PackedFloat32Array and reducoes == PackedFloat32Array([70, 60, 50, 40, 30, 20]), "Progressão do Espelho foi preservada com a arte nova.")


func _verificar_efeitos() -> void:
	for quantidade in [1, 2]:
		_copias("manto_adagas", quantidade)
		_perto(InventarioManager.obter_dano_dash(), 25.0 + (quantidade - 1) * 5.0, "Manto aplica seu dano por cópia.")
		_copias("resina_breu", quantidade)
		var resina: Dictionary = InventarioManager.obter_efeito_resina()
		_perto(float(resina["duracao"]), 0.5 + (quantidade - 1) * 0.2, "Resina aplica o tempo de perseguição.")
		_perto(float(resina["curva_graus_por_segundo"]), 90.0, "Resina mantém a força da curva.")
		_copias("parche_alta_qualidade", quantidade)
		var parche: Dictionary = InventarioManager.obter_efeito_parche()
		_perto(float(parche["multiplicador_dano"]), 0.7 + (quantidade - 1) * 0.06, "Parche aplica o dano da segunda onda.")
		_perto(float(parche["multiplicador_raio"]), 0.7, "Parche mantém a redução de raio.")
		_perto(float(parche["intervalo"]), 0.15, "Parche mantém o intervalo da segunda onda.")
		_copias("bocal_ouro", quantidade)
		var bocal: Dictionary = InventarioManager.obter_efeito_bocal()
		_perto(float(bocal["recuo"]), 0.5 + (quantidade - 1) * 0.1, "Bocal aplica recuo por cópia.")
		_perto(float(bocal["lentidao_percentual"]), 15.0 + (quantidade - 1) * 5.0, "Bocal aplica lentidão por cópia.")
		_perto(float(bocal["duracao"]), 0.3, "Duração da lentidão permanece fixa.")
		_copias("vitrola", quantidade)
		var vitrola: Dictionary = InventarioManager.obter_efeito_vitrola()
		_perto(float(vitrola["dano_por_segundo"]), 6.0 + (quantidade - 1) * 2.0, "Vitrola aplica dano por segundo.")
		_verificar(int(vitrola["golpes"]) == 3 + quantidade - 1, "Vitrola recupera a resistência configurada.")
		_perto(float(vitrola["raio_multiplicador"]), 1.0 + (quantidade - 1) * 0.3, "Vitrola aplica aumento do raio por cópia.")
		_perto(float(vitrola["atracao_multiplicador"]), 2.2, "Vitrola mantém a área de atração.")
		_copias("vela_dourada", quantidade)
		_perto(InventarioManager.obter_multiplicador_cura(), 1.0 + quantidade * 0.05, "Vela aplica bônus de cura por cópia.")
	_copias("espelho_estranho", 7)
	var fatores: Array[float] = InventarioManager.obter_espelhos()
	_verificar(fatores.size() == 2, "Sete cópias criam dois Espelhos.")
	if fatores.size() == 2:
		_perto(fatores[0], 0.8, "Primeiro Espelho chega a 20% de redução.")
		_perto(fatores[1], 0.3, "Segundo Espelho começa com 70% de redução.")
	for dados in [[0, "reducao_dash", 0.3], [10, "reducao_dash", 0.5], [13, "cura", 15.0], [23, "cura", 25.0], [26, "dano", 5.0], [36, "dano", 10.0], [39, "chance_dinheiro", 15.0], [49, "chance_dinheiro", 30.0]]:
		var carta: Dictionary = BaralhoCartas.criar_carta(int(dados[0]))
		_perto(float(carta.get(dados[1], -1.0)), float(dados[2]), "Baralho mantém o efeito do naipe/figura.")


func _verificar_compra_vela() -> void:
	_copias("vela_dourada", 0)
	Global.save_data["run"]["dinheiro"] = 100
	Global.save_data["player"]["vida"] = {"max": 300.0, "atual": 100.0}
	var chave: String = InventarioManager.obter_chave_loja()
	Global.save_data["run"]["lojas"][chave] = {"ids": ["vela_dourada"], "comprados": []}
	var resultado: int = InventarioManager.comprar_item(chave, &"vela_dourada")
	_verificar(resultado == InventarioManager.ResultadoCompra.SUCESSO, "Compra real de Vela continua funcionando.")
	_perto(float(Global.save_data["player"]["vida"]["atual"]), 130.0, "Comprar Vela restaura 30 HP.")
	_perto(InventarioManager.curar_jogador(20.0), 21.0, "Curas posteriores recebem o bônus da Vela comprada.")


func _verificar_serializacao() -> void:
	var caminho: String = "user://catalogo_efeitos_teste_%d.tres" % OS.get_process_id()
	if FileAccess.file_exists(caminho):
		_verificar(false, "Recurso temporário já existe; nenhum arquivo foi sobrescrito.")
		return
	var copia: CatalogoItens = InventarioManager.CATALOGO.duplicate(true) as CatalogoItens
	var erro: Error = ResourceSaver.save(copia, caminho)
	_verificar(erro == OK, "Salvar o recurso com as novas artes funciona.")
	if erro == OK:
		var restaurado: CatalogoItens = ResourceLoader.load(caminho, "", ResourceLoader.CACHE_MODE_IGNORE) as CatalogoItens
		_verificar(restaurado != null, "Catálogo serializado pode ser recarregado.")
		if restaurado != null:
			_verificar_catalogo(restaurado)
			for item in restaurado.itens:
				var original: ItemLoja = InventarioManager.CATALOGO.obter_item(item.id_item)
				for propriedade in item.get_property_list():
					var nome: String = str(propriedade["name"])
					var valor: Variant = original.get(nome)
					if not nome.begins_with("resource_") and int(propriedade["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE and (valor is bool or valor is float or valor is int or valor is PackedFloat32Array):
						_verificar(item.get(nome) == valor, "Parâmetro permanece após salvar o recurso: %s / %s." % [item.id_item, nome])
				var a: Texture2D = original.obter_icone()
				var b: Texture2D = item.obter_icone()
				_verificar(a != null and b != null and a.resource_path == b.resource_path, "Recarregar o catálogo mantém a arte atual: " + String(item.id_item))
	DirAccess.remove_absolute(caminho)
