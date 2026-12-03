extends Control
## instancia de objeto da tela
@onready var Bar_1: TextureProgressBar = $"TextureProgressBar-1"
@onready var Bar_2: TextureProgressBar = $"TextureProgressBar-2"
@onready var timer: Timer = $Timer

## declaração de variável
var vida = Global.save_data['player']['vida']['atual'] : set = _set_health
var vidaMax = Global.save_data['player']['vida']['max']
var bars = []

# função de inicialização
func _ready() -> void:
	bars = [Bar_1, Bar_2]
	_init_health()

func _process(_delta: float) -> void:
	vida = Global.save_data['player']['vida']['atual']

func _init_health():
	vida = vidaMax
	for bar in bars:
		bar.max_value = vidaMax
		bar.value = vida

func move_tween(node, new_health, speed):
	var tween = node.create_tween()
	tween.set_parallel(true)
	tween.tween_property(node, "value", new_health, speed)

func _set_health(new_health):
	# verifica se a nova vida é maior que a vida máxima
	new_health = clamp(new_health, 0, vidaMax)

	# verifica se recuperou vida
	if new_health == vida:
		return
	var old_value = vida
	vida = new_health
	# perdeu vida
	if new_health > old_value:
		Bar_1.value = vida
		Bar_2.value = vida
		return
	# Reinicia o tempo da barra de dano
	move_tween(Bar_2, vida, 0.2)
	timer.start(0.3)
	await timer.timeout
	move_tween(Bar_1, vida, 0.2)
	# A barra de dano acompanha lentamente
