class_name BocalOuro
extends Node
## Lentidão temporária. O recuo é um deslocamento único com colisões.

const META_EFEITO: StringName = &"decibells_efeito_bocal"

var _percentual: float = 0.0
var _tempo_restante: float = 0.0


static func aplicar(atacante: Node3D, inimigo: CharacterBody3D, arma: Dictionary) -> void:
	if str(arma.get("tipo", "")) != "folego":
		return
	if not is_instance_valid(atacante) or not is_instance_valid(inimigo):
		return
	if inimigo.is_queued_for_deletion() or inimigo.get("morto") == true:
		return
	if not inimigo.is_in_group("inimigos") or inimigo.is_in_group("chefes"):
		return
	var efeito: Dictionary = InventarioManager.obter_efeito_bocal()
	var intensidade: float = 0.5 if inimigo.is_in_group("mini_chefes") else 1.0
	var percentual: float = float(efeito["lentidao_percentual"]) * intensidade
	var duracao: float = float(efeito["duracao"])
	if percentual > 0.0 and duracao > 0.0:
		var status: BocalOuro = _obter_status(inimigo)
		if status == null:
			status = BocalOuro.new()
			status.name = "EfeitoBocalOuro"
			inimigo.add_child(status)
			inimigo.set_meta(META_EFEITO, status)
		status._percentual = maxf(status._percentual, percentual)
		status._tempo_restante = duracao
		status.set_process(true)
	var recuo: float = float(efeito["recuo"]) * intensidade
	var direcao: Vector3 = inimigo.global_position - atacante.global_position
	direcao.y = 0.0
	if recuo > 0.0 and direcao.length_squared() > 0.000001:
		inimigo.move_and_collide(direcao.normalized() * recuo)


static func _obter_status(inimigo: Node) -> BocalOuro:
	if not inimigo.has_meta(META_EFEITO):
		return null
	var status: Variant = inimigo.get_meta(META_EFEITO)
	if is_instance_valid(status) and status is BocalOuro and not status.is_queued_for_deletion():
		return status
	return null


static func obter_fator_movimento(inimigo: Node) -> float:
	var status: BocalOuro = _obter_status(inimigo)
	if status == null or status._tempo_restante <= 0.0:
		return 1.0
	return 1.0 - clampf(status._percentual, 0.0, 100.0) / 100.0


static func mover(inimigo: CharacterBody3D) -> bool:
	var fator: float = obter_fator_movimento(inimigo)
	if is_equal_approx(fator, 1.0):
		return inimigo.move_and_slide()
	var original: Vector3 = inimigo.velocity
	inimigo.velocity = Vector3(original.x * fator, original.y, original.z * fator)
	var colidiu: bool = inimigo.move_and_slide()
	# Conserva a velocidade desejada e a resposta às colisões. Assim o mesmo
	# valor não é multiplicado novamente a cada quadro quando a IA está parada.
	if fator > 0.0:
		inimigo.velocity.x /= fator
		inimigo.velocity.z /= fator
	else:
		inimigo.velocity.x = original.x
		inimigo.velocity.z = original.z
	return colidiu


func _process(delta: float) -> void:
	_tempo_restante = maxf(0.0, _tempo_restante - delta)
	if _tempo_restante <= 0.0:
		_percentual = 0.0
		set_process(false)
