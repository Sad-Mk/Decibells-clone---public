extends CharacterBody3D

const IMPACTO_VISUAL = preload("res://Assets/Scripts/Enemies/3D/enemy_hit_feedback.gd")

signal entrou_idle
signal disparo_efetuado
signal morreu

var _audio_em_idle: bool = false
var _esquadrao: EsquadraoMosqueteiro = null
var _fase_sincronizada: int = -1
var _salva_sincronizada: int = -1
const META_ESQUADRAO: StringName = &"_mosqueteiro_esquadrao"

# A IA compartilhada cuida de andar e perseguir. Este script controla o tiro.
enum Estado { VAGANDO, AJOELHANDO, MIRANDO, ATIRANDO, LEVANTANDO, REPOSICIONANDO }

@export_category("Atributos")
@export var vida_max: float = 40.0
@export var dano: float = 12.0
@export var speed: float = 2.5

@export_category("Deteccao e alcance")
@export_range(1.0, 50.0, 0.5) var alcance_deteccao: float = 12.0
@export_range(1.0, 50.0, 0.5) var alcance_tiro: float = 12.0
@export_range(0.0, 3.0, 0.05) var altura_alvo: float = 0.9
@export_flags_3d_physics var mascara_disparo: int = 4294967295

@export_category("Area de acerto do jogador")
# Altura minima a partir da base do collider, mantendo sua largura e profundidade.
# Apenas para os tiros: nao altera a colisao de movimento do jogador.
@export_range(0.0, 3.0, 0.05) var altura_acerto_player: float = 1.4

@export_category("Mira e disparo")
@export_range(0.1, 10.0, 0.1) var duracao_mira: float = 5.0
@export_range(0.0, 5.0, 0.01) var inicio_disparo: float = 0.50
@export_range(0.0, 5.0, 0.01) var fim_disparo: float = 0.60

@export_category("Saida da arma")
# O eixo +Z (azul positivo) do OrigemTiro aponta para fora do cano.
@export var eixo_local_disparo: Vector3 = Vector3.BACK

@export_category("Visual")
@export var cor_linha: Color = Color(0.05, 0.95, 1.0, 1.0)
@export_range(0.0, 1.0, 0.05) var opacidade_linha: float = 0.35
@export_range(0.005, 0.20, 0.005) var largura_linha: float = 0.02
@export_range(0.01, 0.5, 0.01) var duracao_rastro_tiro: float = 0.10
@export var velocidade_rotacao: float = 360.0
@export_range(-180.0, 180.0, 1.0) var ajuste_rotacao_modelo_graus: float = 0.0

@export_category("Timer do disparo")
@export var mostrar_timer_disparo: bool = true
@export var deslocamento_timer: Vector3 = Vector3(0.0, 2.1, 0.0)
@export_range(16, 96, 1) var tamanho_fonte_timer: int = 40
@export_range(0.001, 0.03, 0.001) var escala_timer: float = 0.004
@export var cor_timer: Color = Color(1.0, 0.95, 0.75, 1.0)
@export var cor_timer_urgente: Color = Color(1.0, 0.25, 0.15, 1.0)

@export_category("Fumaca do mosquete")
@export var habilitar_fumaca: bool = true
@export var textura_fumaca: Texture2D
@export_range(1, 32, 1) var quantidade_fumaca: int = 8
@export_range(0.1, 5.0, 0.1) var duracao_fumaca: float = 1.5
@export_range(0.001, 0.03, 0.001) var pixel_size_fumaca: float = 0.004
@export_range(0.1, 3.0, 0.05) var altura_subida_fumaca: float = 0.8
@export_range(0.0, 1.0, 0.01) var dispersao_fumaca: float = 0.25
@export var cor_fumaca: Color = Color(0.75, 0.76, 0.78, 0.55)

@export_category("Clarao do disparo")
@export var habilitar_clarao: bool = true
@export var textura_disparo: Texture2D
@export var animacao_disparo: SpriteFrames
@export var nome_animacao_disparo: StringName = &"default"
@export_range(0.02, 0.3, 0.01) var duracao_clarao: float = 0.08
@export_range(0.001, 0.03, 0.001) var pixel_size_clarao: float = 0.005
@export var cor_clarao: Color = Color(1.0, 0.85, 0.45, 1.0)
@export var manter_rastro_tiro: bool = false

@export_category("Diagnostico do disparo")
@export var diagnosticar_disparo: bool = true

var vida: float
var morto: bool = false
# Interface usada pelo EnemyAI. Ele nunca decide disparar por conta propria.
var pode_atacar: bool = false
var atacando: bool = false
var estado: Estado = Estado.VAGANDO
var player: CharacterBody3D = null
var _colisao_player: CollisionShape3D = null
var _limites_forma_player: AABB = AABB()
var _limites_player_validos: bool = false

var _configurado: bool = false
var _tempo_mira: float = 0.0
var _disparo_realizado: bool = false
var _animacao_finalizada: bool = false
var _tempo_rastro: float = 0.0
var _ultima_posicao_alvo: Vector3 = Vector3.ZERO
var _direcao_tiro: Vector3 = Vector3.FORWARD
var _anim_idle: StringName = &""
var _anim_walking: StringName = &""
var _anim_kneeling: StringName = &""
var _anim_shooting: StringName = &""
var _anim_standing_up: StringName = &""
var _linha_mira: MeshInstance3D
var _rastro_tiro: MeshInstance3D
var _timer_disparo: Label3D
var _vinculo_arma: BoneAttachment3D = null
var _textura_fumaca_em_uso: Texture2D
var _textura_disparo_em_uso: Texture2D
var _frames_disparo_em_uso: SpriteFrames = null
var _velocidade_animacao_clarao: float = 1.0

const DANO_TEXTO: PackedScene = preload(
	"res://Assets/Scenes/UI/information/retorno/DamageText.tscn"
)

@onready var model: Node3D = $mosqueteiro
@onready var hurtbox: Area3D = $Hurtbox
@onready var hitbox: Area3D = $Hitbox
@onready var detection_area: Area3D = $DetectionArea
# A busca continua funcionando se o pivo for movido para a arma ou seu osso.
@onready var pivo_mira: Node3D = find_child("PivoMira", true, false) as Node3D
@onready var origem_tiro: Marker3D = find_child("OrigemTiro", true, false) as Marker3D
@onready var ai: EnemyAI = $EnemyAI
@onready var animation_player: AnimationPlayer = (
	find_child("AnimationPlayer", true, false) as AnimationPlayer
)


func _enter_tree() -> void:
	add_to_group(&"audio_mosqueteiro")


func _ready() -> void:
	vida = vida_max
	ai.set_physics_process(false)
	ai.attack_pattern = EnemyAI.AttackPattern.CHASE_ATTACK
	ai.attack_distance = 0.75
	ai.retreat_after_attack = false

	hurtbox.add_to_group("hurtbox")
	hurtbox.set_meta("owner", self)
	hitbox.set_meta("owner", self)
	# A caixa de corpo a corpo nao causa dano: o disparo usa um raio.
	hitbox.collision_layer = 0
	hitbox.collision_mask = 0
	hitbox.monitoring = false
	hitbox.monitorable = false
	_configurar_detection_area()
	detection_area.body_entered.connect(_on_detection_area_body_entered)

	if pivo_mira == null or origem_tiro == null:
		push_error("Mosqueteiro: PivoMira e OrigemTiro precisam existir na cena.")
		return
	_configurar_pivo_arma()

	if animation_player == null:
		push_error("Mosqueteiro: AnimationPlayer nao encontrado no modelo.")
		return

	_anim_idle = _encontrar_animacao("idle")
	_anim_walking = _encontrar_animacao("walking")
	_anim_kneeling = _encontrar_animacao("Kneeling")
	_anim_shooting = _encontrar_animacao("Shooting")
	_anim_standing_up = _encontrar_animacao("StandingUp")
	if (
		_anim_idle == &"" or _anim_walking == &"" or _anim_kneeling == &""
		or _anim_shooting == &"" or _anim_standing_up == &""
	):
		push_error(
			"Mosqueteiro: faltam animacoes. Disponiveis: "
			+ str(animation_player.get_animation_list())
		)
		return
	if fim_disparo <= inicio_disparo:
		push_error("Mosqueteiro: Fim Disparo deve ser maior que Inicio Disparo.")
		return
	if animation_player.get_animation(_anim_shooting).length < fim_disparo:
		push_error("Mosqueteiro: Shooting termina antes de Fim Disparo.")
		return
	if (
		animation_player.get_animation(_anim_kneeling).length <= 0.0
		or animation_player.get_animation(_anim_standing_up).length <= 0.0
	):
		push_error("Mosqueteiro: Kneeling e StandingUp precisam ter duracao positiva.")
		return

	for nome in [_anim_kneeling, _anim_shooting, _anim_standing_up]:
		animation_player.get_animation(nome).loop_mode = Animation.LOOP_NONE
	for nome in [_anim_idle, _anim_walking]:
		animation_player.get_animation(nome).loop_mode = Animation.LOOP_LINEAR
	# Avanca junto da fisica para sincronizar animacao, mira e dano.
	animation_player.speed_scale = 1.0
	animation_player.callback_mode_process = (
		AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	)
	animation_player.animation_finished.connect(_on_animation_finished)
	var cor_aviso: Color = cor_linha
	cor_aviso.a *= opacidade_linha
	_linha_mira = _criar_traco("LinhaMira", cor_aviso, false)
	_rastro_tiro = _criar_traco("RastroTiro", Color(1.0, 0.85, 0.2, 1.0))
	_criar_timer_disparo()
	_preparar_efeitos_disparo()
	_configurado = true
	_voltar_a_vagar()


func _configurar_pivo_arma() -> void:
	# Compatibilidade com a cena anterior: acompanha o modelo por heranca.
	# Se ja estiver na arma ou num BoneAttachment3D, conserva essa ligacao.
	if pivo_mira.get_parent() == self:
		pivo_mira.reparent(model, true)
	var ancestral: Node = origem_tiro.get_parent()
	while ancestral != null and ancestral != self:
		if ancestral is BoneAttachment3D:
			_vinculo_arma = ancestral as BoneAttachment3D
			break
		ancestral = ancestral.get_parent()
	_sincronizar_origem_tiro()


func _sincronizar_origem_tiro() -> void:
	# Atualiza o anexo depois de avancar a animacao, antes de consultar o raio.
	if is_instance_valid(_vinculo_arma) and _vinculo_arma.bone_idx >= 0:
		_vinculo_arma.on_skeleton_update()
	origem_tiro.force_update_transform()
	var eixo: Vector3 = eixo_local_disparo
	if eixo.is_zero_approx():
		eixo = Vector3.BACK
	# Cada mosqueteiro usa a direcao do proprio cano, inclusive no esquadrao.
	_direcao_tiro = (origem_tiro.global_basis * eixo.normalized()).normalized()


func _configurar_detection_area() -> void:
	# O tamanho vem da forma, sem escala no Area3D.
	detection_area.scale = Vector3.ONE
	detection_area.collision_layer = 0
	detection_area.collision_mask = mascara_disparo
	detection_area.monitoring = true
	var colisao: CollisionShape3D = $DetectionArea/CollisionShape3D
	var forma := CylinderShape3D.new()
	forma.radius = alcance_deteccao
	forma.height = 4.0
	colisao.shape = forma
	colisao.position = Vector3(0.0, 1.0, 0.0)


func _encontrar_animacao(nome: String) -> StringName:
	# Aceita tanto "Shooting" como "biblioteca/Shooting".
	for chave in animation_player.get_animation_list():
		if String(chave).get_file().to_lower() == nome.to_lower():
			return StringName(chave)
	return &""


func _physics_process(delta: float) -> void:
	if not _disponivel_para_esquadrao():
		return
	_tempo_rastro = maxf(0.0, _tempo_rastro - delta)
	if _tempo_rastro <= 0.0:
		_rastro_tiro.visible = false
	if not is_instance_valid(player):
		_procurar_player_na_area()
	_entrar_no_esquadrao_existente()
	if _esquadrao == null and atacando:
		_iniciar_reposicionamento()
	if _esquadrao != null:
		_esquadrao.atualizar(delta)
	# Uma salva pode matar o jogador e remover a cena inteira.
	if not _disponivel_para_esquadrao():
		return
	_sincronizar_origem_tiro()
	if not _esquadrao_ativo():
		if estado == Estado.VAGANDO or estado == Estado.REPOSICIONANDO:
			if _pode_iniciar_mira():
				_iniciar_ataque_coordenado()
			elif is_instance_valid(player) and estado == Estado.VAGANDO:
				_iniciar_reposicionamento()
			elif not is_instance_valid(player) and estado == Estado.REPOSICIONANDO:
				_voltar_a_vagar()
		if not _esquadrao_ativo():
			_atualizar_visual_movimento(delta)
			if animation_player.is_playing():
				animation_player.advance(delta)
	if not _disponivel_para_esquadrao():
		return
	if not is_on_floor():
		velocity += get_gravity() * delta
	else:
		velocity.y = -0.1
	BocalOuro.mover(self)
	_atualizar_linha_mira()
	_atualizar_timer_disparo()
	_atualizar_audio_idle()


func _atualizar_audio_idle() -> void:
	var esta_em_idle: bool = (
		not morto and not atacando and _configurado
		and is_instance_valid(animation_player) and _anim_idle != &""
		and animation_player.current_animation == _anim_idle
	)
	if esta_em_idle == _audio_em_idle:
		return
	_audio_em_idle = esta_em_idle
	if esta_em_idle:
		entrou_idle.emit()


func get_audio_warning_snapshot() -> Dictionary:
	if morto or not _configurado or _disparo_realizado:
		return {}
	if _esquadrao_ativo():
		return _esquadrao.get_aviso()
	return {}


func _eh_player(body: Node3D) -> bool:
	return (
		body is CharacterBody3D
		and (body.is_in_group("Player3d") or body.is_in_group("Player"))
	)


func _on_detection_area_body_entered(body: Node3D) -> void:
	if _eh_player(body):
		_definir_player(body as CharacterBody3D)
	# Nao limpamos o alvo ao sair da area: ele deve terminar o ataque.


func _procurar_player_na_area() -> void:
	for body in detection_area.get_overlapping_bodies():
		if _eh_player(body):
			_definir_player(body as CharacterBody3D)
			return


func _definir_player(novo_player: CharacterBody3D) -> void:
	var saindo_vitrola: bool = VitrolaSala.eh_vitrola(player) and player != novo_player
	if saindo_vitrola:
		_sair_do_esquadrao()
		_voltar_a_vagar()
	player = novo_player
	if saindo_vitrola:
		ai.set_target(novo_player)
	_colisao_player = null
	_limites_player_validos = false
	for filho in player.get_children():
		if filho is CollisionShape3D and not filho.disabled and filho.shape != null:
			_colisao_player = filho as CollisionShape3D
			var malha: ArrayMesh = _colisao_player.shape.get_debug_mesh()
			if malha != null:
				_limites_forma_player = malha.get_aabb()
				_limites_player_validos = _limites_forma_player.has_volume()
			return


func _limites_acerto_player() -> AABB:
	if (
		not is_instance_valid(player) or not is_instance_valid(_colisao_player)
		or _colisao_player.disabled or not _limites_player_validos
	):
		return AABB()
	# A transformacao atual conserva o alinhamento com o collider do jogador.
	var limites: AABB = _colisao_player.transform * _limites_forma_player
	limites.size.y = maxf(limites.size.y, altura_acerto_player)
	return limites


func _intersectar_area_acerto_player(origem: Vector3, destino: Vector3) -> Dictionary:
	var limites: AABB = _limites_acerto_player()
	if not limites.has_volume():
		return {}
	if (mascara_disparo & player.collision_layer) == 0 and not VitrolaSala.eh_vitrola(player):
		return {}
	# Testa a mesma reta da arma no espaco local do jogador, sem corrigir a mira.
	var inverso: Transform3D = player.global_transform.affine_inverse()
	var impacto: Variant = limites.intersects_segment(inverso * origem, inverso * destino)
	if not impacto is Vector3:
		return {}
	var ponto_local: Vector3 = impacto
	return {
		"position": player.to_global(ponto_local),
		"collider": player,
		"area_acerto_tiro": true,
	}


func _posicao_alvo() -> Vector3:
	if is_instance_valid(player):
		# Mira no corpo real do jogador, mesmo quando o sprite tem outra altura.
		if is_instance_valid(_colisao_player) and not _colisao_player.disabled:
			return _colisao_player.global_position
		return player.global_position + Vector3.UP * altura_alvo
	return _ultima_posicao_alvo


func _alvo_no_alcance() -> bool:
	return (
		is_instance_valid(player)
		and origem_tiro.global_position.distance_to(_posicao_alvo()) <= alcance_tiro
	)


func _pode_iniciar_mira() -> bool:
	if not _alvo_no_alcance():
		return false
	# Detectar pela area nao permite preparar um tiro atraves de uma parede.
	var resultado := _consultar_raio(origem_tiro.global_position, _posicao_alvo())
	return resultado.is_empty() or resultado.get("collider") == player


func _atualizar_mira(delta: float) -> void:
	_ultima_posicao_alvo = _posicao_alvo()
	# O alvo e comum, mas a direcao depende da posicao de cada mosqueteiro.
	var direcao := _ultima_posicao_alvo - global_position
	direcao.y = 0.0
	if direcao.length_squared() > 0.0001:
		var angulo := atan2(direcao.x, direcao.z)
		model.global_rotation.y = rotate_toward(
			model.global_rotation.y,
			angulo + deg_to_rad(ajuste_rotacao_modelo_graus),
			deg_to_rad(velocidade_rotacao) * maxf(0.0, delta)
		)
		hitbox.global_rotation.y = model.global_rotation.y - deg_to_rad(ajuste_rotacao_modelo_graus)
	# A arma acompanha o modelo. Seu marcador define a trajetoria real.


func _iniciar_mira(ja_ajoelhado: bool) -> void:
	atacando = true
	ai.set_physics_process(false)
	_parar_movimento()
	_tempo_mira = 0.0
	_disparo_realizado = false
	if ja_ajoelhado:
		estado = Estado.MIRANDO
		_animacao_finalizada = false
		# Aplica a pose final uma unica vez. Ao terminar Kneeling, nao a reinicia.
		if animation_player.assigned_animation != _anim_kneeling:
			animation_player.stop(true)
			animation_player.play(_anim_kneeling, 0.0, 1.0)
		var duracao: float = animation_player.get_animation(_anim_kneeling).length
		# Atualiza so a pose, sem disparar eventos das trilhas ao buscar o quadro.
		animation_player.seek(duracao, true, true)
		animation_player.pause()
	else:
		# Primeiro ajoelha na velocidade original. So depois comeca a contagem.
		estado = Estado.AJOELHANDO
		_tocar_animacao(_anim_kneeling, 1.0, true)


func _iniciar_disparo() -> void:
	estado = Estado.ATIRANDO
	_disparo_realizado = false
	_tocar_animacao(_anim_shooting, 1.0, true)


func _processar_disparo() -> void:
	# O esquadrao chama todos no mesmo quadro, na janela do lider.
	if _disparo_realizado or not _disponivel_para_esquadrao():
		return
	_disparo_realizado = true
	disparo_efetuado.emit()
	if not _disponivel_para_esquadrao():
		return
	_disparar_hitscan()


func _disparar_hitscan() -> void:
	_sincronizar_origem_tiro()
	var origem: Vector3 = origem_tiro.global_position
	var destino: Vector3 = origem + _direcao_tiro * alcance_tiro
	var resultado := _consultar_raio(origem, destino)
	if diagnosticar_disparo:
		_registrar_colisao_disparo(origem, destino, resultado)
	if not resultado.is_empty():
		var corpo := resultado.get("collider") as Node3D
		if is_instance_valid(corpo) and (_eh_player(corpo) or (corpo == player and VitrolaSala.eh_vitrola(corpo))):
			if corpo.has_method("receive_damage"):
				# O primeiro tiro que acerta reserva o dano antes de chamar o player.
				var aplicar_dano: bool = VitrolaSala.eh_vitrola(corpo) or not _esquadrao_ativo() or _esquadrao.registrar_acerto()
				if aplicar_dano:
					if diagnosticar_disparo:
						print(
							"[MOSQUETEIRO] ANTES DO DANO | dano=", dano,
							" | invulneravel=", corpo.get("invulneravel"),
							" | morto=", corpo.get("morto"),
							" | vida=", _ler_vida_player_diagnostico()
						)
					VitrolaSala.aplicar_golpe(corpo as CharacterBody3D, self, dano)
					# A morte do jogador pode remover toda esta cena imediatamente.
					# Nao continue consultando a fisica ou criando efeitos nesse caso.
					if not is_inside_tree() or is_queued_for_deletion():
						return
					if diagnosticar_disparo:
						print("[MOSQUETEIRO] DEPOIS DO DANO | vida=", _ler_vida_player_diagnostico())
				elif diagnosticar_disparo:
					print("[MOSQUETEIRO] ACERTO SEM DANO EXTRA | salva ja causou dano ao jogador.")
			elif diagnosticar_disparo:
				print("[MOSQUETEIRO] Jogador atingido, mas sem metodo receive_damage.")
	if manter_rastro_tiro:
		# O rastro continua alem do jogador, usando a mesma reta do disparo.
		var material_rastro := _rastro_tiro.material_override as StandardMaterial3D
		material_rastro.albedo_color = Color(1.0, 0.85, 0.2, 1.0)
		material_rastro.emission = material_rastro.albedo_color
		var bloqueio_cenario := _consultar_raio(origem, destino, true)
		if not bloqueio_cenario.is_empty():
			destino = bloqueio_cenario["position"]
		_posicionar_traco(_rastro_tiro, origem, destino, largura_linha * 1.5)
		_tempo_rastro = duracao_rastro_tiro
	else:
		_rastro_tiro.visible = false
		_tempo_rastro = 0.0
	if habilitar_clarao:
		_emitir_clarao()
	if habilitar_fumaca:
		_emitir_fumaca(origem, _direcao_tiro)
	_linha_mira.visible = false
	if diagnosticar_disparo:
		_mostrar_raio_diagnostico(origem, destino, resultado)


func _registrar_colisao_disparo(
	origem: Vector3, destino: Vector3, resultado: Dictionary
) -> void:
	print(
		"[MOSQUETEIRO] TIRO | origem=", origem,
		" | direcao=", _direcao_tiro,
		" | alcance=", alcance_tiro,
		" | tempo Shooting=", animation_player.current_animation_position
	)
	var limites: AABB = _limites_acerto_player()
	if limites.has_volume():
		var limites_mundo: AABB = player.global_transform * limites
		print(
			"[MOSQUETEIRO] AREA DO JOGADOR | posicao=", player.global_position,
			" | minimo=", limites_mundo.position,
			" | maximo=", limites_mundo.end
		)
	if resultado.is_empty():
		print("[MOSQUETEIRO] SEM COLISAO | fim=", destino)
		return
	var corpo := resultado.get("collider") as Node3D
	if not is_instance_valid(corpo):
		print("[MOSQUETEIRO] Colisao sem um Node3D valido: ", resultado)
		return
	var ponto: Vector3 = resultado["position"]
	var tipo: String = "JOGADOR ATINGIDO" if _eh_player(corpo) else "OUTRO CORPO ATINGIDO"
	print(
		"[MOSQUETEIRO] ", tipo,
		" | corpo=", corpo.get_path(),
		" | ponto=", ponto,
		" | distancia=", origem.distance_to(ponto),
		" | area de tiro=", resultado.get("area_acerto_tiro", false)
	)


func _ler_vida_player_diagnostico() -> Variant:
	var dados: Variant = Global.get("save_data")
	if not dados is Dictionary:
		return null
	var dados_player: Variant = dados.get("player")
	if not dados_player is Dictionary:
		return null
	var dados_vida: Variant = dados_player.get("vida")
	if not dados_vida is Dictionary:
		return null
	return dados_vida.get("atual")


func _mostrar_raio_diagnostico(
	origem: Vector3, destino: Vector3, resultado: Dictionary
) -> void:
	var cor: Color = Color(1.0, 0.15, 0.15, 1.0)
	if not resultado.is_empty():
		destino = resultado["position"]
		var corpo := resultado.get("collider") as Node3D
		if is_instance_valid(corpo) and _eh_player(corpo):
			cor = Color(0.15, 1.0, 0.15, 1.0)
		else:
			cor = Color(1.0, 0.65, 0.1, 1.0)
	var material := _rastro_tiro.material_override as StandardMaterial3D
	material.albedo_color = cor
	material.emission = cor
	_posicionar_traco(_rastro_tiro, origem, destino, maxf(largura_linha, 0.025))
	_tempo_rastro = 0.40


func _preparar_efeitos_disparo() -> void:
	# Textura suave de teste: os sprites podem ser usados sem arquivos extras.
	var suave := _criar_textura_suave()
	_textura_fumaca_em_uso = textura_fumaca if textura_fumaca != null else suave
	_textura_disparo_em_uso = textura_disparo if textura_disparo != null else suave
	if animacao_disparo == null:
		return
	if not animacao_disparo.has_animation(nome_animacao_disparo):
		return
	var quantidade: int = animacao_disparo.get_frame_count(nome_animacao_disparo)
	var fps: float = animacao_disparo.get_animation_speed(nome_animacao_disparo)
	if quantidade <= 0 or fps <= 0.0:
		return
	# A copia permite desativar o loop sem modificar o SpriteFrames original.
	_frames_disparo_em_uso = animacao_disparo.duplicate() as SpriteFrames
	if _frames_disparo_em_uso.has_method("set_animation_loop_mode"):
		_frames_disparo_em_uso.call("set_animation_loop_mode", nome_animacao_disparo, 0)
	else:
		_frames_disparo_em_uso.call("set_animation_loop", nome_animacao_disparo, false)
	var duracao_original: float = 0.0
	for indice in range(quantidade):
		duracao_original += animacao_disparo.get_frame_duration(nome_animacao_disparo, indice)
	duracao_original /= fps
	_velocidade_animacao_clarao = duracao_original / maxf(duracao_clarao, 0.02)


func _criar_textura_suave() -> Texture2D:
	var gradiente := Gradient.new()
	gradiente.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	gradiente.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	gradiente.add_point(0.25, Color(1.0, 1.0, 1.0, 0.85))
	var textura := GradientTexture2D.new()
	textura.gradient = gradiente
	textura.width = 128
	textura.height = 128
	textura.fill = GradientTexture2D.FILL_RADIAL
	textura.fill_from = Vector2(0.5, 0.5)
	textura.fill_to = Vector2(0.5, 1.0)
	return textura


func _configurar_sprite_efeito(sprite: SpriteBase3D, tamanho_pixel: float) -> void:
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.pixel_size = tamanho_pixel
	sprite.shaded = false
	sprite.transparent = true
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _emitir_fumaca(origem: Vector3, direcao: Vector3) -> void:
	# Nasce no mundo: depois de emitida, nao acompanha mais a arma ou o inimigo.
	# Continua existindo pelo tempo de vida mesmo se o mosqueteiro morrer.
	var nuvem := Node3D.new()
	nuvem.name = "FumacaMosqueteiro"
	get_parent().add_child(nuvem)
	nuvem.global_transform = Transform3D(Basis.IDENTITY, origem)
	var duracao: float = maxf(duracao_fumaca, 0.1)
	var avanco_horizontal := Vector3(direcao.x, 0.0, direcao.z)
	var tween := nuvem.create_tween().set_parallel(true)
	for indice in range(quantidade_fumaca):
		var sprite := Sprite3D.new()
		sprite.name = "Fumaca" + str(indice)
		sprite.texture = _textura_fumaca_em_uso
		_configurar_sprite_efeito(sprite, pixel_size_fumaca)
		sprite.modulate = cor_fumaca
		sprite.modulate.a *= randf_range(0.6, 1.0)
		sprite.flip_h = randf() < 0.5
		nuvem.add_child(sprite)
		sprite.position = Vector3(
			randf_range(-0.025, 0.025),
			randf_range(0.0, 0.04),
			randf_range(-0.025, 0.025)
		)
		var escala_inicial: float = randf_range(0.35, 0.65)
		sprite.scale = Vector3.ONE * escala_inicial
		var destino: Vector3 = (
			sprite.position
			+ Vector3.UP * altura_subida_fumaca * randf_range(0.7, 1.15)
			+ avanco_horizontal * randf_range(0.08, 0.25)
			+ Vector3(
				randf_range(-dispersao_fumaca, dispersao_fumaca),
				0.0,
				randf_range(-dispersao_fumaca, dispersao_fumaca)
			)
		)
		tween.tween_property(sprite, "position", destino, duracao).set_trans(
			Tween.TRANS_SINE
		).set_ease(Tween.EASE_OUT)
		tween.tween_property(sprite, "scale", sprite.scale * randf_range(1.8, 2.8), duracao)
		tween.tween_property(sprite, "modulate:a", 0.0, duracao).set_trans(
			Tween.TRANS_SINE
		).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(nuvem.queue_free)


func _emitir_clarao() -> void:
	# O clarao acompanha a ponta do cano durante sua animacao curtissima.
	var efeito := Node3D.new()
	efeito.name = "ClaraoMosqueteiro"
	origem_tiro.add_child(efeito)
	# Mantem o tamanho do efeito mesmo com a escala herdada do esqueleto.
	efeito.set_disable_scale(true)
	var sprite: SpriteBase3D
	var animado: AnimatedSprite3D = null
	if _frames_disparo_em_uso != null:
		animado = AnimatedSprite3D.new()
		animado.sprite_frames = _frames_disparo_em_uso
		animado.animation = nome_animacao_disparo
		animado.speed_scale = _velocidade_animacao_clarao
		sprite = animado
	else:
		var estatico := Sprite3D.new()
		estatico.texture = _textura_disparo_em_uso
		sprite = estatico
	_configurar_sprite_efeito(sprite, pixel_size_clarao)
	sprite.modulate = cor_clarao
	sprite.scale = Vector3.ONE * 0.65
	efeito.add_child(sprite)
	if animado != null:
		animado.play(nome_animacao_disparo)
	var duracao: float = maxf(duracao_clarao, 0.02)
	var tween := efeito.create_tween().set_parallel(true)
	tween.tween_property(sprite, "scale", Vector3.ONE * 1.25, duracao).set_trans(
		Tween.TRANS_QUAD
	).set_ease(Tween.EASE_OUT)
	tween.tween_property(sprite, "modulate:a", 0.0, duracao).set_trans(
		Tween.TRANS_QUAD
	).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(efeito.queue_free)


func _consultar_raio(
	origem: Vector3, destino: Vector3, ignorar_player: bool = false
) -> Dictionary:
	# Um no removido da arvore ja nao possui um World3D para consultar.
	if not is_inside_tree() or is_queued_for_deletion():
		return {}
	var mundo: World3D = get_world_3d()
	if mundo == null:
		return {}
	var espaco: PhysicsDirectSpaceState3D = mundo.direct_space_state
	if espaco == null:
		return {}

	var ignorados: Array[RID] = [get_rid()]
	if ignorar_player and is_instance_valid(player):
		ignorados.append(player.get_rid())
	var consulta := PhysicsRayQueryParameters3D.create(
		origem, destino, mascara_disparo, ignorados
	)
	# DetectionAreas e outras Areas nao bloqueiam o tiro.
	consulta.collide_with_areas = false
	consulta.collide_with_bodies = true
	consulta.hit_from_inside = true
	var resultado: Dictionary = espaco.intersect_ray(consulta)
	# O aviso continua atravessando o jogador ate o limite ou o cenario.
	if ignorar_player:
		return resultado
	var acerto_player: Dictionary = _intersectar_area_acerto_player(origem, destino)
	if acerto_player.is_empty():
		return resultado
	# Uma parede, porta ou outro corpo mais proximo continua bloqueando o tiro.
	if resultado.is_empty():
		return acerto_player
	var ponto_player: Vector3 = acerto_player["position"]
	var ponto_corpo: Vector3 = resultado["position"]
	if origem.distance_squared_to(ponto_player) < origem.distance_squared_to(ponto_corpo):
		return acerto_player
	return resultado


func _iniciar_levantada() -> void:
	estado = Estado.LEVANTANDO
	atacando = true
	_parar_movimento()
	_linha_mira.visible = false
	_tocar_animacao(_anim_standing_up, 1.0, true)


func _iniciar_reposicionamento() -> void:
	if not is_instance_valid(player):
		_voltar_a_vagar()
		return
	estado = Estado.REPOSICIONANDO
	atacando = false
	_linha_mira.visible = false
	ai.set_target(player)
	ai.set_physics_process(true)
	_tocar_animacao(_anim_walking)


func _voltar_a_vagar() -> void:
	estado = Estado.VAGANDO
	atacando = false
	ai.target = null
	ai.state = EnemyAI.State.WANDER
	ai.set_physics_process(true)
	_tocar_animacao(_anim_idle)


func vitrola_voltar_a_vagar() -> void:
	_sair_do_esquadrao()
	player = null
	_colisao_player = null
	_limites_player_validos = false
	_voltar_a_vagar()


func atacar() -> void:
	# Interface do EnemyAI; o primeiro com visao inicia a salva da sala.
	if not _disponivel_para_esquadrao() or atacando:
		return
	if _pode_iniciar_mira():
		_iniciar_ataque_coordenado()


func _parar_movimento() -> void:
	velocity.x = 0.0
	velocity.z = 0.0


func _atualizar_visual_movimento(delta: float) -> void:
	var direcao := Vector3(velocity.x, 0.0, velocity.z)
	if direcao.length_squared() > 0.01:
		var angulo := atan2(direcao.x, direcao.z)
		model.rotation.y = rotate_toward(
			model.rotation.y,
			angulo + deg_to_rad(ajuste_rotacao_modelo_graus),
			deg_to_rad(velocidade_rotacao) * delta
		)
		hitbox.rotation.y = angulo
		_tocar_animacao(_anim_walking)
	else:
		_tocar_animacao(_anim_idle)


func _tocar_animacao(
	nome: StringName, velocidade: float = 1.0, reiniciar: bool = false
) -> void:
	if not reiniciar and animation_player.current_animation == nome:
		if animation_player.is_playing():
			return
	_animacao_finalizada = false
	if reiniciar:
		# Reinicia o tempo sem reaplicar visualmente o quadro inicial da animacao antiga.
		animation_player.stop(true)
	animation_player.play(nome, 0.0, velocidade)


func _on_animation_finished(_nome: StringName) -> void:
	_animacao_finalizada = true


func _criar_traco(
	nome: String, cor: Color, emissivo: bool = true
) -> MeshInstance3D:
	var malha := CylinderMesh.new()
	malha.top_radius = 0.5
	malha.bottom_radius = 0.5
	malha.height = 1.0
	malha.radial_segments = 8
	malha.rings = 1
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = cor
	if cor.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.emission_enabled = emissivo
	material.emission = cor
	var traco := MeshInstance3D.new()
	traco.name = nome
	traco.mesh = malha
	traco.material_override = material
	traco.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(traco)
	traco.set_as_top_level(true)
	traco.visible = false
	return traco


func _posicionar_traco(
	traco: MeshInstance3D, origem: Vector3, destino: Vector3, largura: float
) -> void:
	var trajeto := destino - origem
	var comprimento := trajeto.length()
	if comprimento <= 0.001:
		traco.visible = false
		return
	var orientacao := Basis(Quaternion(Vector3.UP, trajeto / comprimento))
	orientacao.x *= largura
	orientacao.y *= comprimento
	orientacao.z *= largura
	traco.global_transform = Transform3D(orientacao, (origem + destino) * 0.5)
	traco.visible = true


func _atualizar_linha_mira() -> void:
	var mostrando: bool = (
		estado == Estado.MIRANDO
		or (estado == Estado.ATIRANDO and not _disparo_realizado)
	)
	if not mostrando:
		_linha_mira.visible = false
		return
	_sincronizar_origem_tiro()
	var origem: Vector3 = origem_tiro.global_position
	var direcao_aviso: Vector3
	var comprimento: float = alcance_tiro
	if is_instance_valid(player):
		# O aviso termina no centro horizontal do player, na altura do cano.
		var centro: Vector3 = _posicao_alvo()
		centro.y = origem.y
		direcao_aviso = centro - origem
		comprimento = minf(alcance_tiro, direcao_aviso.length())
	else:
		direcao_aviso = Vector3(_direcao_tiro.x, 0.0, _direcao_tiro.z)
	if direcao_aviso.is_zero_approx() or comprimento <= 0.001:
		_linha_mira.visible = false
		return
	var destino: Vector3 = origem + direcao_aviso.normalized() * comprimento
	# Ignora o corpo do player para chegar ao centro; o cenario ainda corta o aviso.
	var resultado := _consultar_raio(origem, destino, true)
	if not resultado.is_empty():
		destino = resultado["position"]
	_posicionar_traco(_linha_mira, origem, destino, largura_linha)


func _criar_timer_disparo() -> void:
	_timer_disparo = Label3D.new()
	_timer_disparo.name = "TimerDisparo"
	_timer_disparo.position = deslocamento_timer
	_timer_disparo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_timer_disparo.font_size = tamanho_fonte_timer
	_timer_disparo.pixel_size = escala_timer
	_timer_disparo.outline_size = 6
	_timer_disparo.outline_modulate = Color(0.02, 0.02, 0.03, 1.0)
	_timer_disparo.modulate = cor_timer
	_timer_disparo.shaded = false
	_timer_disparo.visible = false
	add_child(_timer_disparo)


func _atualizar_timer_disparo() -> void:
	var aviso: Dictionary = get_audio_warning_snapshot()
	if not mostrar_timer_disparo or aviso.is_empty():
		_timer_disparo.visible = false
		return
	var restante: float = float(aviso["restante"])
	# Usa a mesma contagem do aviso sonoro, inclusive depois de trocar o lider.
	var texto: String = ("%.1f" % (ceilf(restante * 10.0) / 10.0)).replace(".", ",")
	_timer_disparo.text = texto + " s"
	_timer_disparo.modulate = cor_timer_urgente if restante <= 1.0 else cor_timer
	_timer_disparo.visible = true


func receive_damage(damage: float, attacker = null, _weapon_data = null) -> void:
	if morto or damage <= 0.0:
		return
	VitrolaSala.ao_receber_dano(self, attacker)
	if is_instance_valid(attacker) and attacker is Node3D:
		if _eh_player(attacker):
			_definir_player(attacker as CharacterBody3D)
	vida -= damage
	IMPACTO_VISUAL.tocar(self, model)
	_criar_texto_dano(damage)
	if vida <= 0.0:
		die()


func _criar_texto_dano(dano_recebido: float) -> void:
	var texto = DANO_TEXTO.instantiate()
	get_tree().root.add_child(texto)
	texto.configurar(dano_recebido, self)



func die() -> void:
	if morto:
		return

	morto = true
	IMPACTO_VISUAL.morrer(self, model)
	_sair_do_esquadrao()
	_audio_em_idle = false
	morreu.emit()
	ai.set_physics_process(false)

	Global.inimigos_mortos += 1

	# Entregar recompensa
	var recompensa: Node = get_node_or_null("RecompensaInimigo")
	if recompensa != null and recompensa.has_method("entregar_recompensa"):
		recompensa.call("entregar_recompensa")

	ai.notify_room_defeated()
	queue_free()



func _exit_tree() -> void:
	_sair_do_esquadrao()


func _disponivel_para_esquadrao() -> bool:
	return (
		not morto and _configurado and is_inside_tree()
		and not is_queued_for_deletion() and can_process()
	)


func _obter_sala_do_esquadrao() -> Node:
	# Vitrola usa uma salva individual e não recruta quem está mirando Sonata.
	if VitrolaSala.eh_vitrola(player):
		return self
	var room_id: int = int(get_meta(&"audio_room_id", 0))
	if room_id != 0 and is_instance_id_valid(room_id):
		var sala: Node = instance_from_id(room_id) as Node
		if is_instance_valid(sala) and sala.is_inside_tree():
			return sala
	if is_instance_valid(ai):
		var sala_ai: Node = ai.get(&"current_room") as Node
		if is_instance_valid(sala_ai) and sala_ai.is_inside_tree():
			return sala_ai
	var ancestral: Node = get_parent()
	while ancestral != null:
		if ancestral.is_in_group(&"audio_door"):
			return ancestral
		ancestral = ancestral.get_parent()
	# Sem associacao de sala, funciona sozinho em vez de recrutar outro mapa.
	return self


func _entrar_no_esquadrao_existente() -> void:
	var sala: Node = _obter_sala_do_esquadrao()
	if _esquadrao != null and _esquadrao.sala != sala:
		_sair_do_esquadrao()
	if _esquadrao != null:
		return
	if not sala.has_meta(META_ESQUADRAO):
		return
	var existente: Variant = sala.get_meta(META_ESQUADRAO)
	if existente is EsquadraoMosqueteiro:
		existente.adicionar(self)


func _iniciar_ataque_coordenado() -> void:
	_entrar_no_esquadrao_existente()
	if _esquadrao == null:
		var sala: Node = _obter_sala_do_esquadrao()
		_esquadrao = EsquadraoMosqueteiro.new()
		_esquadrao.sala = sala
		sala.set_meta(META_ESQUADRAO, _esquadrao)
		_esquadrao.adicionar(self)
	_esquadrao.iniciar(self)


func _esquadrao_ativo() -> bool:
	return _esquadrao != null and _esquadrao.fase != EsquadraoMosqueteiro.Fase.PARADO


func _sair_do_esquadrao() -> void:
	if _esquadrao == null:
		return
	var anterior: EsquadraoMosqueteiro = _esquadrao
	_esquadrao = null
	_fase_sincronizada = -1
	_salva_sincronizada = -1
	anterior.remover(self)


func _aplicar_fase_esquadrao(delta: float = 0.0) -> void:
	if not _esquadrao_ativo() or not _disponivel_para_esquadrao():
		return
	var fase: int = _esquadrao.fase
	var mudou: bool = fase != _fase_sincronizada or _salva_sincronizada != _esquadrao.salva
	_fase_sincronizada = fase
	_salva_sincronizada = _esquadrao.salva
	if is_instance_valid(_esquadrao.player) and player != _esquadrao.player:
		_definir_player(_esquadrao.player)
	_ultima_posicao_alvo = _esquadrao.posicao_alvo
	atacando = true
	ai.set_physics_process(false)
	_parar_movimento()
	if fase != EsquadraoMosqueteiro.Fase.LEVANTANDO:
		_atualizar_mira(delta)
	var nome: StringName
	var fracao: float = 0.0
	match fase:
		EsquadraoMosqueteiro.Fase.AJOELHANDO:
			if mudou:
				_iniciar_mira(false)
			nome = _anim_kneeling
			fracao = _esquadrao.tempo_fase / _esquadrao.duracao_ajoelhar
		EsquadraoMosqueteiro.Fase.MIRANDO:
			if mudou:
				_iniciar_mira(true)
			nome = _anim_kneeling
			fracao = 1.0
			_tempo_mira = _esquadrao.tempo_fase
		EsquadraoMosqueteiro.Fase.ATIRANDO:
			if mudou:
				_iniciar_disparo()
			nome = _anim_shooting
			fracao = _esquadrao.tempo_fase / _esquadrao.duracao_tiro
		EsquadraoMosqueteiro.Fase.LEVANTANDO:
			if mudou:
				_iniciar_levantada()
			nome = _anim_standing_up
			fracao = _esquadrao.tempo_fase / _esquadrao.duracao_levantar
	# A pose vem do relogio comum. Nao ha advance() individual durante a salva.
	var duracao: float = animation_player.get_animation(nome).length
	animation_player.seek(clampf(fracao, 0.0, 1.0) * duracao, true, true)
	animation_player.pause()
	_disparo_realizado = _esquadrao.tiro_realizado
	_sincronizar_origem_tiro()


class EsquadraoMosqueteiro extends RefCounted:
	# Um unico relogio por sala, independente da ordem de processamento dos nos.
	enum Fase { PARADO, AJOELHANDO, MIRANDO, ATIRANDO, LEVANTANDO }
	var sala: Node
	var lider: Node = null
	var player: CharacterBody3D = null
	var membros: Array[Node] = []
	var fase: Fase = Fase.PARADO
	var tempo_fase: float = 0.0
	var ultimo_quadro: int = -1
	var salva: int = 0
	var tiro_realizado: bool = false
	var dano_aplicado: bool = false
	var duracao_ajoelhar: float = 1.0
	var duracao_mira: float = 5.0
	var inicio_tiro: float = 0.5
	var duracao_tiro: float = 1.0
	var duracao_levantar: float = 1.0
	var posicao_alvo: Vector3 = Vector3.ZERO

	func adicionar(membro: Node) -> void:
		if membros.has(membro):
			return
		membros.append(membro)
		membro._esquadrao = self
		membro._fase_sincronizada = -1
		membro._salva_sincronizada = -1
		if fase != Fase.PARADO:
			# Quem chegou depois assume a pose e o tempo atuais, sem tiro retroativo.
			membro._aplicar_fase_esquadrao()
			membro._atualizar_linha_mira()
			membro._atualizar_timer_disparo()

	func remover(membro: Node) -> void:
		membros.erase(membro)
		if is_instance_valid(membro) and membro._esquadrao == self:
			membro._esquadrao = null
			membro._fase_sincronizada = -1
			membro._salva_sincronizada = -1
		if lider == membro:
			lider = null
			for candidato in membros:
				if _membro_valido(candidato):
					lider = candidato
					break
		# A troca de lider conserva fase, tempos e o tiro ja realizado.
		if membros.is_empty():
			fase = Fase.PARADO
			if is_instance_valid(sala) and sala.has_meta(META_ESQUADRAO) and sala.get_meta(META_ESQUADRAO) == self:
				sala.remove_meta(META_ESQUADRAO)

	func _membro_valido(membro: Node) -> bool:
		return (
			is_instance_valid(membro) and membro._disponivel_para_esquadrao()
			and membro._obter_sala_do_esquadrao() == sala
		)

	func iniciar(primeiro: Node) -> void:
		if fase != Fase.PARADO or not _membro_valido(primeiro):
			return
		lider = primeiro
		player = primeiro.player
		posicao_alvo = primeiro._posicao_alvo()
		_ler_duracoes_lider()
		fase = Fase.AJOELHANDO
		tempo_fase = 0.0
		salva += 1
		tiro_realizado = false
		dano_aplicado = false
		ultimo_quadro = Engine.get_physics_frames()
		for candidato in sala.get_tree().get_nodes_in_group(&"audio_mosqueteiro"):
			if _membro_valido(candidato):
				adicionar(candidato)
		_aplicar_para_todos(0.0)

	func registrar_acerto() -> bool:
		if dano_aplicado:
			return false
		dano_aplicado = true
		return true

	func _ler_duracoes_lider() -> void:
		duracao_ajoelhar = maxf(0.001, lider.animation_player.get_animation(lider._anim_kneeling).length)
		duracao_mira = maxf(0.001, lider.duracao_mira)
		inicio_tiro = maxf(0.0, lider.inicio_disparo)
		duracao_tiro = maxf(0.001, lider.animation_player.get_animation(lider._anim_shooting).length)
		duracao_levantar = maxf(0.001, lider.animation_player.get_animation(lider._anim_standing_up).length)

	func atualizar(delta: float) -> void:
		if not is_instance_valid(sala) or not sala.is_inside_tree() or sala.get_tree().paused:
			return
		var quadro: int = Engine.get_physics_frames()
		if quadro == ultimo_quadro:
			return
		ultimo_quadro = quadro
		for membro in membros.duplicate():
			if not _membro_valido(membro):
				remover(membro)
		if fase == Fase.PARADO or membros.is_empty():
			return
		if not is_instance_valid(player) or not player.is_inside_tree() or player.is_queued_for_deletion():
			_liberar_membros()
			return
		var delta_mira: float = delta
		tempo_fase += maxf(0.0, delta)
		if fase == Fase.AJOELHANDO and tempo_fase >= duracao_ajoelhar:
			tempo_fase -= duracao_ajoelhar
			fase = Fase.MIRANDO
		if fase == Fase.MIRANDO and tempo_fase >= duracao_mira:
			tempo_fase -= duracao_mira
			fase = Fase.ATIRANDO
		if fase == Fase.ATIRANDO:
			if not tiro_realizado and tempo_fase >= inicio_tiro:
				# Primeiro atualiza todos os canos; so depois aplica os tiros.
				_aplicar_para_todos(delta)
				delta_mira = 0.0
				tiro_realizado = true
				for membro in membros.duplicate():
					if not is_instance_valid(sala) or not sala.is_inside_tree():
						return
					if _membro_valido(membro):
						membro._processar_disparo()
			if tempo_fase >= duracao_tiro:
				# Reavalia a visao so depois de a animacao Shooting terminar.
				var proximo: Node = _lider_com_visao()
				if proximo != null:
					lider = proximo
					_ler_duracoes_lider()
					fase = Fase.MIRANDO
					tempo_fase = 0.0
					salva += 1
					tiro_realizado = false
					dano_aplicado = false
				else:
					fase = Fase.LEVANTANDO
					tempo_fase = 0.0
		if fase == Fase.LEVANTANDO and tempo_fase >= duracao_levantar:
			_liberar_membros()
			return
		_aplicar_para_todos(delta_mira)

	func _lider_com_visao() -> Node:
		if _membro_valido(lider) and lider._pode_iniciar_mira():
			return lider
		for membro in membros:
			if _membro_valido(membro) and membro._pode_iniciar_mira():
				return membro
		return null

	func _aplicar_para_todos(delta: float) -> void:
		if not _membro_valido(lider):
			return
		if fase != Fase.LEVANTANDO:
			posicao_alvo = lider._posicao_alvo()
		# O relogio e a pose sao compartilhados; cada membro gira para o jogador.
		for membro in membros:
			if _membro_valido(membro):
				membro._aplicar_fase_esquadrao(delta)
		for membro in membros:
			if _membro_valido(membro):
				membro._sincronizar_origem_tiro()
				membro._atualizar_linha_mira()
				membro._atualizar_timer_disparo()

	func _liberar_membros() -> void:
		fase = Fase.PARADO
		tempo_fase = 0.0
		for membro in membros:
			if _membro_valido(membro):
				membro._fase_sincronizada = -1
				membro._salva_sincronizada = -1
				membro._iniciar_reposicionamento()
				membro._atualizar_timer_disparo()

	func get_aviso() -> Dictionary:
		if tiro_realizado:
			return {}
		var restante: float
		if fase == Fase.MIRANDO:
			restante = maxf(0.0, duracao_mira - tempo_fase) + inicio_tiro
		elif fase == Fase.ATIRANDO:
			restante = maxf(0.0, inicio_tiro - tempo_fase)
		else:
			return {}
		return {"restante": restante, "duracao": maxf(0.001, duracao_mira + inicio_tiro)}
