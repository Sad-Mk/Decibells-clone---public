class_name MantoAdagas
extends Node3D
## Detecta contatos do corpo durante o Dash, sem repetir dano no mesmo inimigo.

var _atingidos: Dictionary = {}
var _varredura: ShapeCast3D


func iniciar_dash() -> void:
	_atingidos.clear()


func aplicar_contatos(jogador: CharacterBody3D, corpo: CollisionShape3D, inicio: Transform3D) -> void:
	if jogador.get("esquivando") != true or jogador.get("morto") == true:
		return
	var dano: float = InventarioManager.obter_dano_dash()
	if dano <= 0.0 or corpo == null or corpo.shape == null:
		return
	_preparar_varredura(corpo.shape)
	var trecho: Transform3D = inicio
	# Usa os trechos reais do movimento, incluindo desvios ao deslizar em paredes.
	for indice in range(jogador.get_slide_collision_count()):
		var colisao: KinematicCollision3D = jogador.get_slide_collision(indice)
		_varrer(trecho, colisao.get_travel(), jogador, dano)
		trecho.origin += colisao.get_travel()
		for contato in range(colisao.get_collision_count()):
			_atingir(colisao.get_collider(contato) as Node, jogador, dano)
	_varrer(trecho, corpo.global_position - trecho.origin, jogador, dano)


func _preparar_varredura(forma: Shape3D) -> void:
	if _varredura == null:
		_varredura = ShapeCast3D.new()
		_varredura.name = "VarreduraManto"
		_varredura.enabled = false
		_varredura.collide_with_areas = true
		_varredura.collide_with_bodies = false
		_varredura.collision_mask = 0xFFFFFFFF
		add_child(_varredura)
	_varredura.shape = forma


func _varrer(inicio: Transform3D, deslocamento: Vector3, jogador: CharacterBody3D, dano: float) -> void:
	_varredura.global_transform = inicio
	_varredura.target_position = inicio.basis.inverse() * deslocamento
	_varredura.clear_exceptions()
	_varredura.force_shapecast_update()
	var excluidos: Dictionary = {}
	# ShapeCast informa o primeiro ponto de contato. Exclui os objetos já vistos
	# para alcançar também outras hurtboxes atravessadas no mesmo trecho.
	while _varredura.is_colliding():
		var avancou: bool = false
		for indice in range(_varredura.get_collision_count()):
			var rid: RID = _varredura.get_collider_rid(indice)
			if not excluidos.has(rid):
				excluidos[rid] = true
				_varredura.add_exception_rid(rid)
				avancou = true
			var area: Area3D = _varredura.get_collider(indice) as Area3D
			if area != null and area.is_in_group("hurtbox"):
				var dono: Variant = area.get_meta("owner", null)
				if dono is Node:
					_atingir(dono, jogador, dano)
		if not avancou:
			break
		_varredura.force_shapecast_update()


func _atingir(alvo: Node, jogador: CharacterBody3D, dano: float) -> void:
	if not is_instance_valid(alvo) or alvo.is_queued_for_deletion():
		return
	if alvo == jogador or jogador.is_ancestor_of(alvo):
		return
	if not alvo.is_in_group("inimigos") or not alvo.has_method("receive_damage"):
		return
	var id: int = alvo.get_instance_id()
	if _atingidos.has(id):
		return
	_atingidos[id] = true
	alvo.call("receive_damage", dano, jogador, {"tipo": "item", "id_item": "manto_adagas"})
