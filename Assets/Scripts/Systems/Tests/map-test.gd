extends GutTest


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass

##test responsavel por verificar se o número de salas que foram criadas está correto
func test_generate_map_cria_quantidade_correta_de_salas():
	var generator = WorldGenerator3D.new()

	generator.grid_size = Vector2i(5, 5)
	generator.room_count = 10

	generator.generate_map()

	assert_eq(
		generator.map.size(),
		10,
		"O mapa deveria possuir exatamente 10 salas"
	)

##test responsavel por verficar se o mapa possui uma sala inicial
func test_generate_map_possui_sala_inicial():
	var generator = WorldGenerator3D.new()
	generator.grid_size = Vector2i(5, 5)
	generator.room_count = 10
	generator.generate_map()
	var start := Vector2i(
		generator.grid_size.x / 2,
		generator.grid_size.y / 2
	)
	assert_true(
		generator.map.has(start),
		"A sala inicial deveria existir no mapa"
	)

##verifica se houve criação de salas fora do limitado
func test_generate_map_nao_ultrapassa_grid():
	var generator = WorldGenerator3D.new()

	generator.grid_size = Vector2i(5, 5)
	generator.room_count = 10

	generator.generate_map()

	for position in generator.map.keys():

		assert_true(
			position.x >= 0,
			"Sala fora do limite esquerdo"
		)

		assert_true(
			position.y >= 0,
			"Sala fora do limite superior"
		)

		assert_true(
			position.x < generator.grid_size.x,
			"Sala fora do limite direito"
		)

		assert_true(
			position.y < generator.grid_size.y,
			"Sala fora do limite inferior"
		)
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
	
