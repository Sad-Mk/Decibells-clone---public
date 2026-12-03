extends Area2D

@export var speed: float = 300.0
@onready var sprite_2d: Sprite2D = $Sprite2D

var texturas = [
	preload("res://Assets/Tilles/sistema-ritmo/notas/sprites/nota-amarela.png"),
	preload("res://Assets/Tilles/sistema-ritmo/notas/sprites/nota-azul.png"),
	preload("res://Assets/Tilles/sistema-ritmo/notas/sprites/nota-ciano.png"),
	preload("res://Assets/Tilles/sistema-ritmo/notas/sprites/nota-dourada.png"),
	preload("res://Assets/Tilles/sistema-ritmo/notas/sprites/nota-vermelha.png"),
]

var _sincronizada: bool = false
var _tempo_alvo: float = 0.0
var _destino: Vector2 = Vector2.ZERO
var _direcao: Vector2 = Vector2.LEFT
var _margem_remocao: float = 0.4


func _ready() -> void:
	sprite_2d.texture = texturas.pick_random()
	sprite_2d.scale = Vector2(0.5, 0.5)


func configurar_ritmo(tempo_alvo: float, origem: Vector2, destino: Vector2, velocidade: float, margem_remocao: float) -> void:
	_sincronizada = true
	_tempo_alvo = tempo_alvo
	_destino = destino
	_direcao = (destino - origem).normalized()
	speed = maxf(1.0, velocidade)
	_margem_remocao = margem_remocao


func atualizar_tempo_musica(tempo: float, margem_remocao: float = -1.0) -> void:
	if margem_remocao >= 0.0:
		_margem_remocao = margem_remocao
	# Mantém o movimento sincronizado com a música.
	global_position = _destino + _direcao * speed * (tempo - _tempo_alvo)

	# Remove a nota somente depois de passar pela margem configurada.
	if tempo > _tempo_alvo + _margem_remocao:
		queue_free()


func _process(delta: float) -> void:
	if _sincronizada:
		# O SistemaRitmo atualiza todas as notas usando a mesma amostra do relogio.
		return
	# Compatibilidade para testar a cena Note sozinha.
	position.x -= speed * delta
	if position.x < 548.0:
		queue_free()
