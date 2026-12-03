class_name EfeitosVitrola
extends Node3D
## Dois planos visuais; não criam colisões nem interferem no foco dos inimigos.

@export var cor_atracao: Color = Color(1.0, 0.78, 0.35, 0.35)
@export var cor_dano: Color = Color(0.4, 0.85, 1.0, 0.75)
@export_range(0.01, 1.0, 0.01) var espessura: float = 0.16
@export_range(0.0, 1.0, 0.01) var distorcao: float = 0.07
@export_range(0.1, 1.0, 0.05) var duracao_pulso: float = 0.85

@onready var atracao: MeshInstance3D = $Atracao
@onready var dano: MeshInstance3D = $Dano
var _material_atracao: ShaderMaterial
var _material_dano: ShaderMaterial
var _raio_dano: float = 0.0
var _tempo: float = 0.0
var _tempo_pulso: float = -1.0


func _ready() -> void:
	# Cada Vitrola conserva seus próprios raios e relógio, inclusive em testes/debug.
	_material_atracao = atracao.material_override.duplicate() as ShaderMaterial
	_material_dano = dano.material_override.duplicate() as ShaderMaterial
	atracao.material_override = _material_atracao
	dano.material_override = _material_dano
	dano.hide()


func definir_sala(sala: Node3D) -> void:
	var limites: PackedVector2Array = EspelhosSala.obter_limites(sala)
	var quantidade: int = limites.size() if limites.size() <= 64 else 0
	limites.resize(64)
	for material in [_material_atracao, _material_dano]:
		material.set_shader_parameter("limites_sala", limites)
		material.set_shader_parameter("quantidade_limites", quantidade)


func definir_raios(raio_dano: float, raio_atracao: float) -> void:
	_raio_dano = maxf(0.0, raio_dano)
	_configurar(atracao, _material_atracao, maxf(0.0, raio_atracao), cor_atracao)
	_configurar(dano, _material_dano, _raio_dano, cor_dano)
	_material_atracao.set_shader_parameter("raio", maxf(0.0, raio_atracao))


func _configurar(visual: MeshInstance3D, material: ShaderMaterial, raio: float, cor: Color) -> void:
	var alcance: float = raio + espessura
	visual.scale = Vector3(alcance, 1.0, alcance)
	material.set_shader_parameter("espessura", espessura)
	material.set_shader_parameter("distorcao", distorcao)
	material.set_shader_parameter("cor", cor)
	material.set_shader_parameter("origem", global_position)
	visual.visible = raio > 0.0 and (visual == atracao or _tempo_pulso >= 0.0)


func pulsar() -> void:
	_tempo_pulso = 0.0
	_atualizar_pulso()


func _process(delta: float) -> void:
	_tempo += delta
	_material_atracao.set_shader_parameter("tempo_onda", _tempo)
	_material_atracao.set_shader_parameter("opacidade", 0.8 + sin(_tempo * TAU) * 0.2)
	if _tempo_pulso >= 0.0:
		_tempo_pulso += delta
		_atualizar_pulso()


func _atualizar_pulso() -> void:
	var fracao: float = clampf(_tempo_pulso / maxf(0.1, duracao_pulso), 0.0, 1.0)
	_material_dano.set_shader_parameter("raio", _raio_dano * fracao)
	_material_dano.set_shader_parameter("tempo_onda", _tempo_pulso)
	_material_dano.set_shader_parameter("opacidade", 1.0 - smoothstep(0.7, 1.0, fracao))
	dano.visible = _raio_dano > 0.0 and fracao < 1.0
	if fracao >= 1.0:
		_tempo_pulso = -1.0
