class_name EnemyHitFeedback
extends Node
## Feedback apenas visual: nao desloca o corpo, as hitboxes nem interrompe ataques.

const MORTE = preload("res://Assets/Scripts/Enemies/3D/enemy_death_feedback.gd")

@export var ativado: bool = true

@export_group("Piscada branca")
@export_range(0.0, 0.5, 0.01) var duracao_piscada: float = 0.10
@export_range(0.0, 1.0, 0.05) var intensidade_piscada: float = 0.90

@export_group("Tremida")
@export_range(0.0, 0.5, 0.01) var duracao_tremida: float = 0.14
@export_range(0.0, 0.3, 0.005) var forca_tremida: float = 0.055
@export_range(1.0, 40.0, 1.0) var frequencia_tremida: float = 24.0

@export_group("Impacto de morte")
@export var morte_ativada: bool = true
@export_range(0.1, 1.0, 0.01) var duracao_morte: float = 0.32
@export_range(0.0, 0.3, 0.005) var forca_tremida_morte: float = 0.11
@export_range(0.25, 3.0, 0.05) var escala_impacto_morte: float = 1.0

var _modelo: Node3D
var _material: StandardMaterial3D
var _materiais_originais: Array[Dictionary] = []
var _tempo: float = 0.0
var _deslocamento: Vector3 = Vector3.ZERO
var _duracao_flash: float = 0.10
var _intensidade_flash: float = 0.90
var _duracao_tremida_atual: float = 0.14
var _forca_tremida_atual: float = 0.055
var _morte_disparada: bool = false


static func tocar(inimigo: Node3D, modelo: Node3D) -> void:
	if not is_instance_valid(modelo) or inimigo.is_queued_for_deletion():
		return
	var efeito := _obter_efeito(inimigo)
	if not efeito._morte_disparada:
		efeito._tocar(modelo)


static func morrer(inimigo: Node3D, modelo: Node3D, manter_animacao: bool = false) -> void:
	if not is_instance_valid(modelo) or not modelo.is_visible_in_tree():
		return
	var efeito := _obter_efeito(inimigo)
	if not efeito.ativado or not efeito.morte_ativada or efeito._morte_disparada:
		return
	var destino: Node = inimigo.get_tree().current_scene
	if destino == null or destino == inimigo or inimigo.is_ancestor_of(destino):
		destino = inimigo.get_parent()
	if destino == null:
		return
	efeito._morte_disparada = true
	# Retira a piscada comum antes de capturar a pose do golpe final.
	efeito._limpar()
	var finalizacao := MORTE.new()
	finalizacao.name = "ImpactoMorte"
	destino.add_child(finalizacao)
	finalizacao.iniciar(
		modelo, inimigo.global_position, efeito.duracao_morte,
		efeito.forca_tremida_morte, efeito.escala_impacto_morte, manter_animacao
	)
	if manter_animacao:
		efeito._tocar(modelo, true)


static func _obter_efeito(inimigo: Node3D) -> EnemyHitFeedback:
	var efeito := inimigo.get_node_or_null("ImpactoVisual") as EnemyHitFeedback
	# Tambem funciona em cenas antigas que reutilizem os scripts dos inimigos.
	if efeito == null:
		efeito = EnemyHitFeedback.new()
		efeito.name = "ImpactoVisual"
		inimigo.add_child(efeito)
	return efeito


func _ready() -> void:
	# Aplica o deslocamento depois das animacoes e dos scripts comuns.
	process_priority = 100
	set_process(false)


func _tocar(modelo: Node3D, golpe_final: bool = false) -> void:
	if not ativado:
		return
	# Acertos consecutivos reiniciam o efeito sem acumular deslocamentos.
	_limpar()
	_modelo = modelo
	_tempo = 0.0
	_duracao_flash = 0.18 if golpe_final else duracao_piscada
	_intensidade_flash = 1.0 if golpe_final else intensidade_piscada
	_duracao_tremida_atual = minf(duracao_morte, 0.22) if golpe_final else duracao_tremida
	_forca_tremida_atual = forca_tremida_morte if golpe_final else forca_tremida
	if _duracao_flash > 0.0 and _intensidade_flash > 0.0:
		if _material == null:
			_material = StandardMaterial3D.new()
			_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		var malhas: Array[Node] = modelo.find_children("*", "MeshInstance3D", true, false)
		if modelo is MeshInstance3D:
			malhas.append(modelo)
		for no in malhas:
			var malha := no as MeshInstance3D
			_materiais_originais.append({"malha": malha, "overlay": malha.material_overlay})
			malha.material_overlay = _material
	if _duracao_tremida_atual > 0.0 and _forca_tremida_atual > 0.0:
		# Retira o offset antes de qualquer logica ou animacao do proximo quadro.
		# Assim, nem os chefes capturam a tremida como parte de sua posicao-base.
		get_tree().physics_frame.connect(_remover_tremida)
		get_tree().process_frame.connect(_remover_tremida)
	_atualizar_visual()
	set_process(true)


func _process(delta: float) -> void:
	_tempo += delta
	if not ativado or not is_instance_valid(_modelo):
		_limpar()
		return
	if _tempo >= maxf(_duracao_flash, _duracao_tremida_atual):
		_limpar()
		return
	_atualizar_visual()


func _atualizar_visual() -> void:
	if not _materiais_originais.is_empty():
		if _tempo < _duracao_flash:
			var alpha := _intensidade_flash * (1.0 - _tempo / _duracao_flash)
			_material.albedo_color = Color(1.0, 1.0, 1.0, alpha)
		else:
			_restaurar_materiais()
	_remover_tremida()
	if _duracao_tremida_atual <= 0.0 or _tempo >= _duracao_tremida_atual:
		return
	var forca := _forca_tremida_atual * (1.0 - _tempo / _duracao_tremida_atual)
	var fase := _tempo * frequencia_tremida * TAU
	_deslocamento = Vector3(cos(fase), 0.0, sin(fase) * 0.4) * forca
	_modelo.position += _deslocamento


func _remover_tremida() -> void:
	if _deslocamento == Vector3.ZERO:
		return
	if is_instance_valid(_modelo):
		_modelo.position -= _deslocamento
	_deslocamento = Vector3.ZERO


func _restaurar_materiais() -> void:
	for original in _materiais_originais:
		if not is_instance_valid(original["malha"]):
			continue
		var malha := original["malha"] as MeshInstance3D
		if malha.material_overlay == _material:
			malha.material_overlay = original["overlay"] as Material
	_materiais_originais.clear()


func _limpar() -> void:
	_remover_tremida()
	_restaurar_materiais()
	if is_inside_tree():
		if get_tree().physics_frame.is_connected(_remover_tremida):
			get_tree().physics_frame.disconnect(_remover_tremida)
		if get_tree().process_frame.is_connected(_remover_tremida):
			get_tree().process_frame.disconnect(_remover_tremida)
	_modelo = null
	set_process(false)


func _exit_tree() -> void:
	_limpar()
