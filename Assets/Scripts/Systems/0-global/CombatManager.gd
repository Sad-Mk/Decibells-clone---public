extends Node

const DAMAGE_TEXT = preload("res://Assets/Scenes/UI/information/retorno/DamageText.tscn")


func attack(
	attacker,
	hitbox: Area3D,
	weapon_data: Dictionary,
	timing: Dictionary,
	consultar_formas: bool = false
	):
	var dano = _calcular_dano(
		weapon_data,
		timing
	)
	aplicar_dano_area(attacker, hitbox, weapon_data, dano, null, consultar_formas)


func aplicar_dano_area(attacker: Node, hitbox: Area3D, weapon_data: Dictionary, dano: float, origem: Node3D = null, consultar_formas: bool = false) -> void:
	# A repetição do Parche já guarda o dano calculado no disparo original.
	var atingidos: Dictionary = {}
	var areas: Array[Area3D] = _consultar_formas(hitbox) if consultar_formas else hitbox.get_overlapping_areas()
	var origem_efeitos: Node = origem if is_instance_valid(origem) else attacker
	for area in areas:
		if !area.is_in_group("hurtbox"):
			continue
		var enemy: Node = area.get_meta("owner", null) as Node
		if not is_instance_valid(enemy) or enemy == attacker or enemy.is_queued_for_deletion():
			continue
		if enemy.has_method("receive_damage"):
			var id: int = enemy.get_instance_id()
			if atingidos.has(id):
				continue
			atingidos[id] = true
			var vida_antes: Variant = enemy.get("vida")
			enemy.receive_damage(
				dano,
				attacker,
				weapon_data
			)
			if not is_instance_valid(enemy):
				continue

			_aplicar_knockback(
				origem_efeitos,
				enemy,
				weapon_data
			)
			var recebeu_dano: bool = dano > 0.0
			if vida_antes is float or vida_antes is int:
				recebeu_dano = recebeu_dano and float(enemy.get("vida")) < float(vida_antes)
			if recebeu_dano:
				BocalOuro.aplicar(origem_efeitos as Node3D, enemy as CharacterBody3D, weapon_data)


func _consultar_formas(hitbox: Area3D) -> Array[Area3D]:
	var areas: Array[Area3D] = []
	# Consulta imediata: posição e orientação do Espelho mudam neste mesmo ataque.
	for no in hitbox.find_children("*", "CollisionShape3D", true, false):
		var colisao: CollisionShape3D = no as CollisionShape3D
		if colisao.disabled or colisao.shape == null:
			continue
		var consulta: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		consulta.shape = colisao.shape
		consulta.transform = colisao.global_transform
		consulta.collision_mask = hitbox.collision_mask
		consulta.collide_with_areas = true
		consulta.collide_with_bodies = false
		for resultado in hitbox.get_world_3d().direct_space_state.intersect_shape(consulta, 256):
			var area: Area3D = resultado["collider"] as Area3D
			if area != null and not areas.has(area):
				areas.append(area)
	return areas


# ============================================================
# KNOCKBACK - APLICAR O BÔNUS DA MELHORIA
# ============================================================

func _aplicar_knockback(
	attacker: Node,
	enemy: Node,
	weapon_data: Dictionary
	) -> void:

	if not is_instance_valid(attacker):
		return

	if not is_instance_valid(enemy):
		return

	if not (attacker is Node3D) or not (enemy is Node3D):
		return

	# Obtém a força-base configurada nos dados da arma.
	var dados_ataque: Dictionary = weapon_data.get("ataque", {})
	var forca_base: float = float(
		dados_ataque.get("knockback_base", 0.0)
	)

	if forca_base <= 0.0:
		return

	# Calcula a força final sem alterar a força-base.
	# Mantém somente o knockback-base da arma.
	var forca_final: float = forca_base

	# Direção do empurrão: do atacante para o inimigo.
	var atacante_3d: Node3D = attacker as Node3D
	var inimigo_3d: Node3D = enemy as Node3D

	var direcao: Vector3 = (
		inimigo_3d.global_position
		- atacante_3d.global_position
	)

	direcao.y = 0.0

	if direcao.length_squared() <= 0.001:
		return

	# Procura o componente EnemyAI entre os descendentes.
	for filho in inimigo_3d.find_children("*", "Node", true, false):
		if filho is EnemyAI:
			var ia: EnemyAI = filho as EnemyAI
			ia.aplicar_knockback(direcao, forca_final)
			return

func _calcular_dano(
	weapon_data: Dictionary,
	timing: Dictionary
	) -> float:

	# --------------------------------------------------------
	# 1. Dano-base e crítico
	# --------------------------------------------------------

	var tipo_dano: String = "unico"

	if bool(timing.get("critico", false)):
		tipo_dano = "critico"

	var dados_dano: Dictionary = weapon_data.get("dano", {})
	var dano: float = float(dados_dano.get(tipo_dano, 0.0))

	# Mantém o multiplicador original do sistema de ritmo.
	dano *= float(timing.get("multiplicador", 1.0))


	# --------------------------------------------------------
	# 2. Consultar a melhoria da categoria da arma
	# --------------------------------------------------------

	var categoria: String = str(weapon_data.get("tipo", ""))
	var bonus_percentual: float = _obter_bonus_dano(categoria)

	# Aplica o bônus sem alterar o dano-base salvo no Global.
	dano *= 1.0 + bonus_percentual / 100.0

	# Espadas soma dano fixo depois dos multiplicadores da arma.
	if categoria in ["folego", "ritmo", "finesse"]:
		dano += BaralhoCartas.obter_bonus_dano()

	return dano

func _obter_bonus_dano(categoria: String) -> float:
	return ProgressionManager.obter_bonus_categoria(
		categoria,
		"dano"
	)
