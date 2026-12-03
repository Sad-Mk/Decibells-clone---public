extends CharacterBody2D

#========================
# Movimento
#========================
const WALK_SPEED := 120.0
const RUN_SPEED := 240.0

var speed := WALK_SPEED
#========================
# Vida
#========================
var morto := false
#========================
# Ataque
#========================
var atacando := false
#========================
# Direção
#========================
var olhando_direita := true
#========================
# Nodes
#========================

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var pivot: Node2D = $HitboxPivot
@onready var hitbox: Area2D = $HitboxPivot/player_hitbox
@onready var arma: Sprite2D = $"HitboxPivot/arma-trompete"
@onready var anim_arma: AnimatedSprite2D = $"HitboxPivot/player_hitbox/CollisionPolygon2D/anim-atk-trompete"

# Vamos pegar o HitZone automaticamente
@onready var hit_zone = get_tree().get_first_node_in_group("HitZone")

func _ready():
	add_to_group("Player")
	print(get_groups())
	
	sprite.play("parado")
	anim_arma.play("default")
	anim_arma.animation_finished.connect(_on_attack_animation_finished)

func _process(delta):
	var mouse = get_global_mouse_position()
	pivot.rotation = (mouse - global_position).angle()

func _physics_process(delta):
	_movimento()

func _movimento():
	speed = RUN_SPEED if Input.is_action_pressed("run") else WALK_SPEED
	var dir = Input.get_vector(
		"move_left",
		"move_right",
		"move_top",
		"move_down"
	)
	velocity = dir * speed
	move_and_slide()
	_animacao_movimento(dir)

func _animacao_movimento(dir:Vector2):
	if dir.x > 0:
		olhando_direita = true
		sprite.play("right_walk")
		arma.scale.x = 1
		arma.position.x = 8
		arma.visible = true

	elif dir.x < 0:
		olhando_direita = false
		sprite.play("left_walk")
		arma.scale.x = -1
		arma.position.x = -8
		arma.visible = true
	elif dir.y < 0:
		sprite.play("up_walk")
		arma.visible = false
	elif dir.y > 0:
		sprite.play("down_walk")
		arma.visible = false
	else:
		sprite.play("parado")
		arma.visible = false

func _input(event):
	if event.is_action_pressed("attack_unico"):
		atacar()

func atacar():
	if morto:
		return
	var timing = hit_zone.verificar_timing()
	if timing["resultado"] == "miss":
		return
	anim_arma.play("atk")
	var weapon = Global.save_data["weapons"][
		Global.save_data["weapons"]["ativa"]
	]
	CombatManager.attack(
		self,
		hitbox,
		weapon,
		timing
	)

func receive_damage(dano):
	if morto:
		return
	Global.save_data.player.vida.atual -= dano
	if Global.save_data.player.vida.atual <= 0:
		die()

func die():
	if morto:
		return
	morto = true
	get_tree().change_scene_to_file(
		"res://Assets/Scenes/UI/Interface/Tela-inicial/initial_screen.tscn"
	)

func lose_breath(valor):
	Global.save_data["player"]["municao"]["atual"] = clamp(
			Global.save_data["player"]["municao"]["atual"] - valor,
			0,
			Global.save_data["player"]["municao"]["max"]
		)

func gain_breath(valor):
	Global.save_data["player"]["municao"]["atual"] = clamp(
		Global.save_data["player"]["municao"]["atual"] + valor,
		0,
		Global.save_data["player"]["municao"]["max"]
	)

func _on_attack_animation_finished():
	if anim_arma.animation == "atk":
		anim_arma.play("default")
