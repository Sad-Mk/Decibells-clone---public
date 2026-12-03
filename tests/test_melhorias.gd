extends Node
## Executar: godot --headless --path . res://tests/test_melhorias.tscn

class AlvoTeste extends Node3D:
	var dano_recebido: float = 0.0
	func receive_damage(dano: float, _atacante: Node, _arma: Dictionary) -> void:
		dano_recebido += dano

var _falhas: int = 0
var _total: int = 0
var _slot_teste: int = 910000 + OS.get_process_id()
var _dados_anteriores: Dictionary
var _slot_anterior: int
var _tempo_anterior: float
var _contando_anterior: bool
var _kills_anteriores: float
var _jogo: Node3D
var _player: CharacterBody3D
var _ritmo: CanvasLayer
var _popup: CanvasLayer
var _sinais_categoria: int = 0


func _ready() -> void:
	_executar.call_deferred()


func _verificar(condicao: bool, mensagem: String) -> void:
	_total += 1
	if not condicao:
		_falhas += 1
		push_error("FALHOU: " + mensagem)


func _perto(atual: float, esperado: float, mensagem: String) -> void:
	_verificar(is_equal_approx(atual, esperado), "%s (atual: %.6f, esperado: %.6f)" % [mensagem, atual, esperado])


func _nivel(categoria: String, nivel: int) -> void:
	Global.save_data["melhorias"][categoria] = nivel
	ProgressionManager.melhoria_categoria_alterada.emit(categoria, nivel)


func _raio_mundo(colisao: CollisionShape3D) -> float:
	return (colisao.shape as SphereShape3D).radius * absf(colisao.global_basis.get_scale().x)


func _executar() -> void:
	if FileAccess.file_exists(SaveManager.get_save_path(_slot_teste)) or DirAccess.dir_exists_absolute(SaveManager.get_save_path(_slot_teste)):
		push_error("O slot temporário já existe; nenhum save foi alterado.")
		get_tree().quit(1)
		return
	_dados_anteriores = Global.save_data.duplicate(true)
	_slot_anterior = Global.current_slot
	_tempo_anterior = Global.tempo_jogo
	_contando_anterior = Global.contando_tempo
	_kills_anteriores = Global.inimigos_mortos
	Global.current_slot = -1
	Global.resetar_save_data()
	Global.contando_tempo = false
	_verificar(ProgressionManager.obter_pontos_melhoria() == 0, "Nova partida começa sem os 1.000 pontos de teste.")
	var xp: int = ProgressionManager._calcular_xp_nivel(1) + ProgressionManager._calcular_xp_nivel(2) + 5
	ProgressionManager.adicionar_xp(xp)
	_verificar(ProgressionManager.obter_nivel() == 3 and ProgressionManager.obter_xp() == 5, "XP pode subir vários níveis mantendo o excedente.")
	_verificar(ProgressionManager.obter_pontos_melhoria() == 2, "Cada nível ganho concede um ponto.")
	_verificar(not ProgressionManager.investir_ponto_categoria("inexistente"), "Categoria inválida não pode ser comprada.")
	_verificar(ProgressionManager.obter_pontos_melhoria() == 2, "Categoria inválida não consome pontos.")
	Global.resetar_save_data()
	Global.save_data["run"]["seed"] = 123456789
	Global.save_data["melhorias"]["pontos_disponiveis"] = 20
	Global.save_data["run"]["dinheiro"] = 77
	Global.save_data["inventory"]["itens"] = ["baralho_cartas"]
	get_tree().root.size = Vector2i(1280, 720)
	get_tree().root.content_scale_size = Vector2i(1280, 720)
	_jogo = Node3D.new()
	get_tree().root.add_child(_jogo)
	get_tree().current_scene = _jogo
	_ritmo = load("res://Assets/Scenes/UI/hud/sistema-ritmo/RhythmSystem.tscn").instantiate()
	_jogo.add_child(_ritmo)
	_ritmo.set_process(false)
	var cena_player: PackedScene = load("res://Assets/Scenes/Player/Sonata-Player3d.tscn")
	var modelo: CharacterBody3D = cena_player.instantiate()
	var forma_original: SphereShape3D = modelo.get_node("WeaponPivot/Weapon/Hitbox/CollisionShape3D").shape
	var raio_original: float = forma_original.radius
	_player = cena_player.instantiate()
	_jogo.add_child(_player)
	_player.set_process(false)
	_player.set_physics_process(false)
	Global.contando_tempo = false
	_verificar(_player.colisao_trompete.shape != forma_original, "A melhoria usa uma cópia da forma de colisão.")
	modelo.free()
	_verificar(not get_tree().has_group("upgrade_popup"), "Bônus serão testados sem menu de melhorias na árvore.")
	await _verificar_alcance_e_dano()
	_verificar_escala_visual(cena_player)
	_perto(forma_original.radius, raio_original, "O recurso original da cena não é modificado.")
	_verificar_ritmo()
	await _verificar_folego_e_dash()
	_verificar_violino()
	await _verificar_menu_e_save()
	await _verificar_recarregamento(cena_player)
	_verificar_limites_e_save_antigo()
	Global.resetar_save_data()
	_verificar(ProgressionManager.obter_nivel_categoria("folego") == 0, "Nova partida limpa os níveis das melhorias.")
	_verificar(ProgressionManager.obter_pontos_melhoria() == 0, "Nova partida limpa os pontos disponíveis.")
	_jogo.queue_free()
	await get_tree().process_frame
	DirAccess.remove_absolute(SaveManager.get_save_path(_slot_teste))
	Global.save_data = _dados_anteriores
	Global.current_slot = _slot_anterior
	Global.tempo_jogo = _tempo_anterior
	Global.contando_tempo = _contando_anterior
	Global.inimigos_mortos = _kills_anteriores
	print("Melhorias: %d verificações, %d falhas." % [_total, _falhas])
	get_tree().quit(0 if _falhas == 0 else 1)


func _verificar_alcance_e_dano() -> void:
	var raio_trompete: float = _raio_mundo(_player.colisao_trompete)
	var raio_pandeiro: float = _raio_mundo(_player.colisao_pandeiro)
	var alvo: AlvoTeste = AlvoTeste.new()
	_jogo.add_child(alvo)
	alvo.global_position = _player.colisao_trompete.global_position + Vector3.RIGHT * (raio_trompete + 0.015)
	var hurtbox: Area3D = Area3D.new()
	hurtbox.add_to_group("hurtbox")
	hurtbox.set_meta("owner", alvo)
	var colisao: CollisionShape3D = CollisionShape3D.new()
	var forma: SphereShape3D = SphereShape3D.new()
	forma.radius = 0.001
	colisao.shape = forma
	hurtbox.add_child(colisao)
	alvo.add_child(hurtbox)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_verificar(not _player.hitbox.get_overlapping_areas().has(hurtbox), "Alvo além do alcance-base não entra na hitbox.")
	_verificar(ProgressionManager.investir_ponto_categoria("folego"), "Investe um ponto em Fôlego sem precisar do menu.")
	_perto(_raio_mundo(_player.colisao_trompete), raio_trompete + 0.03, "Fôlego aumenta o alcance do Trompete em 0,03 unidades.")
	_perto(_raio_mundo(_player.colisao_pandeiro), raio_pandeiro, "Fôlego preserva o alcance do Pandeiro.")
	await get_tree().physics_frame
	await get_tree().physics_frame
	_verificar(_player.hitbox.get_overlapping_areas().has(hurtbox), "Novo alcance atinge um alvo que antes estava fora.")
	var arma: Dictionary = Global.save_data["weapons"]["trompete"]
	CombatManager.attack(_player, _player.hitbox, arma, {"critico": false, "multiplicador": 1.0})
	_perto(alvo.dano_recebido, float(arma["dano"]["unico"]) * 1.3, "Ataque real aplica os 30% de dano de Fôlego.")
	var antes: Dictionary = Global.save_data["weapons"].duplicate(true)
	for dados in [["folego", "trompete"], ["ritmo", "pandeiro"], ["finesse", "violino"]]:
		_nivel(dados[0], 3)
		for critico in [false, true]:
			var arma_atual: Dictionary = Global.save_data["weapons"][dados[1]]
			var base: float = arma_atual["dano"]["critico" if critico else "unico"]
			_perto(CombatManager._calcular_dano(arma_atual, {"critico": critico, "multiplicador": 1.0}), base * 1.9, "Dano acumulado correto: %s / crítico %s." % [dados[1], critico])
	_verificar(Global.save_data["weapons"] == antes, "Calcular bônus não altera os valores-base das armas.")
	_perto(_raio_mundo(_player.colisao_pandeiro), raio_pandeiro + 0.09, "Ritmo aumenta somente o alcance do Pandeiro.")
	var alcance_antes: float = _raio_mundo(_player.colisao_trompete)
	_nivel("finesse", 8)
	_perto(_raio_mundo(_player.colisao_trompete), alcance_antes, "Finesse não aumenta a área de efeito do Trompete.")
	_player._atualizar_alcances_melhoria()
	_player._atualizar_alcances_melhoria()
	_perto(_raio_mundo(_player.colisao_trompete), alcance_antes, "Atualizar a hitbox repetidamente não acumula o bônus.")
	alvo.queue_free()


func _verificar_escala_visual(cena_player: PackedScene) -> void:
	var modelo: CharacterBody3D = cena_player.instantiate()
	var escala_trompete: Vector3 = modelo.get_node("WeaponPivot/Weapon/AnimatedSprite3D").scale
	var escala_pandeiro: Vector3 = modelo.get_node("TambourineAttack/effectTambourine").scale
	modelo.free()
	_nivel("folego", 0)
	_nivel("ritmo", 0)
	var raio_trompete: float = _raio_mundo(_player.colisao_trompete)
	var raio_pandeiro: float = _raio_mundo(_player.colisao_pandeiro)
	for nivel in [0, 1, 10, 0]:
		_nivel("folego", nivel)
		_verificar(_player.pandeiro_effect.scale.is_equal_approx(escala_pandeiro * (_raio_mundo(_player.colisao_pandeiro) / raio_pandeiro)), "Fôlego não altera o visual do Pandeiro.")
		_nivel("ritmo", nivel)
		var esperado_trompete: Vector3 = escala_trompete * ((raio_trompete + nivel * 0.03) / raio_trompete)
		var esperado_pandeiro: Vector3 = escala_pandeiro * ((raio_pandeiro + nivel * 0.03) / raio_pandeiro)
		_verificar(_player.animacao_atk.scale.is_equal_approx(esperado_trompete), "Visual do Trompete acompanha o raio e preserva a escala da cena: nível %d." % nivel)
		_verificar(_player.pandeiro_effect.scale.is_equal_approx(esperado_pandeiro), "Visual do Pandeiro acompanha o raio e preserva a escala da cena: nível %d." % nivel)
		_player._atualizar_alcances_melhoria()
		_player._atualizar_alcances_melhoria()
		_verificar(_player.animacao_atk.scale.is_equal_approx(esperado_trompete) and _player.pandeiro_effect.scale.is_equal_approx(esperado_pandeiro), "Atualizar novamente não multiplica a escala visual.")


func _verificar_ritmo() -> void:
	_ritmo.janela_perfect_ms = 60.0
	_nivel("ritmo", 0)
	_perto(_ritmo._obter_janela_perfect_segundos(), 0.06, "Tolerância-base continua em 60 ms.")
	_nivel("ritmo", 1)
	_perto(_ritmo._obter_janela_perfect_segundos(), 0.09, "Ritmo soma 30 ms por nível, em vez de 0,03%.")
	var nota: Area2D = load("res://Assets/Scenes/UI/hud/sistema-ritmo/Note.tscn").instantiate()
	_ritmo.notes_container.add_child(nota)
	_ritmo._scheduled_notes = {"teste": {"note": nota, "target": 100.0, "consumed": false}}
	_ritmo._music_time = 100.08
	_verificar(_ritmo._get_perfect_note() == nota, "Um ataque a 80 ms é aceito com Ritmo nível 1.")
	_nivel("ritmo", 0)
	_verificar(_ritmo._get_perfect_note() == null, "Um ataque a 80 ms fica fora da janela-base de 60 ms.")
	_nivel("ritmo", 4)
	_perto(_ritmo._obter_janela_perfect_segundos(), 0.18, "Ritmo acumula a tolerância em segundos.")
	nota.configurar_ritmo(100.0, Vector2(100, 0), Vector2.ZERO, 300.0, 0.6)
	nota.atualizar_tempo_musica(100.7, 0.8)
	_verificar(not nota.is_queued_for_deletion(), "Uma nota existente aceita aumento da margem de remoção.")
	nota.atualizar_tempo_musica(100.81, 0.8)
	_verificar(nota.is_queued_for_deletion(), "A nota é removida depois da margem atualizada.")
	_ritmo._scheduled_notes.clear()


func _verificar_folego_e_dash() -> void:
	_nivel("folego", 1)
	_perto(ProgressionManager.obter_espera_folego(), 1.44, "Fôlego nível 1 reduz 0,06 s da espera.")
	Global.save_data["player"]["municao"]["atual"] = 50.0
	Global.save_data["player"]["vida"]["atual"] = 100.0
	var max_vida: float = Global.save_data["player"]["vida"]["max"]
	var max_folego: float = Global.save_data["player"]["municao"]["max"]
	_player.tempo_sem_breath = 0.0
	_player.atacar()
	_perto(_player.tempo_sem_breath, 1.44, "Um MISS inicia a espera reduzida no player real.")
	var folego: float = Global.save_data["player"]["municao"]["atual"]
	_player.gain_breath(10)
	_perto(Global.save_data["player"]["municao"]["atual"], folego, "Recuperação respeita a espera ativa.")
	_player._process(1.44)
	_player._process(0.1)
	_perto(Global.save_data["player"]["municao"]["atual"], folego + 3.0, "Taxa de recuperação continua em 30 por segundo.")
	_perto(Global.save_data["player"]["vida"]["max"], max_vida, "Novas melhorias não aumentam vida máxima.")
	_perto(Global.save_data["player"]["municao"]["max"], max_folego, "Novas melhorias não aumentam Fôlego máximo.")
	_nivel("finesse", 4)
	_player.ultima_direcao = Vector3.FORWARD
	_player.esquivar()
	_perto(_player.dash_tempo_total_atual, 0.25 + 2.5 - 0.6, "Finesse nível 4 reduz 0,60 s, preservando a duração do Dash.")
	get_tree().paused = true
	await get_tree().create_timer(0.3, true).timeout
	_verificar(_player.esquivando, "A duração do Dash também para com o jogo pausado.")
	get_tree().paused = false
	await get_tree().create_timer(0.3, true).timeout
	_verificar(not _player.esquivando and not _player.invulneravel, "Dash termina e remove a invulnerabilidade ao retomar o jogo.")
	_player._process(_player.dash_tempo_total_atual)
	_verificar(_player.pode_esquivar, "A recarga reduzida devolve a disponibilidade do Dash.")
	_nivel("folego", 100)
	_player.tempo_sem_breath = 0.0
	_verificar(_player.carcereiro_receber_grito(10, 0.5, 2.0), "Desmoralizar ainda pode afetar o player.")
	_perto(_player.tempo_sem_breath, 2.0, "Fôlego não encurta o bloqueio imposto pelo Carcereiro.")


func _verificar_violino() -> void:
	_nivel("finesse", 4)
	var arma: Dictionary = Global.save_data["weapons"]["violino"]
	var antes: Dictionary = arma.duplicate(true)
	_player.disparar_violino(arma, {"critico": false, "multiplicador": 1.0})
	var projetil: Area3D = _jogo.get_child(_jogo.get_child_count() - 1) as Area3D
	_verificar(projetil != null, "Ataque de Violino cria o projétil real.")
	if projetil == null:
		return
	projetil.set_physics_process(false)
	_perto(projetil.alcance, float(arma["projetil"]["alcance"]) + 0.12, "Finesse aumenta a distância do projétil em unidades do mundo.")
	_perto(projetil.dano, float(arma["dano"]["unico"]) * 2.2, "Projétil recebe os 120% de dano acumulado.")
	_verificar(not projetil.habilidade_teleguiada_ativa, "Finesse não concede o antigo efeito teleguiado reservado aos itens.")
	_verificar(arma == antes, "Disparar não altera os dados-base do Violino.")
	projetil._physics_process((projetil.alcance - 0.01) / projetil.velocidade)
	_verificar(not projetil.is_queued_for_deletion(), "Projétil permanece antes do alcance ampliado.")
	projetil._physics_process(0.02 / projetil.velocidade)
	_verificar(projetil.is_queued_for_deletion(), "Projétil termina depois do alcance ampliado.")


func _verificar_menu_e_save() -> void:
	_nivel("folego", 0)
	_nivel("ritmo", 0)
	_nivel("finesse", 0)
	Global.save_data["melhorias"]["pontos_disponiveis"] = 3
	Global.current_slot = _slot_teste
	_popup = load("res://Assets/Scenes/UI/upgrades/UpgradePopup.tscn").instantiate()
	_jogo.add_child(_popup)
	_verificar(not _popup.raiz.visible and not get_tree().paused, "Menu não abre automaticamente ao gerar a sala.")
	_popup.abrir()
	_verificar(_popup.raiz.visible and get_tree().paused, "Abrir melhorias pausa a partida.")
	_popup.folego_melhorar_button.pressed.emit()
	_popup.ritmo_melhorar_button.pressed.emit()
	_popup.finesse_melhorar_button.pressed.emit()
	_verificar(ProgressionManager.obter_pontos_melhoria() == 0, "Três compras consomem três pontos.")
	for categoria in ["folego", "ritmo", "finesse"]:
		_verificar(ProgressionManager.obter_nivel_categoria(categoria) == 1, "Compra melhora a categoria correta: " + categoria)
	_verificar(_popup.folego_melhorar_button.disabled and _popup.ritmo_melhorar_button.disabled and _popup.finesse_melhorar_button.disabled, "Sem pontos, os três botões ficam indisponíveis.")
	var melhorias: Dictionary = Global.save_data["melhorias"].duplicate(true)
	_verificar(not ProgressionManager.investir_ponto_categoria("folego"), "Cliques sem pontos não concedem níveis extras.")
	_verificar(Global.save_data["melhorias"] == melhorias, "Tentativa sem pontos preserva os dados.")
	_verificar(ProgressionManager.obter_dinheiro() == 77 and Global.save_data["inventory"]["itens"] == ["baralho_cartas"], "Melhorias preservam dinheiro e inventário.")
	var folego: Label = _popup.folego_card.get_node("Conteudo/BeneficioSecundarioLabel")
	var ritmo: Label = _popup.ritmo_card.get_node("Conteudo/BeneficioSecundarioLabel")
	var finesse: Label = _popup.finesse_card.get_node("Conteudo/BeneficioSecundarioLabel")
	_verificar(folego.text.contains("1,44 s") and folego.text.contains("0,06 s"), "Menu apresenta espera e redução reais de Fôlego.")
	_verificar(ritmo.text.contains("+0,03 s"), "Menu identifica a unidade da margem de erro.")
	_verificar(finesse.text.contains("2,35 s") and finesse.text.contains("0,15 s"), "Menu apresenta espera e redução reais do Dash.")
	_verificar(_popup.finesse_card.get_node_or_null("Conteudo/HabilidadeLabel") == null, "Menu não anuncia a antiga habilidade de Finesse.")
	await get_tree().process_frame
	await get_tree().process_frame
	var painel: Control = _popup.get_node("Raiz/Centralizador/Painel")
	_verificar(painel.get_global_rect().position.x >= 0 and painel.get_global_rect().end.x <= 1280, "Descrições cabem na largura da tela de 1280 pixels.")
	_verificar_erro_save()
	_popup.fechar()
	_verificar(not get_tree().paused and not _popup.raiz.visible, "Fechar melhorias retoma a partida.")
	_popup.queue_free()
	await get_tree().process_frame


func _verificar_erro_save() -> void:
	var caminho: String = SaveManager.get_save_path(_slot_teste + 1)
	if FileAccess.file_exists(caminho) or DirAccess.dir_exists_absolute(caminho):
		_verificar(false, "Caminho temporário da simulação deve estar livre.")
		return
	DirAccess.make_dir_absolute(caminho)
	Global.current_slot = _slot_teste + 1
	Global.save_data["melhorias"]["pontos_disponiveis"] = 1
	var antes: Dictionary = Global.save_data["melhorias"].duplicate(true)
	ProgressionManager.melhoria_categoria_alterada.connect(_contar_sinal)
	_sinais_categoria = 0
	print("Falha de gravação: o próximo erro de abertura do SaveManager é esperado.")
	_popup.folego_melhorar_button.pressed.emit()
	_verificar(Global.save_data["melhorias"] == antes, "Falha de gravação devolve o ponto e o nível anterior.")
	_verificar(_sinais_categoria == 0, "Falha de gravação não aplica novos bônus ao player.")
	_verificar(_popup.status_label.text.contains("Não foi possível salvar"), "Menu explica a falha de gravação.")
	ProgressionManager.melhoria_categoria_alterada.disconnect(_contar_sinal)
	DirAccess.remove_absolute(caminho)
	Global.current_slot = _slot_teste


func _contar_sinal(_categoria: String, _nivel_atual: int) -> void:
	_sinais_categoria += 1


func _verificar_recarregamento(cena_player: PackedScene) -> void:
	Global.resetar_save_data()
	_verificar(SaveManager.carregar(_slot_teste), "Compras das melhorias são salvas automaticamente.")
	for categoria in ["folego", "ritmo", "finesse"]:
		_verificar(ProgressionManager.obter_nivel_categoria(categoria) == 1, "Save/load preserva a categoria: " + categoria)
	_verificar(ProgressionManager.obter_pontos_melhoria() == 0, "Save/load preserva os pontos gastos.")
	_verificar(not get_tree().has_group("upgrade_popup"), "Restauração do player não depende da cena de melhorias.")
	_player.queue_free()
	await get_tree().process_frame
	_player = cena_player.instantiate()
	_jogo.add_child(_player)
	_player.set_process(false)
	_player.set_physics_process(false)
	Global.contando_tempo = false
	_perto((_player.colisao_trompete.shape as SphereShape3D).radius, _player.raio_original_trompete + 0.03 / 2.0, "Player restaurado aplica o alcance salvo de Fôlego.")
	_perto(ProgressionManager.obter_espera_folego(), 1.44, "Player restaurado conserva a espera de Fôlego.")
	_perto(ProgressionManager.obter_recarga_dash(), 2.35, "Player restaurado conserva a recarga do Dash.")


func _verificar_limites_e_save_antigo() -> void:
	_nivel("folego", 25)
	_perto(ProgressionManager.obter_espera_folego(), 0.0, "Fôlego pode zerar a espera de recuperação.")
	_perto(ProgressionManager.obter_incremento_categoria("folego", "recuperacao_folego"), 0.0, "Próximo nível não promete reduzir uma espera já zerada.")
	_nivel("finesse", 16)
	_perto(ProgressionManager.obter_incremento_categoria("finesse", "recarga_dash"), 0.1, "Último incremento de Dash reduz somente o tempo restante.")
	_nivel("finesse", 17)
	_perto(ProgressionManager.obter_recarga_dash(), 0.0, "Recarga do Dash nunca fica negativa.")
	_nivel("folego", 100)
	_nivel("finesse", 100)
	_perto(ProgressionManager.obter_bonus_categoria("folego", "dano"), 3000.0, "Dano continua evoluindo depois de zerar a espera.")
	_perto(ProgressionManager.obter_bonus_categoria("finesse", "alcance"), 3.0, "Alcance continua evoluindo depois de zerar a recarga.")
	var popup: CanvasLayer = load("res://Assets/Scenes/UI/upgrades/UpgradePopup.tscn").instantiate()
	_jogo.add_child(popup)
	_verificar(popup._texto_proximo_nivel("folego").contains("já está em 0 s"), "Descrição reconhece o limite de Fôlego.")
	_verificar(popup._texto_proximo_nivel("finesse").contains("já está em 0 s"), "Descrição reconhece o limite de recarga.")
	popup.queue_free()
	var antigo: Dictionary = Global.save_data_padrao.duplicate(true)
	antigo.erase("melhorias")
	antigo["run"]["seed"] = "123456789"
	var arquivo: FileAccess = FileAccess.open(SaveManager.get_save_path(_slot_teste), FileAccess.WRITE)
	arquivo.store_string(JSON.stringify(antigo))
	arquivo.close()
	_verificar(SaveManager.carregar(_slot_teste), "Save antigo sem campo de melhorias ainda carrega.")
	_verificar(ProgressionManager.obter_nivel_categoria("ritmo") == 0, "Save antigo recebe níveis padrão válidos.")
