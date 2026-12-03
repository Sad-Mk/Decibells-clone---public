extends SceneTree

const ARENA_SCENE = "res://Assets/Scenes/3D/Mapa/rooms/boss/BOSS-ROOM.tscn"
var falhas: int = 0
var verificacoes: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condicao: bool, mensagem: String) -> void:
	verificacoes += 1
	if not condicao:
		falhas += 1
		push_error(mensagem)


func _alvo(arena: Node3D, jogador: Node3D, offset: Vector3) -> Vector3:
	var posicao := arena.to_local(jogador.global_position)
	posicao.y = 0.0
	return arena.to_global(posicao + offset)


func _run() -> void:
	var mundo := Node3D.new()
	root.add_child(mundo)
	current_scene = mundo

	# Outra câmera já existe, como nas salas normais do jogo.
	var camera_fixa := Camera3D.new()
	mundo.add_child(camera_fixa)
	camera_fixa.make_current()

	# Usa o CameraAnchor da cena de verdade, sem iniciar o combate.
	var cena := load(ARENA_SCENE) as PackedScene
	if cena == null:
		push_error("Não foi possível carregar a arena.")
		quit(1)
		return
	var sala := cena.instantiate() as Node3D
	var anchor := sala.get_node("CameraAnchor") as Marker3D
	sala.remove_child(anchor)
	sala.free()
	var arena := Node3D.new()
	arena.add_child(anchor)
	mundo.add_child(arena)
	arena.global_position = Vector3(200, 4, -150)

	var camera := anchor.get_node("Camera3D") as Camera3D
	if camera.get_script() == null:
		push_error("A câmera da arena deve possuir o script de acompanhamento.")
		quit(1)
		return
	var offset := arena.to_local(camera.global_position)
	var basis_inicial := camera.global_basis
	var fov_inicial := camera.fov

	var jogador := CharacterBody3D.new()
	jogador.add_to_group(&"Player3d")
	mundo.add_child(jogador)
	jogador.global_position = Vector3(5, 1, 8)
	await process_frame
	await process_frame
	_check(not camera.is_current(), "A câmera da arena não deve roubar a câmera atual.")
	_check(camera.global_position.is_equal_approx(arena.to_global(offset)), "A câmera inativa não deve seguir o jogador.")

	# Teleporte e ativação devem posicionar a câmera no primeiro frame ativo.
	jogador.global_position = arena.to_global(Vector3(4, 1, -7))
	camera.make_current()
	await process_frame
	await process_frame
	_check(camera.global_position.is_equal_approx(_alvo(arena, jogador, offset)), "A câmera deve iniciar no jogador após o teleporte.")

	# Valida a interpolação e o eixo Y fixo.
	var anterior := camera.global_position
	jogador.global_position = arena.to_global(Vector3(-8, 3, 9))
	var alvo := _alvo(arena, jogador, offset)
	var delta := 0.05
	var esperado := anterior.lerp(alvo, 1.0 - exp(-float(camera.get("velocidade_acompanhamento")) * delta))
	camera.call("_process", delta)
	_check(camera.global_position.is_equal_approx(esperado), "O acompanhamento deve interpolar suavemente nos eixos X/Z.")
	_check(is_equal_approx(camera.global_position.y, anterior.y), "O acompanhamento não deve alterar a altura da câmera.")
	_check(camera.global_basis.is_equal_approx(basis_inicial) and is_equal_approx(camera.fov, fov_inicial), "A rotação e o FOV devem ser preservados.")

	# Testa o movimento automático no próximo frame e o modo imediato.
	camera.set("velocidade_acompanhamento", 0.0)
	jogador.global_position = arena.to_global(Vector3(2, 8, 12))
	await process_frame
	await process_frame
	_check(camera.global_position.is_equal_approx(_alvo(arena, jogador, offset)), "O acompanhamento deve atualizar automaticamente.")

	# O movimento da câmera também respeita a pausa do jogo.
	anterior = camera.global_position
	paused = true
	jogador.global_position = arena.to_global(Vector3(6, 1, 6))
	await process_frame
	await process_frame
	_check(camera.global_position.is_equal_approx(anterior), "A câmera deve ficar parada durante a pausa.")
	paused = false
	await process_frame
	await process_frame
	_check(camera.global_position.is_equal_approx(_alvo(arena, jogador, offset)), "A câmera deve voltar a acompanhar ao despausar.")

	# Ao sair da câmera, ela deixa de acompanhar; ao voltar, reposiciona.
	camera.set("velocidade_acompanhamento", 12.0)
	camera_fixa.make_current()
	anterior = camera.global_position
	jogador.global_position = arena.to_global(Vector3(-3, 1, -10))
	await process_frame
	await process_frame
	_check(camera.global_position.is_equal_approx(anterior), "A câmera deve parar de acompanhar quando deixa de ser atual.")
	camera.make_current()
	await process_frame
	await process_frame
	_check(camera.global_position.is_equal_approx(_alvo(arena, jogador, offset)), "Ao reativar, deve centralizar novamente no jogador.")

	# Recriação do player: não usa uma referência inválida e retoma o acompanhamento.
	jogador.free()
	anterior = camera.global_position
	await process_frame
	await process_frame
	_check(camera.global_position.is_equal_approx(anterior), "Sem jogador, a câmera deve manter a posição.")
	jogador = CharacterBody3D.new()
	jogador.add_to_group(&"Player3d")
	mundo.add_child(jogador)
	jogador.global_position = arena.to_global(Vector3(7, 1, 3))
	await process_frame
	await process_frame
	_check(camera.global_position.is_equal_approx(_alvo(arena, jogador, offset)), "A câmera deve recuperar o jogador recriado.")

	print("CAMERA ARENA: %d verificações, %d falhas" % [verificacoes, falhas])
	quit(1 if falhas > 0 else 0)
