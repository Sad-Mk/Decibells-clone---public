extends CharacterBody2D

#==================================================
# Configurações
#==================================================

@export var speed := 30.0
@export var distancia_ataque := 40.0
@export var vida_max := 100.0

#==================================================
# Estado
#==================================================

var vida : float
var morto := false
var pode_atacar := true

var player : Node2D = null
var perseguindo := false

#==================================================
# Dados
#==================================================

var dano: float = Global.save_data["enemies"]["carcere"]["dano"]
var velocidade_ataque: float = Global.save_data["enemies"]["carcere"]["velocidadeAtaque"]

#==================================================
# Nós
#==================================================

@onready var hurtbox: Area2D = $hurtbox

var dano_texto = preload(
	"res://Assets/Scenes/UI/information/retorno/DamageText.tscn"
)

#==================================================
# Ready
#==================================================
func _ready():
	vida = vida_max
	hurtbox.add_to_group("hurtbox")
	hurtbox.set_meta("owner", self)

#==================================================
# Movimento
#==================================================
func _physics_process(delta):
	if morto:
		return
	if !is_instance_valid(player):
		velocity = Vector2.ZERO
		move_and_slide()
		return
	if perseguindo:
		var distancia = global_position.distance_to(
			player.global_position
		)
		if distancia > distancia_ataque:
			var dir = (
				player.global_position - global_position
			).normalized()
			velocity = dir * speed
		else:
			velocity = Vector2.ZERO
			if pode_atacar:
				atacar()
	else:
		velocity = Vector2.ZERO
	move_and_slide()

#==================================================
# Detecção
#==================================================
func _on_detectionarea_body_entered(body):
	if body.is_in_group("Player"):
		player = body
		perseguindo = true

func _on_detectionarea_body_exited(body):
	if body == player:
		player = null
		perseguindo = false

#==================================================
# Ataque
#==================================================
func atacar():
	if morto:
		return
	if !is_instance_valid(player):
		return
	pode_atacar = false
	player.receive_damage(dano)
	await get_tree().create_timer(
		velocidade_ataque
	).timeout
	if is_inside_tree():
		pode_atacar = true

#==================================================
# Receber dano
#==================================================
func receive_damage(
	damage : float,
	attacker,
	weapon_data
 ):
	if morto:
		return
	vida -= damage
	_criar_texto_dano(damage)
	if vida <= 0:
		die()

#==================================================
# Texto dano
#==================================================
func _criar_texto_dano(dano):
	var texto = dano_texto.instantiate()
	get_parent().add_child(texto)
	texto.global_position = global_position
	texto.configurar(dano)

#==================================================
# Morte
#==================================================
func die():
	if morto:
		return
	morto = true
	queue_free()
