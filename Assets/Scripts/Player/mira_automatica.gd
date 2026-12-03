extends RefCounted
## Prioriza a mira manual sem disparar ataques nem alterar o ritmo.

const GRUPO_INIMIGOS := &"inimigos"
const GRUPO_SALAS := &"audio_door"

var ultima_direcao_manual := Vector3.BACK
var tempo_mouse_restante := 0.0


func registrar_mouse(direcao: Vector3, tempo_manual: float) -> void:
	ultima_direcao_manual = direcao
	tempo_mouse_restante = tempo_manual


func resolver_direcao(player: Node3D, delta: float, analogico: Vector3, habilitada: bool) -> Vector3:
	tempo_mouse_restante = maxf(0.0, tempo_mouse_restante - delta)

	# Enquanto o analógico estiver inclinado, o jogador tem pleno controle.
	if analogico != Vector3.ZERO:
		ultima_direcao_manual = analogico
		tempo_mouse_restante = 0.0
		return analogico

	if not habilitada or tempo_mouse_restante > 0.0:
		return Vector3.ZERO

	var alvo := selecionar_alvo(player)
	if alvo == null:
		return ultima_direcao_manual

	return _direcao_horizontal(player, alvo)


func selecionar_alvo(player: Node3D) -> Node3D:
	if not is_instance_valid(player) or not player.is_inside_tree():
		return null

	var sala := _sala_do_jogador(player)
	var alvo: Node3D = null
	var menor_distancia := INF

	for candidato in player.get_tree().get_nodes_in_group(GRUPO_INIMIGOS):
		if not candidato is Node3D or not is_instance_valid(candidato):
			continue
		var inimigo := candidato as Node3D
		if (
			inimigo == player
			or not inimigo.is_inside_tree()
			or inimigo.is_queued_for_deletion()
			or inimigo.get("morto") == true
			or not inimigo.has_method("receive_damage")
			or inimigo.get_viewport() != player.get_viewport()
		):
			continue
		var vida: Variant = inimigo.get("vida")
		if (vida is float or vida is int) and float(vida) <= 0.0:
			continue
		if _sala_do_inimigo(inimigo) != sala:
			continue

		var distancia := _direcao_horizontal(player, inimigo).length_squared()
		if distancia > 0.0001 and distancia < menor_distancia:
			alvo = inimigo
			menor_distancia = distancia

	return alvo


func _direcao_horizontal(player: Node3D, alvo: Node3D) -> Vector3:
	var direcao := alvo.global_position - player.global_position
	direcao.y = 0.0
	return direcao


func _sala_do_jogador(player: Node3D) -> Node:
	# A câmera da arena também pertence à sala, mesmo após o teletransporte.
	var sala := _sala_ancestral(player.get_viewport().get_camera_3d())
	if is_instance_valid(sala):
		return sala

	var gerador := player.get_parent()
	if is_instance_valid(gerador) and gerador.has_method("find_room_at_position"):
		return gerador.call("find_room_at_position", player.global_position) as Node

	return _sala_ancestral(player)


func _sala_do_inimigo(inimigo: Node3D) -> Node:
	# A maioria dos inimigos é adicionada diretamente à cena do jogo;
	# o Room grava o ID real antes de instanciá-los.
	var id := int(inimigo.get_meta(&"audio_room_id", 0))
	if id != 0 and is_instance_id_valid(id):
		var sala := instance_from_id(id) as Node
		if is_instance_valid(sala) and sala.is_inside_tree():
			return sala

	var sala := _sala_ancestral(inimigo)
	if is_instance_valid(sala):
		return sala

	var ai := inimigo.get_node_or_null("EnemyAI")
	if is_instance_valid(ai):
		return ai.get("current_room") as Node
	return null


func _sala_ancestral(no: Node) -> Node:
	while is_instance_valid(no):
		if no.is_in_group(GRUPO_SALAS):
			return no
		no = no.get_parent()
	return null
