class_name VitrolaSala
extends Node

const CENA: PackedScene = preload("res://Assets/Scenes/Itens/Vitrola.tscn")
const META: StringName = &"decibells_vitrola_sala"
var sala: Node3D
var jogador: Node3D
var vitrola: CharacterBody3D


static func eh_vitrola(no: Node) -> bool:
	return is_instance_valid(no) and no.is_in_group("vitrolas_itens")


static func entrar_sala(room: Node3D, player: Node3D, forcar: bool = false) -> void:
	if not is_instance_valid(player) or player.get("morto") == true:
		return
	var gerente: VitrolaSala = player.get_meta(META) as VitrolaSala if player.has_meta(META) else null
	if not is_instance_valid(gerente):
		gerente = VitrolaSala.new()
		gerente.jogador = player
		player.set_meta(META, gerente)
		player.add_child(gerente)
	if gerente.sala == room and not forcar:
		return
	if is_instance_valid(gerente.vitrola):
		gerente.vitrola.queue_free()
	gerente.sala = room
	gerente.vitrola = null
	var run: Dictionary = Global.save_data["run"]
	var id: String = str(room.get("room_id")) if int(room.get("room_id")) >= 0 else str(room.get_path())
	var chave: String = "%s:%d:%s" % [str(run.get("seed", 0)), int(run.get("andar", {}).get("numero", 1)), id]
	var estado: Dictionary = run.get("vitrola", {}) if run.get("vitrola", {}) is Dictionary else {}
	if forcar or str(estado.get("chave_sala", "")) != chave:
		var quantidade: int = InventarioManager.obter_quantidade(&"vitrola")
		var efeito: Dictionary = InventarioManager.obter_efeito_vitrola(quantidade)
		estado = {"chave_sala": chave, "copias": quantidade, "golpes_restantes": int(efeito["golpes"])}
		run["vitrola"] = estado
	if int(estado.get("golpes_restantes", 0)) <= 0:
		return
	var instancia: CharacterBody3D = CENA.instantiate()
	room.add_child(instancia)
	if not instancia.configurar(player, room, estado):
		instancia.queue_free()
		return
	gerente.vitrola = instancia


static func aplicar_golpe(alvo: CharacterBody3D, inimigo: Node, dano: float) -> void:
	if not is_instance_valid(alvo) or dano <= 0.0:
		return
	if eh_vitrola(alvo):
		alvo.call("receber_golpe", inimigo)
	else:
		alvo.call("receive_damage", dano)


static func ao_receber_dano(inimigo: Node, atacante: Node) -> void:
	if not is_instance_valid(atacante) or not atacante is CharacterBody3D:
		return
	if not atacante.is_in_group("Player3d") and not atacante.is_in_group("Player"):
		return
	var ia: EnemyAI = inimigo.get_node_or_null("EnemyAI") as EnemyAI
	if ia == null or (not eh_vitrola(ia.target) and not eh_vitrola(inimigo.get("player") as Node)):
		return
	if inimigo.has_method("_definir_player"):
		inimigo.call("_definir_player", atacante)
	else:
		inimigo.set("player", atacante)
	ia.set_target(atacante)


static func pertence_sala(inimigo: Node, room: Node3D) -> bool:
	var ia: EnemyAI = inimigo.get_node_or_null("EnemyAI") as EnemyAI
	if ia != null and is_instance_valid(ia.current_room):
		return ia.current_room == room
	var id: int = int(inimigo.get_meta(&"audio_room_id", 0))
	if id != 0:
		return id == room.get_instance_id()
	var ancestral: Node = inimigo.get_parent()
	while ancestral != null:
		if ancestral is Room:
			return ancestral == room
		ancestral = ancestral.get_parent()
	return true


func _exit_tree() -> void:
	if is_instance_valid(vitrola):
		vitrola.queue_free()
