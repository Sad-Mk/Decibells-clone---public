class_name EspelhosSala
extends Node
## Um controlador por Sonata, com entidades transitórias pertencentes à sala.

const CENA: PackedScene = preload("res://Assets/Scenes/Itens/EspelhoEstranho.tscn")
const LIMITES_ITENS = preload("res://Assets/Scripts/Itens/LimitesItensSala.gd")
const META: StringName = &"decibells_espelhos_sala"

var jogador: Node3D
var sala: Node3D
var espelhos: Array[CharacterBody3D] = []


static func entrar_sala(nova_sala: Node3D, player: Node3D, forcar: bool = false) -> void:
	if not is_instance_valid(player) or player.get("morto") == true:
		return
	var gerente: EspelhosSala = null
	if player.has_meta(META):
		gerente = player.get_meta(META) as EspelhosSala
	if not is_instance_valid(gerente):
		gerente = EspelhosSala.new()
		gerente.jogador = player
		player.set_meta(META, gerente)
		player.add_child(gerente)
		player.connect("ataque_espelhavel", gerente._replicar)
	if gerente.sala == nova_sala and not forcar:
		return
	gerente._limpar()
	gerente.sala = nova_sala
	var poligono: PackedVector2Array = obter_limites(nova_sala)
	if poligono.size() < 3:
		return
	var item: ItemLoja = InventarioManager.CATALOGO.obter_item(&"espelho_estranho")
	for fator in InventarioManager.obter_espelhos():
		var espelho: CharacterBody3D = CENA.instantiate()
		nova_sala.add_child(espelho)
		if espelho.configurar(player, poligono, fator, item.velocidade_espelho):
			gerente.espelhos.append(espelho)
		else:
			espelho.queue_free()


static func obter_limites(room: Node3D) -> PackedVector2Array:
	return LIMITES_ITENS.obter_limites(room)


func _replicar(instrumento: StringName, arma: Dictionary, timing: Dictionary) -> void:
	for espelho in espelhos:
		if is_instance_valid(espelho) and not espelho.is_queued_for_deletion():
			espelho.repetir_ataque(instrumento, arma, timing)


func _limpar() -> void:
	for espelho in espelhos:
		if is_instance_valid(espelho):
			espelho.queue_free()
	espelhos.clear()


func _exit_tree() -> void:
	_limpar()
