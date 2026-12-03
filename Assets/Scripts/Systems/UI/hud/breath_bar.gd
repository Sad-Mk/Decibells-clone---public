extends Control

@onready var barF_1: TextureProgressBar = $"barra-folego-1"
@onready var barF_2: TextureProgressBar = $"barra-folego-2"
@onready var timer: Timer = $Timer

var Folego = Global.save_data['player']['municao']['atual'] : set = _set_breath
var FolegoMax = Global.save_data['player']['municao']['max']
var bars = []

func _ready() -> void:
	bars = [barF_1, barF_2]
	_init_breath()

func _process(delta: float) -> void:
	Folego = Global.save_data['player']['municao']['atual']

func _init_breath():
	Folego = FolegoMax
	for bar in bars:
		bar.max_value = FolegoMax
		bar.value = Folego

func move_tween(node, new_Folego, speed):
	var tween = node.create_tween()
	tween.set_parallel(true)
	tween.tween_property(node, "value", new_Folego, speed)

func _set_breath(new_Folego):
	# limita o valor
	new_Folego = clamp(new_Folego, 0, FolegoMax)
	# se não mudou, não faz nada
	if new_Folego == Folego:
		return
	var old_value = Folego
	Folego = new_Folego
	# CURA (atualiza direto)
	if new_Folego > old_value:
		barF_1.value = Folego
		barF_2.value = Folego
		return
	# DANO (anima transição)
	move_tween(barF_2, Folego, 0.2)
	timer.start(0.3)
	await timer.timeout
	move_tween(barF_1, Folego, 0.2)
