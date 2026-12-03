extends Camera3D

## Velocidade do acompanhamento (0 acompanha imediatamente; maior = menos atraso).
@export_range(0.0, 30.0, 0.5, "or_greater") var velocidade_acompanhamento: float = 12.0

@export_category("Tremores do Touro")
@export var tremores_ativos: bool = true
## Multiplicador geral dos deslocamentos. Zero desativa o efeito.
@export_range(0.0, 2.0, 0.05) var intensidade_tremores: float = 1.0
@export_range(4.0, 30.0, 0.5) var frequencia_tremores: float = 13.0

@export_group("Perfis (X intensidade, Y duração)")
## X = intensidade em unidades do mundo; Y = duração em segundos.
@export var tremor_parede_final: Vector2 = Vector2(0.48, 0.42)
@export var tremor_parede_intermediaria: Vector2 = Vector2(0.26, 0.25)
@export var tremor_golpe_player: Vector2 = Vector2(0.32, 0.24)
@export var tremor_saida_pulo: Vector2 = Vector2(0.14, 0.18)
@export var tremor_pouso: Vector2 = Vector2(0.38, 0.30)
@export var tremor_impacto_pisao: Vector2 = Vector2(0.38, 0.30)
@export var tremor_onda_pisao: Vector2 = Vector2(0.26, 0.24)
@export var tremor_rugido: Vector2 = Vector2(0.14, 1.10)
@export var tremor_grito_morte: Vector2 = Vector2(0.18, 0.90)

@export_category("Apresentação do Touro")
@export_range(10.0, 75.0, 0.5) var fov_apresentacao: float = 38.0
@export_range(5.0, 30.0, 0.5) var distancia_apresentacao: float = 14.0
@export var altura_foco_apresentacao: float = 2.0
@export_range(15.0, 75.0, 1.0) var elevacao_apresentacao: float = 36.0
@export_range(-180.0, 180.0, 1.0) var angulo_lateral_apresentacao: float = 28.0

@onready var _arena: Node3D = get_parent().get_parent() as Node3D

var _offset_arena: Vector3
var _jogador: Node3D
var _acompanhamento_iniciado: bool = false
var _foco_touro_ativo: bool = false
var _touro_em_foco: Node3D
var _peso_foco: float = 0.0
var _base_acompanhamento: Basis
var _fov_acompanhamento: float

# X: intensidade, Y: duração, Z: tempo restante, W: sustentado (gritos).
const MAX_TREMORES: int = 12
var _tremores: Array[Vector4] = []
var _fase_tremor: float = 0.0
var _offset_camera_base: Vector2 = Vector2.ZERO
var _tremor_aplicado: bool = false


func _ready() -> void:
	# Preserva o enquadramento configurado no CameraAnchor da arena.
	_offset_arena = _arena.to_local(global_position)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Atualiza depois do gerador, que seleciona a câmera da sala.
	process_priority = 10


func _process(delta: float) -> void:
	if not is_current():
		_acompanhamento_iniciado = false
		_limpar_tremores()
		return
	if get_tree().paused:
		return

	_atualizar_posicao(delta)
	_atualizar_tremores(delta)


func _atualizar_posicao(delta: float) -> void:
	if not is_instance_valid(_jogador) or not _jogador.is_inside_tree():
		_jogador = get_tree().get_first_node_in_group(&"Player3d") as Node3D
		_acompanhamento_iniciado = false

	if _jogador == null:
		return

	var posicao_local := _arena.to_local(_jogador.global_position)
	# Acompanha só o plano do chão; a altura, rotação e o FOV não mudam.
	posicao_local.y = 0.0
	var alvo := _arena.to_global(posicao_local + _offset_arena)

	if _foco_touro_ativo:
		if not is_instance_valid(_touro_em_foco):
			encerrar_foco_touro()
			return
		# Câmera próxima em três quartos, dentro da arena. O retorno é
		# interpolado para o enquadramento normal, sem alterar o anchor.
		var ponto := _touro_em_foco.global_position + Vector3.UP * altura_foco_apresentacao
		var elevacao := deg_to_rad(elevacao_apresentacao)
		var lateral := deg_to_rad(angulo_lateral_apresentacao)
		var frente := -_touro_em_foco.global_basis.z
		frente.y = 0.0
		frente = frente.normalized()
		var direcao := frente.rotated(Vector3.UP, lateral) * cos(elevacao)
		direcao += Vector3.UP * sin(elevacao)
		var posicao := ponto + direcao * distancia_apresentacao
		var base := Basis.looking_at(ponto - posicao, Vector3.UP).scaled(_base_acompanhamento.get_scale())
		var normal := Transform3D(_base_acompanhamento, alvo)
		var cinematica := Transform3D(base, posicao)
		global_transform = normal.interpolate_with(cinematica, _peso_foco)
		fov = lerpf(_fov_acompanhamento, fov_apresentacao, _peso_foco)
		_acompanhamento_iniciado = true
		return

	# No primeiro frame ativo (após o teleporte), já enquadra o jogador.
	if not _acompanhamento_iniciado or velocidade_acompanhamento <= 0.0:
		global_position = alvo
		_acompanhamento_iniciado = true
	else:
		var peso := 1.0 - exp(-velocidade_acompanhamento * delta)
		global_position = global_position.lerp(alvo, peso)


func iniciar_foco_touro(touro: Node3D) -> void:
	if not is_instance_valid(touro):
		return
	if not _foco_touro_ativo:
		_base_acompanhamento = global_basis
		_fov_acompanhamento = fov
	_touro_em_foco = touro
	_peso_foco = 1.0
	_foco_touro_ativo = true
	make_current()
	_atualizar_posicao(0.0)


func atualizar_foco_touro(peso: float) -> void:
	_peso_foco = clampf(peso, 0.0, 1.0)


func encerrar_foco_touro() -> void:
	if not _foco_touro_ativo:
		return
	_foco_touro_ativo = false
	_touro_em_foco = null
	_peso_foco = 0.0
	global_basis = _base_acompanhamento
	fov = _fov_acompanhamento
	_acompanhamento_iniciado = false
	if is_current():
		_atualizar_posicao(0.0)


func registrar_touro(touro: Node) -> void:
	if not is_instance_valid(touro):
		return
	# São eventos emitidos pelo moveset, independentes do volume ou do AudioManager.
	if (
		touro.has_signal(&"evento_audio_touro")
		and not touro.is_connected(&"evento_audio_touro", _on_evento_touro)
	):
		touro.connect(&"evento_audio_touro", _on_evento_touro)
	if (
		touro.has_signal(&"golpe_acertou_player")
		and not touro.is_connected(&"golpe_acertou_player", _on_golpe_acertou_player)
	):
		touro.connect(&"golpe_acertou_player", _on_golpe_acertou_player)


func _on_evento_touro(tipo: StringName, dados: Dictionary) -> void:
	match tipo:
		&"parede_impacto":
			_adicionar_tremor(tremor_parede_final)
		&"parede_intermediaria":
			_adicionar_tremor(tremor_parede_intermediaria)
		&"pulo_saida":
			_adicionar_tremor(tremor_saida_pulo)
		&"pouso":
			_adicionar_tremor(tremor_pouso)
		&"pisao_impacto":
			_adicionar_tremor(tremor_impacto_pisao)
		&"onda":
			# A primeira onda já coincide com o impacto do pé. As seguintes
			# tremem ao nascer, usando o relógio real das ondas do moveset.
			if int(dados.get("indice", 0)) > 1:
				_adicionar_tremor(tremor_onda_pisao)
		&"rugido":
			_adicionar_tremor(tremor_rugido, true)
		&"acao":
			if StringName(dados.get("estado", &"")) == &"morto":
				_adicionar_tremor(tremor_grito_morte, true)


func _on_golpe_acertou_player() -> void:
	# Só dispara quando o Sonata realmente recebeu dano deste Touro.
	_adicionar_tremor(tremor_golpe_player)


func _adicionar_tremor(perfil: Vector2, sustentado: bool = false) -> void:
	if not is_inside_tree() or not is_current() or get_tree().paused:
		return
	if (
		not tremores_ativos or intensidade_tremores <= 0.0
		or perfil.x <= 0.0 or perfil.y <= 0.0
	):
		return
	if _tremores.size() >= MAX_TREMORES:
		_tremores.pop_front()
	_tremores.append(Vector4(perfil.x, perfil.y, perfil.y, 1.0 if sustentado else 0.0))


func _atualizar_tremores(delta: float) -> void:
	if not tremores_ativos or intensidade_tremores <= 0.0 or _tremores.is_empty():
		_limpar_tremores()
		return
	var amplitude: float = 0.0
	var passo: float = maxf(0.0, delta)
	for indice in range(_tremores.size() - 1, -1, -1):
		var tremor: Vector4 = _tremores[indice]
		tremor.z -= passo
		if tremor.z <= 0.0:
			_tremores.remove_at(indice)
			continue
		_tremores[indice] = tremor
		var restante: float = clampf(tremor.z / tremor.y, 0.0, 1.0)
		# Impactos perdem força rapidamente; gritos mantêm a vibração e
		# suavizam a saída nos últimos 30% da duração.
		var peso: float = (
			smoothstep(0.0, 0.30, restante) if tremor.w > 0.5 else restante * restante
		)
		amplitude = maxf(amplitude, tremor.x * peso)
	if amplitude <= 0.0:
		_limpar_tremores()
		return

	# Usa apenas os offsets da Camera3D: a posição interpolada, o FOV e
	# a altura do acompanhamento continuam intactos, sem acumular desvio.
	if not _tremor_aplicado:
		_offset_camera_base = Vector2(h_offset, v_offset)
		_tremor_aplicado = true
	_fase_tremor += passo * TAU * frequencia_tremores
	var forca: float = amplitude * intensidade_tremores
	# Combina duas frequências sem usar o RNG do jogo. Efeitos simultâneos
	# usam a maior amplitude, nunca a soma de impactos.
	h_offset = _offset_camera_base.x + forca * (
		sin(_fase_tremor) * 0.65 + sin(_fase_tremor * 1.61 + 0.8) * 0.35
	)
	v_offset = _offset_camera_base.y + forca * (
		cos(_fase_tremor * 0.81 + 1.3) * 0.55 + sin(_fase_tremor * 1.26) * 0.25
	)


func _limpar_tremores() -> void:
	_tremores.clear()
	_fase_tremor = 0.0
	if _tremor_aplicado:
		h_offset = _offset_camera_base.x
		v_offset = _offset_camera_base.y
		_tremor_aplicado = false


func _exit_tree() -> void:
	_limpar_tremores()
