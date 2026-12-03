extends CharacterBody3D

const IMPACTO_VISUAL = preload("res://Assets/Scripts/Enemies/3D/enemy_hit_feedback.gd")
## Moveset independente do EnemyAI. Usa as hitboxes existentes em Touro.tscn.

signal vida_alterada(vida_atual: float, vida_maxima: float)
signal fase_alterada(fase: int)
signal morreu
signal morte_finalizada
signal golpe_acertou_player
# O AudioManager recebe os acontecimentos; o moveset continua independente dele.
signal evento_audio_touro(tipo: StringName, dados: Dictionary)

enum Estado {
	DORMINDO,
	ENTRADA,
	PARADO,
	RUGIDO,
	PISAO,
	CHIFRADA,
	COICE,
	CORRIDA,
	VIRANDO,
	PULANDO,
	MORTO,
	IMPACTO_FINAL,
	ATORDOADO
}

const EFEITOS_PLAYER = preload("res://Assets/Scripts/Enemies/3D/touro/touro_efeitos_player.gd")
const TOMATE = preload("res://Assets/Scripts/Enemies/3D/touro/touro_tomate.gd")
const ONDAS_PISAO = preload("res://Assets/Scripts/Enemies/3D/touro/touro_ondas_pisao.gd")
const ROCHAS = preload("res://Assets/Scripts/Enemies/3D/touro/touro_rochas.gd")
const VERSAO_MOVESET: String = "stun-ajustavel-11"

@export_category("Atributos")
@export var vida_max: float = 3000.0
@export var speed: float = 3.0  # Atributo base; o Touro nao caminha.
@export var dano: float = 20.0
@export var bonus_base_fase_2: float = 5.0
@export var velocidade_habilidades_fase_2: float = 1.5

@export_category("Dano de contato")
@export var ativar_dano_contato: bool = true
@export var dano_contato: float = 20.0
@export_range(0.05, 10.0, 0.05, "or_greater") var intervalo_dano_contato: float = 1.0

@export_category("Arena")
@export_node_path("Area3D") var area_arena: NodePath
@export_node_path("Node3D") var centro_arena: NodePath
@export var alcance_deteccao: float = 12.0
@export_flags_3d_physics var camadas_mundo: int = 3
@export var distancia_para_voltar_ao_centro: float = 5.0
@export var intervalo_entre_acoes: float = 0.2

@export_category("Rugido")
@export var instante_rugido: float = 1.3
@export_range(0.0, 1.0, 0.05) var fator_lentidao_rugido: float = 0.5
@export var duracao_lentidao_rugido: float = 2.0

@export_category("Pisao")
@export var instante_pisao: float = 1.7
@export var velocidade_pisao: float = 1.5
@export var multiplicador_pisao: float = 1.5

@export_category("Fase 2 - Ondas do Pisao")
@export_range(3, 8, 1) var quantidade_ondas_pisao: int = 3
## Segundos reais entre ondas. Nao e reduzido pela velocidade da animacao.
@export_range(0.3, 3.0, 0.05) var intervalo_ondas_pisao: float = 0.85
## Medidas globais: a escala do modelo e das hitboxes nao altera as ondas.
@export_range(1.0, 30.0, 0.5) var velocidade_ondas_pisao: float = 8.0
@export_range(0.1, 2.0, 0.05) var espessura_ondas_pisao: float = 0.65
@export_range(1, 6, 1) var aberturas_por_onda_pisao: int = 3
@export_range(10.0, 100.0, 1.0) var largura_aberturas_pisao_graus: float = 45.0
## Alterna as aberturas das ondas pares. As aberturas ficam fixas em cada onda.
@export_range(0.0, 60.0, 1.0) var alternancia_aberturas_pisao_graus: float = 45.0
## Zero calcula o alcance ate a borda mais distante do piso da arena.
@export_range(0.0, 100.0, 0.5, "or_greater") var alcance_ondas_pisao: float = 0.0
@export_range(0.1, 2.0, 0.05) var altura_dano_ondas_pisao: float = 0.45

@export_category("Visual das ondas - Pisao")
## Deslocamento da imagem em unidades globais. Zero deixa apenas o contorno.
@export_range(0.0, 0.5, 0.01, "or_greater") var forca_distorcao_ondas_pisao: float = 0.16
@export_range(0.0, 1.0, 0.01) var intensidade_contorno_ondas_pisao: float = 0.22
@export var cor_contorno_ondas_pisao: Color = Color(0.9, 0.97, 1.0, 1.0)

@export_category("Chifrada e Coice")
@export var inicio_dano_curto: float = 1.8
@export var fim_dano_curto: float = 2.5
@export var multiplicador_chifrada: float = 0.75
@export var multiplicador_coice: float = 1.75
@export var velocidade_arremesso_chifrada: float = 16.0
@export var atordoamento_chifrada: float = 1.0
@export var velocidade_empurrao_coice: float = 10.0
@export var duracao_empurrao_coice: float = 0.4
@export var alcance_busca_parede: float = 80.0

@export_category("Fase 2 - Chifrada com rochas")
@export var pular_antes_das_rochas: bool = true
@export_range(1.0, 15.0, 0.5, "or_greater") var distancia_minima_rochas: float = 6.0
@export_range(2.0, 20.0, 0.5, "or_greater") var distancia_desejada_rochas: float = 8.0
@export_range(1.0, 15.0, 0.5, "or_greater") var alcance_pulo_rochas: float = 8.0
@export_range(1, 31, 1) var quantidade_rochas: int = 9
@export_range(5.0, 150.0, 1.0) var abertura_cone_rochas_graus: float = 60.0
@export_range(1.0, 40.0, 0.5, "or_greater") var velocidade_rochas: float = 14.0
@export_range(1.0, 40.0, 0.5, "or_greater") var alcance_rochas: float = 18.0
@export_range(0.05, 0.5, 0.01) var raio_rochas: float = 0.18
@export_range(0.2, 2.0, 0.05) var altura_rochas: float = 0.38
## Zero usa o centro frontal da Hitbox_Chifrada, considerando a escala da cena.
@export_range(0.0, 5.0, 0.1, "or_greater") var distancia_origem_rochas: float = 0.0

@export_category("Corrida")
@export var inicio_avanco: float = 1.1
@export var fim_avanco: float = 3.3
@export var inicio_dano_corrida: float = 1.1
@export var fim_dano_corrida: float = 4.0
@export var fim_recuperacao_corrida: float = 6.5
@export var velocidade_corrida: float = 8.0
@export var velocidade_corrida_fase_2: float = 9.0
@export var multiplicador_corrida: float = 1.0
@export var bonus_dano_corrida_fase_2: float = 15.0
@export var velocidade_empurrao_corrida: float = 10.0
@export var duracao_empurrao_corrida: float = 0.4
@export var impulso_vertical_corrida_fase_2: float = 7.0

@export_category("Impacto na parede")
@export var instante_impacto_attack: float = 4.3

@export_category("Atordoamento do Touro")
## Segundos reais. Zero usa a duracao original da animacao stunnado.
## Ajusta a velocidade do clipe para toca-lo inteiro no tempo escolhido.
@export_range(0.0, 30.0, 0.5, "or_greater") var duracao_stun_touro: float = 0.0

@export_category("Sequencia de avancos - fase 1")
@export_range(2, 10, 1) var quantidade_avancos_fase_1: int = 5
@export var inicio_animacao_avancos_seguintes: float = 1.0
@export var instante_impacto_final: float = 3.3
@export_range(1.0, 30.0, 0.5, "or_greater") var limite_tempo_ultimo_avanco: float = 8.0

@export_category("Fase 2 - Corrida com tomates")
@export_range(2, 10, 1) var quantidade_avancos_fase_2: int = 5
@export_range(1, 10, 1) var corrida_a_cada_ataques: int = 3
@export var ativar_tomates: bool = true
## Opcional. Vazio: usa Collision/Floor/CollisionShape3D da sala, se existir.
## Restringe apenas as quedas; a CombatArea continua controlando o combate.
@export_node_path("CollisionShape3D") var forma_limite_queda_tomates: NodePath
## Limite simultaneo, renovado conforme os tomates terminam. Zero desliga a chuva.
## Aceita valores maiores que 1000 digitados manualmente no Inspetor.
@export_range(0, 1000, 1, "or_greater") var maximo_tomates_ativos: int = 250
## Recuo em unidades globais entre a borda da arena e o circulo de impacto.
## Aumente para reduzir a area das quedas, sem centraliza-las no player.
@export_range(0.0, 20.0, 0.1, "or_greater") var margem_queda_tomates: float = 1.0
@export var dano_tomate: float = 15.0
@export_range(0.2, 3.0, 0.05) var raio_impacto_tomate: float = 0.85
@export_range(0.2, 5.0, 0.05) var aviso_tomate: float = 1.0
@export_range(2.0, 20.0, 0.5) var altura_tomates: float = 8.0
## Frequencia continua: 0.02 cria ate 50 tomates por segundo de Corrida.
@export_range(0.005, 1.0, 0.005, "or_greater") var intervalo_entre_tomates: float = 0.03
@export_range(0.0, 2.0, 0.05) var intervalo_dano_tomates: float = 0.25

@export_category("Reposicionamento")
@export var tolerancia_angulo_graus: float = 12.0
@export_range(0.1, 10.0, 0.1, "or_greater") var velocidade_animacao_virada: float = 2.0
# Usado somente quando a animacao nao tem giro nos ossos raiz.
@export_range(1.0, 720.0, 1.0) var velocidade_virada_graus: float = 180.0
@export_range(0.1, 10.0, 0.1) var precisao_fim_virada_graus: float = 1.0
@export var instante_saida_pulo: float = 0.35
@export var duracao_voo_pulo: float = 0.8
@export var ajuste_rotacao_modelo_graus: float = 0.0

@export_category("Modelo e movimento da animacao")
@export var manter_modelo_no_lugar: bool = true
@export var osso_movimento_raiz: StringName = &""  # Vazio: detecta um unico osso raiz.

@export_category("Animacoes")
@export var animacao_entrada: StringName = &"Entrada"
@export var animacao_rugido: StringName = &"Gritando"
@export var animacao_pisao: StringName = &"Pisando"
@export var animacao_corrida: StringName = &"Attack"
@export var animacao_impacto_final: StringName = &"corrida-bateu-parede"
@export var animacao_stun: StringName = &"stunnado"
@export var animacao_virar_1: StringName = &"cabeca-virando-1"
@export var animacao_virar_2: StringName = &"cabeca-virando-2"
@export var animacao_chifrada: StringName = &"chifrada-perto"
@export var animacao_coice: StringName = &"coice"
@export var animacao_idle: StringName = &"idle"
@export var animacao_morte: StringName = &"morreu"
@export var animacao_pulo: StringName = &"pulando"
@export var mostrar_debug: bool = false
@export var diagnosticar_fisica: bool = false
@export var diagnosticar_golpes: bool = false

var _audio_acao_id: int = 0
var _audio_pisao_disparado: bool = false
var _audio_chifrada_disparada: bool = false
var _audio_movimento_corrida: bool = false

var vida: float = 0.0
var morto: bool = false
var atacando: bool = false
var pode_atacar: bool = false
var fase: int = 1
var estado: Estado = Estado.DORMINDO
var player: CharacterBody3D
var current_room: Node
# Compatibilidade com propriedades salvas em cenas antigas. Nao sao mais
# opcoes do Inspetor; a inicializacao migra ambas para o moveset de sequencia.
var ativar_sequencia_fase_1: bool = true
var ativar_sequencia_fase_2: bool = true

var _tempo: float = 0.0
var _anterior: float = 0.0
var _duracao: float = 0.0
var _ritmo: float = 1.0
var _atingiu: bool = false
var _espera: float = 0.0
var _abertura_usada: bool = false
var _cutscene_entrada: Node
var _rugido_fase_pendente: bool = false
var _pulo_pendente: bool = false
var _direcao_corrida: Vector3 = Vector3.FORWARD
var _fase_corrida: int = 1
var _corrida_bateu_parede: bool = false
var _sequencia_ativa: bool = false
var _fase_sequencia: int = 1
var _ataques_fase_2: int = 0
var _contar_ataque_fase_2: bool = false
var _espera_dano_tomates: float = 0.0
var _ondas_pisao: Node3D
var _pisao_com_ondas: bool = false
var _ondas_pisao_disparadas: bool = false
var _rajada_rochas: Node3D
var _chifrada_com_rochas: bool = false
var _rochas_disparadas: bool = false
var _direcao_rochas: Vector3 = Vector3.FORWARD
var _acao_apos_virada: Estado = Estado.CORRIDA
var _chuva_tomates: Node3D
var _forma_queda_tomates: CollisionShape3D
var _volumes_queda_tomates: Array[Dictionary] = []
var _chuva_tomates_ativa: bool = false
var _tempo_proximo_tomate: float = 0.0

# Consultas de física reutilizadas na geração dos tomates.
var _consulta_raio_piso_tomate: PhysicsRayQueryParameters3D
var _consulta_raio_borda_tomate: PhysicsRayQueryParameters3D
var _consulta_forma_tomate: PhysicsShapeQueryParameters3D

var _forma_area_tomate: BoxShape3D
var _raio_forma_area_tomate: float = -1.0

var _exclusoes_consulta_tomate: Array[RID] = []


var _total_tomates_criados: int = 0
var _avanco_atual: int = 0
var _total_avancos: int = 0
var _tempo_avanco_final: float = 0.0
var _fim_avanco_pendente: bool = false
var _limite_animacao_avanco_final: float = 3.3
var _espera_dano_contato: float = 0.0
var _virar_de: float = 0.0
var _virar_para: float = 0.0
var _curvas_virada: Dictionary = {}
var _curva_virada: Dictionary = {}
var _tempo_fim_virada: float = 0.0
var _escala_giro_virada: float = 1.0
var _transform_modelo_virada: Transform3D = Transform3D.IDENTITY
var _centro: Vector3 = Vector3.ZERO
var _posicao_inicial: Vector3 = Vector3.ZERO
var _sala_configurada: Node
var _volumes: Array[Dictionary] = []
var _raio: float = 0.3
var _pulou: bool = false
var _pousou: bool = false
var _velocidade_pulo: Vector3 = Vector3.ZERO
var _tempo_voo: float = 0.0
var _destino_pulo: Vector3 = Vector3.ZERO
var _pulo_prepara_rochas: bool = false
var _animacoes: Dictionary = {}
var _texto_dano: PackedScene
var _busca_restante: float = 0.0
var _ancoras_modelo: Array[Dictionary] = []
var _tempo_diagnostico_fisica: float = 0.0
var _janela_dano_testada: bool = false
var _motivo_sem_dano: String = "JANELA_NAO_ALCANCADA"
var _contato_do_golpe: String = ""
var _corpo_ignorado_corrida: CharacterBody3D
var _excecao_corrida_adicionada: bool = false
var _hitbox_corrida_automatica: bool = false
var _sonda_corrida: PhysicsShapeQueryParameters3D
var _centro_sonda_corrida: Vector3 = Vector3.ZERO
var _consulta_contato: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
var _consulta_golpe: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()

@onready var ai: Node = get_node_or_null("EnemyAI")
@onready var model: Node3D = get_node_or_null("Chefe") as Node3D
@onready var hurtbox: Area3D = get_node_or_null("Hurtbox") as Area3D
@onready var animation_player: AnimationPlayer = (
	find_child("AnimationPlayer", true, false) as AnimationPlayer
)


func _set(propriedade: StringName, _valor: Variant) -> bool:
	# Aceita propriedades de cenas antigas, sem aplicar lotes nem raio do player.
	return propriedade in [&"quantidade_tomates", &"alcance_queda_tomates"]


func _enter_tree() -> void:
	add_to_group(&"audio_touro")


func _ready() -> void:
	_migrar_configuracao_sequencia()
	vida = vida_max
	_posicao_inicial = global_position
	_centro = _posicao_inicial
	_raio = EFEITOS_PLAYER.raio_horizontal(self)
	_ignorar_colisoes_do_proprio_modelo()
	# O chefe so se desloca por suas habilidades. Nao herda movimento
	# de pisos, plataformas ou de outros personagens usados como apoio.
	platform_floor_layers = 0
	platform_wall_layers = 0
	platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_DO_NOTHING
	floor_stop_on_slope = true
	# O EnemyAI continua disponivel para setup_room/notify_room_defeated.
	# Somente o moveset controla o movimento e a escolha de ataques.
	if ai != null:
		ai.set_physics_process(false)
		ai.set_process(false)
		if current_room != null and ai.has_method("setup_room"):
			ai.call("setup_room", current_room)
	for nome in ["TimerAttack", "TimerInvulnerability"]:
		var timer: Timer = get_node_or_null(nome) as Timer
		if timer != null:
			timer.stop()
	if hurtbox != null:
		hurtbox.add_to_group("hurtbox")
		hurtbox.set_meta("owner", self)
	_configurar_hitbox_corrida()
	for nome in ["Hitbox_Pisao", "Hitbox_Chifrada", "Hitbox_Coice", "Hitbox_Corrida"]:
		var area: Area3D = get_node_or_null(nome) as Area3D
		if area == null:
			push_error("Touro: falta a area " + nome)
			continue
		area.collision_layer = 0
		area.collision_mask = 0
		area.set_deferred("monitoring", false)
		area.set_deferred("monitorable", false)
	if model != null:
		model.rotation.y = deg_to_rad(ajuste_rotacao_modelo_graus)
	_capturar_ancoras_modelo()
	_configurar_animacoes()
	_atualizar_arena()
	var caminho: String = "res://Assets/Scenes/UI/information/retorno/DamageText.tscn"
	if ResourceLoader.exists(caminho):
		_texto_dano = load(caminho) as PackedScene
	vida_alterada.emit(vida, vida_max)
	_log(
		(
			"[CONFIG] versao=%s | id=%s | script=%s | avancos=%d/%d | tomates=%s | maximo_ativos=%d | intervalo=%.3f | distribuicao=arena_inteira"
			% [
				VERSAO_MOVESET,
				get_instance_id(),
				get_script().resource_path,
				quantidade_avancos_fase_1,
				quantidade_avancos_fase_2,
				ativar_tomates,
				maximo_tomates_ativos,
				intervalo_entre_tomates
			]
		)
	)
	_log("Pronto: vida %.0f, sem caminhada. Aguardando o Sonata." % vida)


func _migrar_configuracao_sequencia() -> void:
	var antiga: bool = (
		not ativar_sequencia_fase_1
		or not ativar_sequencia_fase_2
		or quantidade_avancos_fase_1 < 2
		or quantidade_avancos_fase_2 < 2
	)
	ativar_sequencia_fase_1 = true
	ativar_sequencia_fase_2 = true
	if quantidade_avancos_fase_1 < 2:
		quantidade_avancos_fase_1 = 5
	if quantidade_avancos_fase_2 < 2:
		quantidade_avancos_fase_2 = 5
	if antiga:
		_log("[CONFIG] configuracao antiga de corrida simples migrada para a sequencia.")


func _ignorar_colisoes_do_proprio_modelo() -> void:
	if model == null:
		return
	# Um StaticBody3D/PhysicalBone3D importado dentro do Chefe acompanha
	# o personagem. Se colidir com o controlador, a recuperacao da fisica
	# pode empurrar o Touro de novo a cada frame, mesmo com velocidade X/Z=0.
	var corpos: Array[PhysicsBody3D] = []
	if model is PhysicsBody3D:
		corpos.append(model as PhysicsBody3D)
	for descendente in model.find_children("*", "PhysicsBody3D", true, false):
		corpos.append(descendente as PhysicsBody3D)
	for corpo in corpos:
		if corpo == self:
			continue
		if not get_collision_exceptions().has(corpo):
			add_collision_exception_with(corpo)
		if not corpo.get_collision_exceptions().has(self):
			corpo.add_collision_exception_with(self)
		if diagnosticar_fisica:
			print(
				(
					"[TOURO][COLISAO_PROPRIA] id=%s | corpo_ignorado=%s"
					% [get_instance_id(), corpo.get_path()]
				)
			)
	if diagnosticar_fisica:
		print(
			(
				"[TOURO][COLISAO_PROPRIA] id=%s | encontrados=%d | caminho=%s"
				% [get_instance_id(), corpos.size(), get_path()]
			)
		)


func _configurar_hitbox_corrida() -> void:
	if get_node_or_null("Hitbox_Corrida") != null:
		return
	# A Chifrada fica a frente dos chifres. A Corrida tambem deve atingir quem
	# encosta no corpo, antes dessa caixa, sem criar uma zona morta no contato.
	var area: Area3D = Area3D.new()
	area.name = "Hitbox_Corrida"
	area.collision_layer = 0
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = false
	var colisao: CollisionShape3D = CollisionShape3D.new()
	colisao.name = "CollisionShape3D"
	var caixa: BoxShape3D = BoxShape3D.new()
	caixa.size = Vector3(1.2, 1.5, 2.0)
	colisao.position = Vector3(0.0, 0.75, -0.7)
	colisao.shape = caixa
	area.add_child(colisao)
	add_child(area)
	_hitbox_corrida_automatica = true
	_atualizar_hitbox_corrida()


func _atualizar_hitbox_corrida() -> void:
	if not _hitbox_corrida_automatica:
		return
	var original: CollisionShape3D = (
		get_node_or_null("Hitbox_Chifrada/CollisionShape3D") as CollisionShape3D
	)
	if original == null or not original.shape is BoxShape3D:
		return
	var forma: BoxShape3D = original.shape as BoxShape3D
	# Le a geometria completa no espaco do Touro: escala da Area, da forma e
	# dos pais entram uma unica vez, sem misturar metros globais e locais.
	var relativo: Transform3D = global_transform.affine_inverse() * original.global_transform
	var limites: AABB = relativo * AABB(-forma.size * 0.5, forma.size)
	var fim: Vector3 = limites.end
	fim.z = maxf(fim.z, 0.2)
	limites.end = fim
	var area: Area3D = get_node("Hitbox_Corrida") as Area3D
	var colisao: CollisionShape3D = area.get_node("CollisionShape3D") as CollisionShape3D
	area.transform = Transform3D.IDENTITY
	colisao.transform = Transform3D(Basis.IDENTITY, limites.get_center())
	(colisao.shape as BoxShape3D).size = limites.size


func setup_room(sala: Node) -> void:
	current_room = sala
	if is_instance_valid(ai) and ai.has_method("setup_room"):
		ai.call("setup_room", sala)
	if is_node_ready():
		_atualizar_arena()


func _physics_process(delta: float) -> void:
	if (
		estado != Estado.CORRIDA
		or _corrida_bateu_parede
		or (_sequencia_ativa and _tempo < inicio_avanco)
	):
		_restaurar_colisao_corrida()
	if morto:
		_avancar_relogio(delta)
		if _tempo >= _duracao:
			set_physics_process(false)
			morte_finalizada.emit()
			queue_free()
		return
	_espera_dano_contato = maxf(0.0, _espera_dano_contato - delta)
	_espera_dano_tomates = maxf(0.0, _espera_dano_tomates - delta)
	_atualizar_arena()
	if not _alvo_valido():
		player = null
		if estado != Estado.DORMINDO:
			_iniciar_acao(Estado.DORMINDO, animacao_idle, 0.0)
		_busca_restante -= delta
		if _busca_restante <= 0.0:
			_busca_restante = 0.2
			_procurar_player()
	_processar_chuva_tomates(delta)
	_avancar_relogio(delta)
	velocity.x = 0.0
	velocity.z = 0.0
	match estado:
		Estado.ENTRADA:
			if is_instance_valid(_cutscene_entrada):
				# Entrada e Gritando têm a mesma preparação do rugido.
				# Executa a abertura uma única vez, no relógio da animação.
				if not _atingiu and _tempo >= minf(instante_rugido, _duracao):
					_atingiu = true
					_emitir_evento_audio_touro(&"rugido", {"na_entrada": true})
					_aplicar_rugido()
				_cutscene_entrada.call(&"atualizar_apresentacao", _tempo / _ritmo)
				if _tempo >= _duracao:
					_abertura_usada = true
					_espera_dano_contato = maxf(_espera_dano_contato, intervalo_dano_contato)
					_ficar_parado()
			elif _tempo >= _duracao:
				_iniciar_rugido()
		Estado.PARADO:
			_espera = maxf(0.0, _espera - delta)
			if _espera <= 0.0 and _alvo_valido():
				_escolher_acao()
		Estado.RUGIDO:
			if not _atingiu and _tempo >= instante_rugido:
				_atingiu = true
				_emitir_evento_audio_touro(&"rugido")
				_aplicar_rugido()
			if _tempo >= _duracao:
				_ficar_parado()
		Estado.PISAO:
			_processar_pisao(delta)
		Estado.CHIFRADA:
			_processar_chifrada(delta)
		Estado.COICE:
			if not _audio_chifrada_disparada and _tempo >= inicio_dano_curto:
				_audio_chifrada_disparada = true
				_emitir_evento_audio_touro(&"coice")
			if _na_janela(inicio_dano_curto, fim_dano_curto):
				_tentar_golpe("Hitbox_Coice", multiplicador_coice)
			if _tempo >= _duracao:
				_ficar_parado()
		Estado.CORRIDA:
			_processar_corrida(delta)
		Estado.VIRANDO:
			_processar_virada(delta)
		Estado.PULANDO:
			_processar_pulo(delta)
		Estado.IMPACTO_FINAL:
			if _tempo >= _duracao:
				_iniciar_atordoamento()
		Estado.ATORDOADO:
			if _tempo >= _duracao:
				_iniciar_pulo()
	if not is_inside_tree():
		return
	var movimento_permitido: bool = (
		estado == Estado.CORRIDA or (estado == Estado.PULANDO and _pulou and not _pousou)
	)
	if not movimento_permitido:
		velocity.x = 0.0
		velocity.z = 0.0
	var movendo_corrida: bool = (
		estado == Estado.CORRIDA and Vector2(velocity.x, velocity.z).length_squared() > 0.001
	)
	var movimento: Vector3 = Vector3(velocity.x, 0.0, velocity.z) * delta
	var impacto_frontal: Dictionary = {}
	if movendo_corrida:
		impacto_frontal = _consultar_parede_corrida(movimento)
		if not impacto_frontal.is_empty():
			var segura: float = float(impacto_frontal.get("fracao", 0.0))
			movimento *= segura
			velocity.x = movimento.x / delta
			velocity.z = movimento.z / delta
	var fracao: float = EFEITOS_PLAYER.fracao_segura(global_position, movimento, _volumes, _raio)
	if estado == Estado.PULANDO and _pulo_prepara_rochas:
		fracao = minf(
			fracao,
			EFEITOS_PLAYER.fracao_segura(
				global_position, movimento, _volumes_piso_pisao(), _raio + 0.05
			)
		)
	velocity.x *= fracao
	velocity.z *= fracao
	var gravidade: Vector3 = get_gravity()
	if not is_on_floor() or velocity.y > 0.0:
		# Somente a altura usa gravidade. A versao anterior podia adicionar
		# velocidade lateral depois de zerar X/Z e de limitar o avanco a sala.
		velocity.y += gravidade.y * delta
	else:
		velocity.y = -0.1
	var posicao_antes: Vector3 = global_position
	var velocidade_pedida: Vector3 = velocity
	var recuperacao: Array[String] = []
	if diagnosticar_fisica and _tempo_diagnostico_fisica <= delta:
		recuperacao = _consultar_contatos_recuperacao()
	move_and_slide()
	var deslocamento_audio: Vector3 = global_position - posicao_antes
	_audio_movimento_corrida = (
		estado == Estado.CORRIDA
		and Vector2(deslocamento_audio.x, deslocamento_audio.z).length() > 0.001
	)
	_diagnosticar_fisica(delta, posicao_antes, velocidade_pedida, gravidade, recuperacao)
	if estado == Estado.PULANDO and _pulou and _tempo_voo > 0.05 and is_on_floor():
		var primeiro_pouso: bool = not _pousou
		_pousou = true
		_velocidade_pulo = Vector3.ZERO
		if primeiro_pouso:
			_emitir_evento_audio_touro(&"pouso")
	if movendo_corrida and estado == Estado.CORRIDA:
		if (
			not impacto_frontal.is_empty()
			or _bateu_parede()
			or _parede_a_frente()
			or (fracao < 0.999 and _parede_a_frente(_raio + 0.25))
		):
			_interromper_corrida_na_parede(impacto_frontal)
		elif fracao < 0.999:
			if _sequencia_ativa:
				# O limite da arena tambem encerra o avanco em portas abertas.
				_interromper_corrida_na_parede({"corpo": "limite_da_arena"})
			else:
				_tempo = maxf(_tempo, fim_avanco)
				velocity.x = 0.0
				velocity.z = 0.0
	# Verifica tambem o contato produzido pelo movimento deste frame.
	if estado == Estado.CORRIDA:
		_tentar_contato_corrida()
	_processar_dano_contato()
	# A consulta de contato e o movimento do ultimo frame ainda pertencem
	# ao avanco que acabou, antes de zerar o relogio para o proximo.
	if is_inside_tree() and estado == Estado.CORRIDA and _fim_avanco_pendente:
		_proximo_avanco_da_sequencia()


func _diagnosticar_fisica(
	delta: float, antes: Vector3, pedida: Vector3, gravidade: Vector3, recuperacao: Array[String]
) -> void:
	if not diagnosticar_fisica:
		return
	_tempo_diagnostico_fisica -= delta
	if _tempo_diagnostico_fisica > 0.0:
		return
	_tempo_diagnostico_fisica = 1.0
	var colisoes: Array[String] = []
	for indice in range(get_slide_collision_count()):
		var contato: KinematicCollision3D = get_slide_collision(indice)
		var corpo: Object = contato.get_collider()
		var nome: String = String((corpo as Node).get_path()) if corpo is Node else str(corpo)
		colisoes.append("%s normal=%s" % [nome, contato.get_normal()])
	print(
		(
			"[TOURO][FISICA] id=%s | caminho=%s | estado=%s | posicao=%s | pedido=%s | real=%s | gravidade=%s | plataforma=%s | deslocamento=%s | colisoes=%s"
			% [
				get_instance_id(),
				get_path(),
				Estado.keys()[estado],
				global_position,
				pedida,
				get_real_velocity(),
				gravidade,
				get_platform_velocity(),
				global_position - antes,
				colisoes
			]
		)
	)
	print(
		(
			"[TOURO][RECUPERACAO] id=%s | contatos_antes_do_movimento=%s | escala_global=%s"
			% [get_instance_id(), recuperacao, global_basis.get_scale()]
		)
	)


func _consultar_contatos_recuperacao() -> Array[String]:
	var resultado: Array[String] = []
	var contato: KinematicCollision3D = KinematicCollision3D.new()
	# recovery_as_collision=true inclui a separacao por sobreposicao, que
	# pode nao aparecer em get_slide_collision_count(), especialmente no Jolt.
	if not test_move(global_transform, Vector3.ZERO, contato, safe_margin, true, 16):
		return resultado
	for indice in range(contato.get_collision_count()):
		var corpo: Node = contato.get_collider(indice) as Node
		if corpo == null:
			continue
		resultado.append(
			(
				"%s normal=%s proprio_modelo=%s"
				% [
					corpo.get_path(),
					contato.get_normal(indice),
					model != null and (corpo == model or model.is_ancestor_of(corpo))
				]
			)
		)
	return resultado


func _avancar_relogio(delta: float) -> void:
	_anterior = _tempo
	_tempo += delta * _ritmo
	if estado == Estado.VIRANDO and not _curva_virada.is_empty():
		# O ultimo frame para no instante calculado, mesmo com delta alto.
		_tempo = minf(_tempo, _tempo_fim_virada)
		delta = maxf(0.0, (_tempo - _anterior) / _ritmo)
	elif estado == Estado.CORRIDA and _ultimo_avanco_da_sequencia():
		# Mantem a pose de corrida antes do impacto ate encontrar a parede,
		# mesmo quando ela estiver alem do alcance normal de 2,2 segundos.
		_tempo = minf(_tempo, _limite_animacao_avanco_final)
		delta = maxf(0.0, (_tempo - _anterior) / _ritmo)
	if animation_player != null:
		_avancar_animacao_ancorada(delta)


func _multiplicador_velocidade() -> float:
	return velocidade_habilidades_fase_2 if fase == 2 else 1.0


func _escolher_acao() -> void:
	if _rugido_fase_pendente:
		_rugido_fase_pendente = false
		_iniciar_rugido()
		return
	if _pulo_pendente:
		_pulo_pendente = false
		if _distancia_horizontal(global_position, _centro) > distancia_para_voltar_ao_centro:
			_iniciar_pulo()
			return
	if (
		fase == 2
		and ativar_sequencia_fase_2
		and _ataques_fase_2 >= maxi(1, corrida_a_cada_ataques) - 1
	):
		_preparar_corrida()
		return
	# As hitboxes frontal/traseira se sobrepoem ao Pisao: elas vem primeiro.
	if _player_na_hitbox("Hitbox_Chifrada"):
		if fase == 2:
			_preparar_chifrada_rochas()
		else:
			_iniciar_acao(
				Estado.CHIFRADA,
				animacao_chifrada,
				fim_dano_curto + 0.1,
				_multiplicador_velocidade()
			)
	elif _player_na_hitbox("Hitbox_Coice"):
		_iniciar_acao(
			Estado.COICE, animacao_coice, fim_dano_curto + 0.1, _multiplicador_velocidade()
		)
	elif _player_na_hitbox("Hitbox_Pisao"):
		_iniciar_acao(
			Estado.PISAO,
			animacao_pisao,
			instante_pisao + 0.2,
			velocidade_pisao * _multiplicador_velocidade()
		)
	else:
		if fase == 2 and ativar_sequencia_fase_2:
			# Fora do alcance curto, alterna ondas e pedras antes da Corrida.
			if (
				_ataques_fase_2 % 2 == 1
				and _distancia_horizontal(global_position, player.global_position) <= alcance_rochas
			):
				_preparar_chifrada_rochas()
				return
			_iniciar_acao(
				Estado.PISAO,
				animacao_pisao,
				instante_pisao + 0.2,
				velocidade_pisao * _multiplicador_velocidade()
			)
		else:
			_preparar_corrida()


func _preparar_chifrada_rochas(tentar_pulo: bool = true) -> void:
	if (
		tentar_pulo
		and fase == 2
		and pular_antes_das_rochas
		and _distancia_horizontal(global_position, player.global_position) < distancia_minima_rochas
	):
		var pouso: Dictionary = _encontrar_pouso_rochas()
		if not pouso.is_empty():
			_iniciar_pulo(pouso["posicao"], true)
			return
		_log("[ROCHAS] sem pouso seguro para recuar; preparando a Chifrada no lugar.")
	var direcao: Vector3 = player.global_position - global_position
	direcao.y = 0.0
	if direcao.length_squared() < 0.0001:
		direcao = -global_basis.z
	_preparar_alinhamento(direcao, Estado.CHIFRADA)


func _encontrar_pouso_rochas() -> Dictionary:
	if not _alvo_valido() or get_world_3d() == null:
		return {}
	var espaco: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var volumes_piso: Array[Dictionary] = _volumes_piso_pisao()
	var afastar: Vector3 = global_position - player.global_position
	afastar.y = 0.0
	var distancia_atual: float = afastar.length()
	if distancia_atual < 0.001:
		afastar = global_basis.z
		afastar.y = 0.0
	afastar = afastar.normalized()
	var minima: float = maxf(1.0, distancia_minima_rochas)
	var desejada: float = maxf(minima, distancia_desejada_rochas)
	var alcance: float = maxf(0.0, alcance_pulo_rochas)
	var margem: float = maxf(1.0, _raio + 0.5)
	var base_corpo: float = _base_vertical_corpo()
	var excluir: Array[RID] = [get_rid(), player.get_rid()]
	for corpo in get_collision_exceptions():
		if is_instance_valid(corpo) and not excluir.has(corpo.get_rid()):
			excluir.append(corpo.get_rid())
	var melhor: Dictionary = {}
	var melhor_custo: float = INF
	# Prefere recuar; perto de paredes, procura tambem diagonais e laterais.
	for raio in [desejada, (desejada + minima) * 0.5, minima]:
		for indice in range(16):
			var passos: int = ceili(float(indice) * 0.5)
			var angulo: float = float(passos) * TAU / 16.0 * (1.0 if indice % 2 else -1.0)
			var ponto: Vector3 = player.global_position + afastar.rotated(Vector3.UP, angulo) * raio
			ponto.y = global_position.y
			var distancia_pulo: float = _distancia_horizontal(global_position, ponto)
			if distancia_pulo < 0.75 or distancia_pulo > alcance + 0.001:
				continue
			if raio < distancia_atual + 0.5:
				continue
			if not EFEITOS_PLAYER.ponto_dentro(ponto, volumes_piso, margem):
				continue
			if not EFEITOS_PLAYER.ponto_dentro(ponto, _volumes, margem):
				continue
			var trajeto: Vector3 = ponto - global_position
			if (
				EFEITOS_PLAYER.fracao_segura(global_position, trajeto, volumes_piso, _raio + 0.05)
				< 0.999
			):
				continue
			if (
				EFEITOS_PLAYER.fracao_segura(global_position, trajeto, _volumes, _raio + 0.05)
				< 0.999
			):
				continue
			var para_player: Vector3 = player.global_position - global_position
			para_player.y = 0.0
			var t: float = clampf(para_player.dot(trajeto) / trajeto.length_squared(), 0.0, 1.0)
			if (trajeto * t - para_player).length() < minf(distancia_atual, 1.5) - 0.01:
				continue
			var piso: Dictionary = espaco.intersect_ray(
				PhysicsRayQueryParameters3D.create(
					ponto + Vector3.UP * 3.0,
					ponto - Vector3.UP * 6.0,
					collision_mask | camadas_mundo,
					excluir
				)
			)
			if piso.is_empty() or (piso["normal"] as Vector3).y < 0.7:
				continue
			ponto.y = (piso["position"] as Vector3).y - base_corpo + 0.002
			if not _trajeto_pulo_rochas_livre(ponto, espaco):
				continue
			var custo: float = desejada - raio + distancia_pulo * 0.08 + absf(angulo) * 0.05
			if custo < melhor_custo:
				melhor_custo = custo
				melhor = {"posicao": ponto}
	return melhor


func _base_vertical_corpo() -> float:
	var base: float = INF
	for dono in get_shape_owners():
		if is_shape_owner_disabled(dono):
			continue
		for indice in range(shape_owner_get_shape_count(dono)):
			var forma: Shape3D = shape_owner_get_shape(dono, indice)
			var t: Transform3D = global_transform * shape_owner_get_transform(dono)
			var caixa: AABB = t * forma.get_debug_mesh().get_aabb()
			base = minf(base, caixa.position.y - global_position.y)
	return base if is_finite(base) else 0.0


func _trajeto_pulo_rochas_livre(ponto: Vector3, espaco: PhysicsDirectSpaceState3D) -> bool:
	var excluir: Array[RID] = [get_rid()]
	for corpo in get_collision_exceptions():
		if is_instance_valid(corpo) and not excluir.has(corpo.get_rid()):
			excluir.append(corpo.get_rid())
	var consulta: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	consulta.exclude = excluir
	consulta.collision_mask = collision_mask | camadas_mundo
	consulta.margin = 0.01
	var movimento: Vector3 = ponto - global_position
	for dono in get_shape_owners():
		if is_shape_owner_disabled(dono):
			continue
		for indice in range(shape_owner_get_shape_count(dono)):
			consulta.shape = shape_owner_get_shape(dono, indice)
			var inicio: Transform3D = global_transform * shape_owner_get_transform(dono)
			inicio.origin.y += 0.06
			consulta.transform = inicio
			consulta.motion = Vector3.ZERO
			if not espaco.intersect_shape(consulta, 1).is_empty():
				return false
			consulta.motion = movimento
			var fracao: PackedFloat32Array = espaco.cast_motion(consulta)
			if fracao.is_empty() or fracao[0] < 0.999:
				return false
			consulta.transform.origin = inicio.origin + movimento
			consulta.motion = Vector3.ZERO
			if not espaco.intersect_shape(consulta, 1).is_empty():
				return false
	return true


func _processar_chifrada(delta: float) -> void:
	if not _chifrada_com_rochas and not _audio_chifrada_disparada and _tempo >= inicio_dano_curto:
		_audio_chifrada_disparada = true
		_emitir_evento_audio_touro(&"chifrada", {"rochas": false})
	if _na_janela(inicio_dano_curto, fim_dano_curto):
		_tentar_golpe("Hitbox_Chifrada", multiplicador_chifrada)
	if not is_inside_tree() or morto or not _alvo_valido():
		return
	var passo: float = delta
	if _chifrada_com_rochas and not _rochas_disparadas and _tempo >= inicio_dano_curto:
		_rochas_disparadas = true
		_criar_rajada_rochas()
		passo = minf(delta, maxf(0.0, (_tempo - inicio_dano_curto) / _ritmo))
	if is_instance_valid(_rajada_rochas):
		_rajada_rochas.avancar(passo)
	if not is_inside_tree() or morto or not _alvo_valido():
		return
	if (
		_tempo >= _duracao
		and (
			not _chifrada_com_rochas
			or (
				_rochas_disparadas
				and (not is_instance_valid(_rajada_rochas) or _rajada_rochas.terminou)
			)
		)
	):
		_ficar_parado()


func _criar_rajada_rochas() -> void:
	var base: Vector3 = global_position
	var excluir: Array[RID] = [get_rid(), player.get_rid()]
	var piso: Dictionary = get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(
			base + Vector3.UP * 2.0,
			base - Vector3.UP * 6.0,
			collision_mask | camadas_mundo,
			excluir
		)
	)
	if not piso.is_empty() and (piso["normal"] as Vector3).y > 0.5:
		base.y = (piso["position"] as Vector3).y
	base.y += maxf(raio_rochas + 0.05, altura_rochas)
	var distancia: float = distancia_origem_rochas
	if distancia <= 0.0:
		distancia = maxf(0.6, _raio + 0.3)
		var frente: CollisionShape3D = (
			get_node_or_null("Hitbox_Chifrada/CollisionShape3D") as CollisionShape3D
		)
		if frente != null:
			distancia = maxf(
				distancia, _direcao_rochas.dot(frente.global_position - global_position)
			)
	_rajada_rochas = ROCHAS.new()
	_rajada_rochas.name = "RajadaRochas"
	_rajada_rochas.connect(&"passou", _on_rocha_passou)
	_rajada_rochas.connect(&"colidiu", _on_rocha_colidiu)
	add_child(_rajada_rochas)
	_rajada_rochas.iniciar(
		self,
		{
			"base": base,
			"origem": base + _direcao_rochas * distancia,
			"direcao": _direcao_rochas,
			"quantidade": clampi(quantidade_rochas, 1, 31),
			"abertura": deg_to_rad(clampf(abertura_cone_rochas_graus, 5.0, 150.0)),
			"velocidade": maxf(1.0, velocidade_rochas),
			"alcance": maxf(1.0, alcance_rochas),
			"raio": maxf(0.05, raio_rochas),
			"dano": (dano + bonus_base_fase_2) * multiplicador_chifrada,
			"volumes": _volumes_piso_pisao(),
			"combate": _volumes,
			"camadas": collision_mask | camadas_mundo
		}
	)
	_emitir_evento_audio_touro(&"chifrada", {"rochas": true})
	_janela_dano_testada = true
	_motivo_sem_dano = "RAJADA_SEM_ACERTO"
	_log(
		(
			"[ROCHAS] quantidade=%d | cone=%.1f | direcao=%s"
			% [clampi(quantidade_rochas, 1, 31), abertura_cone_rochas_graus, _direcao_rochas]
		)
	)


func _receber_dano_rochas(valor: float) -> bool:
	if _atingiu or morto or not is_inside_tree() or not _alvo_valido() or valor <= 0.0:
		return false
	if player.get("invulneravel") == true or player.get("esquivando") == true:
		return false
	if not player.has_method("receive_damage"):
		return false
	_atingiu = true
	_espera_dano_contato = maxf(0.05, intervalo_dano_contato)
	_aplicar_dano_player_com_audio(player, valor)
	if diagnosticar_golpes:
		print("[TOURO][ROCHAS] dano=%.2f" % valor)
	return true


func _limpar_rochas() -> void:
	if is_instance_valid(_rajada_rochas):
		_rajada_rochas.encerrar()
		_rajada_rochas.queue_free()
	_rajada_rochas = null


func _processar_pisao(delta: float) -> void:
	if not _audio_pisao_disparado and _tempo >= instante_pisao:
		_audio_pisao_disparado = true
		_emitir_evento_audio_touro(&"pisao_impacto")
	if not _pisao_com_ondas:
		if _na_janela(instante_pisao, instante_pisao + 0.12):
			_tentar_golpe("Hitbox_Pisao", multiplicador_pisao)
		if _tempo >= _duracao:
			_ficar_parado()
		return
	var passo: float = delta
	if not _ondas_pisao_disparadas and _tempo >= instante_pisao:
		_ondas_pisao_disparadas = true
		_criar_ondas_pisao()
		# A primeira onda nasce no contato do pe, inclusive com delta alto.
		passo = minf(delta, maxf(0.0, (_tempo - instante_pisao) / _ritmo))
	if is_instance_valid(_ondas_pisao):
		_ondas_pisao.avancar(passo)
	if not is_inside_tree() or morto or not _alvo_valido():
		return
	if (
		_tempo >= _duracao
		and _ondas_pisao_disparadas
		and (not is_instance_valid(_ondas_pisao) or _ondas_pisao.terminou)
	):
		_ficar_parado()


func _criar_ondas_pisao() -> void:
	var ponto: Vector3 = global_position
	var excluir: Array[RID] = [get_rid()]
	if is_instance_valid(player):
		excluir.append(player.get_rid())
	var piso: Dictionary = get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(
			ponto + Vector3.UP * 2.0,
			ponto - Vector3.UP * 6.0,
			collision_mask | camadas_mundo,
			excluir
		)
	)
	if not piso.is_empty() and (piso["normal"] as Vector3).y > 0.5:
		ponto.y = (piso["position"] as Vector3).y
	var volumes: Array[Dictionary] = _volumes_piso_pisao()
	var alcance: float = alcance_ondas_pisao
	if alcance <= 0.0:
		if volumes.is_empty():
			alcance = _distancia_horizontal(ponto, _centro) + alcance_deteccao
		else:
			alcance = _alcance_ate_volumes(ponto, volumes)
			if not _volumes.is_empty():
				alcance = minf(alcance, _alcance_ate_volumes(ponto, _volumes))
	_ondas_pisao = ONDAS_PISAO.new()
	_ondas_pisao.name = "OndasPisao"
	_ondas_pisao.connect(&"onda_iniciada", _on_onda_pisao_iniciada)
	add_child(_ondas_pisao)
	_ondas_pisao.iniciar(
		self,
		{
			"posicao": ponto,
			"alcance": maxf(1.0, alcance),
			"quantidade": maxi(3, quantidade_ondas_pisao),
			"intervalo": maxf(0.3, intervalo_ondas_pisao),
			"velocidade": maxf(1.0, velocidade_ondas_pisao),
			"espessura": maxf(0.1, espessura_ondas_pisao),
			"aberturas": clampi(aberturas_por_onda_pisao, 1, 6),
			"largura": deg_to_rad(largura_aberturas_pisao_graus),
			"alternancia": deg_to_rad(alternancia_aberturas_pisao_graus),
			"altura": maxf(0.1, altura_dano_ondas_pisao),
			"distorcao": maxf(0.0, forca_distorcao_ondas_pisao),
			"contorno": clampf(intensidade_contorno_ondas_pisao, 0.0, 1.0),
			"cor_contorno": cor_contorno_ondas_pisao,
			"dano": (dano + bonus_base_fase_2) * multiplicador_pisao,
			"volumes": volumes,
			"combate": _volumes
		}
	)
	_janela_dano_testada = true
	_motivo_sem_dano = "ONDAS_SEM_ACERTO"
	_log(
		(
			"[PISAO] ondas=%d | alcance=%.2f | intervalo=%.2f"
			% [maxi(3, quantidade_ondas_pisao), alcance, intervalo_ondas_pisao]
		)
	)


func _volumes_piso_pisao() -> Array[Dictionary]:
	# Ajustes da chuva nao encolhem o Pisao. Ele usa o piso principal da sala.
	if is_instance_valid(_sala_configurada):
		var piso: CollisionShape3D = (
			_sala_configurada.get_node_or_null("Collision/Floor/CollisionShape3D")
			as CollisionShape3D
		)
		if (
			is_instance_valid(piso)
			and (
				piso.shape is BoxShape3D
				or piso.shape is CylinderShape3D
				or piso.shape is SphereShape3D
				or piso.shape is CapsuleShape3D
			)
		):
			var t: Transform3D = piso.global_transform
			return [
				{
					"forma": piso.shape,
					"inversa": t.affine_inverse(),
					"escala": minf(t.basis.x.length(), t.basis.z.length())
				}
			]
	return _volumes


func _alcance_ate_volumes(ponto: Vector3, volumes: Array[Dictionary]) -> float:
	var alcance: float = 0.0
	for volume in volumes:
		var forma: Shape3D = volume["forma"] as Shape3D
		var t: Transform3D = (volume["inversa"] as Transform3D).affine_inverse()
		if forma is BoxShape3D:
			for x in [-0.5, 0.5]:
				for z in [-0.5, 0.5]:
					var canto: Vector3 = t * Vector3(x * forma.size.x, 0.0, z * forma.size.z)
					alcance = maxf(alcance, _distancia_horizontal(ponto, canto))
		else:
			var raio: float = (
				float(forma.get("radius")) * maxf(t.basis.x.length(), t.basis.z.length())
			)
			alcance = maxf(alcance, _distancia_horizontal(ponto, t.origin) + raio)
	return alcance


func _receber_dano_onda_pisao(valor: float, indice: int) -> bool:
	if morto or not is_inside_tree() or not _alvo_valido() or valor <= 0.0:
		return false
	if player.get("invulneravel") == true or player.get("esquivando") == true:
		return false
	if not player.has_method("receive_damage"):
		return false
	_atingiu = true
	_espera_dano_contato = maxf(0.05, intervalo_dano_contato)
	_aplicar_dano_player_com_audio(player, valor)
	if diagnosticar_golpes:
		print("[TOURO][ONDA] indice=%d | dano=%.2f" % [indice, valor])
	return true


func _limpar_ondas_pisao() -> void:
	if is_instance_valid(_ondas_pisao):
		_ondas_pisao.encerrar()
		_ondas_pisao.queue_free()
	_ondas_pisao = null


func _preparar_corrida() -> void:
	var direcao: Vector3 = player.global_position - global_position
	direcao.y = 0.0
	if direcao.length_squared() < 0.0001:
		_ficar_parado()
		return
	_limpar_chuva_tomates()
	_fase_sequencia = fase
	_sequencia_ativa = (ativar_sequencia_fase_1 if fase == 1 else ativar_sequencia_fase_2)
	_avanco_atual = 0
	_total_avancos = (
		maxi(1, quantidade_avancos_fase_1 if fase == 1 else quantidade_avancos_fase_2)
		if _sequencia_ativa
		else 0
	)
	if fase == 2:
		_ataques_fase_2 = 0
	_log(
		(
			"[SEQUENCIA] inicio | fase=%d | avancos=%d | chuva_continua=%s"
			% [_fase_sequencia, _total_avancos, ativar_tomates and _fase_sequencia == 2]
		)
	)
	_pulo_pendente = false
	_preparar_alinhamento(direcao, Estado.CORRIDA)


func _preparar_alinhamento(direcao: Vector3, proxima_acao: Estado) -> void:
	_acao_apos_virada = proxima_acao
	_virar_de = global_rotation.y
	_virar_para = atan2(-direcao.x, -direcao.z)
	var diferenca: float = wrapf(_virar_para - _virar_de, -PI, PI)
	if absf(diferenca) <= deg_to_rad(tolerancia_angulo_graus):
		global_rotation.y = _virar_para
		_concluir_alinhamento()
		return
	var animacao: StringName = animacao_virar_1 if diferenca > 0.0 else animacao_virar_2
	# O sentido vem da curva importada, nao do nome do arquivo.
	for candidata in [animacao, animacao_virar_1, animacao_virar_2]:
		var curva: Dictionary = _curvas_virada.get(candidata, {})
		if not curva.is_empty() and signf(float(curva["total"])) == signf(diferenca):
			animacao = candidata
			break
	_iniciar_acao(
		Estado.VIRANDO, animacao, 0.6, velocidade_animacao_virada * _multiplicador_velocidade()
	)
	var curva: Dictionary = _curvas_virada.get(animacao, {})
	if curva.is_empty() or signf(float(curva["total"])) != signf(diferenca):
		return
	_curva_virada = curva
	_transform_modelo_virada = model.transform
	# Um clipe de 177 graus tambem pode completar uma virada de 180 graus,
	# distribuindo os poucos graus restantes durante todo o movimento.
	_escala_giro_virada = maxf(1.0, absf(diferenca / float(curva["total"])))
	_tempo_fim_virada = _instante_para_giro(curva["pontos"], diferenca / _escala_giro_virada)
	_duracao = _tempo_fim_virada
	_log(
		(
			"[VIRADA] animacao=%s | angulo=%.2f | corte=%.3f s | duracao=%.3f s"
			% [
				animacao,
				rad_to_deg(diferenca),
				_tempo_fim_virada,
				animation_player.current_animation_length
			]
		)
	)


func _concluir_alinhamento() -> void:
	var proxima: Estado = _acao_apos_virada
	_acao_apos_virada = Estado.CORRIDA
	if proxima == Estado.CHIFRADA:
		_iniciar_acao(
			Estado.CHIFRADA, animacao_chifrada, fim_dano_curto + 0.1, _multiplicador_velocidade()
		)
	else:
		_iniciar_corrida()


func _iniciar_corrida() -> void:
	if _sequencia_ativa:
		_avanco_atual += 1
	velocity.x = 0.0
	velocity.z = 0.0
	_corrida_bateu_parede = false
	_fim_avanco_pendente = false
	_tempo_avanco_final = 0.0
	_restaurar_colisao_corrida()
	_atualizar_hitbox_corrida()
	# Direcao fixada antes do wind-up: nao acompanha o jogador no avanco.
	_direcao_corrida = -global_basis.z.normalized()
	_direcao_corrida.y = 0.0
	_direcao_corrida = _direcao_corrida.normalized()
	_configurar_sonda_corrida()
	# Mantem os valores da fase em que a sequencia comecou.
	_fase_corrida = _fase_sequencia if _sequencia_ativa else fase
	var animacao: StringName = (
		animacao_impacto_final if _ultimo_avanco_da_sequencia() else animacao_corrida
	)
	_iniciar_acao(Estado.CORRIDA, animacao, fim_recuperacao_corrida)
	_duracao = fim_recuperacao_corrida
	if _ultimo_avanco_da_sequencia():
		_limite_animacao_avanco_final = maxf(inicio_avanco + 0.001, instante_impacto_final)
		if animation_player != null and _animacoes.has(animacao):
			_limite_animacao_avanco_final = minf(
				_limite_animacao_avanco_final,
				maxf(
					inicio_avanco + 0.001,
					animation_player.get_animation(_animacoes[animacao]).length
				)
			)
	if _sequencia_ativa and _avanco_atual > 1:
		# A abertura completa so toca no primeiro avanco. Sincroniza o
		# relogio do golpe com a pose, preservando inicio de movimento/dano.
		var inicio: float = clampf(inicio_animacao_avancos_seguintes, 0.0, inicio_avanco)
		if animation_player != null and _animacoes.has(animacao):
			inicio = minf(
				inicio,
				maxf(0.0, animation_player.get_animation(_animacoes[animacao]).length - 0.001)
			)
			animation_player.seek(inicio, true)
			_avancar_animacao_ancorada(0.0)
		_tempo = inicio
		_anterior = inicio
	if _sequencia_ativa:
		_log("[SEQUENCIA] avanco %d/%d | animacao=%s" % [_avanco_atual, _total_avancos, animacao])
		_iniciar_chuva_tomates()
	# Emite depois do seek: os avancos seguintes pulam a abertura da animacao.
	_emitir_evento_audio_touro(
		&"corrida",
		{
			"primeiro": not _sequencia_ativa or _avanco_atual == 1,
			"ultimo": _ultimo_avanco_da_sequencia(),
			"inicio": _tempo,
			"impacto_animacao": maxf(0.001, instante_impacto_final),
			"ritmo": _ritmo
		}
	)


func _ultimo_avanco_da_sequencia() -> bool:
	return _sequencia_ativa and _avanco_atual >= _total_avancos


func _iniciar_chuva_tomates() -> void:
	if _fase_sequencia != 2 or not ativar_tomates or maximo_tomates_ativos <= 0:
		return
	if _chuva_tomates_ativa or get_world_3d() == null:
		return
	if not is_instance_valid(_chuva_tomates):
		var pai: Node = _sala_configurada if is_instance_valid(_sala_configurada) else get_parent()
		if pai == null:
			return
		_chuva_tomates = Node3D.new()
		_chuva_tomates.name = "ChuvaTomatesTouro"
		pai.add_child(_chuva_tomates)
		_chuva_tomates.top_level = true
		_chuva_tomates.global_transform = Transform3D.IDENTITY
	_chuva_tomates_ativa = true
	_tempo_proximo_tomate = 0.0


func _processar_chuva_tomates(delta: float) -> void:
	if not _chuva_tomates_ativa:
		return
	if not is_instance_valid(_chuva_tomates) or not _alvo_valido() or get_world_3d() == null:
		_limpar_chuva_tomates()
		return
	if estado != Estado.CORRIDA or not ativar_tomates or maximo_tomates_ativos <= 0:
		return
	var intervalo: float = maxf(0.005, intervalo_entre_tomates)
	_tempo_proximo_tomate -= delta
	var criados_frame: int = 0
	while _tempo_proximo_tomate <= 0.0 and criados_frame < 32:
		_tempo_proximo_tomate += intervalo
		if _chuva_tomates.get_child_count() >= maximo_tomates_ativos:
			# Aguarda liberar espaco sem acumular uma rajada para depois.
			_tempo_proximo_tomate = intervalo
			break
		var ponto: Dictionary = _sortear_ponto_tomate()
		if ponto.is_empty():
			_tempo_proximo_tomate = maxf(intervalo, 0.05)
			break
		var tomate: Node3D = TOMATE.new()
		tomate.connect(&"impactou", _on_tomate_impactou)
		tomate.connect(&"caindo", _on_tomate_caindo)
		_chuva_tomates.add_child(tomate)
		tomate.call(
			"iniciar",
			self,
			{
				"posicao": ponto["posicao"],
				"normal": ponto["normal"],
				"raio": maxf(0.1, raio_impacto_tomate),
				"dano": maxf(0.0, dano_tomate),
				"aviso": maxf(0.2, aviso_tomate),
				"altura": maxf(1.0, altura_tomates)
			}
		)
		_total_tomates_criados += 1
		criados_frame += 1
	if _tempo_proximo_tomate <= 0.0:
		_tempo_proximo_tomate = intervalo


func _limites_chuva_tomates(volumes: Array[Dictionary]) -> Rect2:
	var limites: Rect2
	var primeiro: bool = true
	for volume in volumes:
		var forma: Shape3D = volume["forma"] as Shape3D
		var metade: Vector3 = (
			(forma as BoxShape3D).size * 0.5
			if forma is BoxShape3D
			else Vector3.ONE * float(forma.get("radius"))
		)
		var transformacao: Transform3D = (volume["inversa"] as Transform3D).affine_inverse()
		var caixa: AABB = transformacao * AABB(-metade, metade * 2.0)
		var retangulo: Rect2 = Rect2(
			Vector2(caixa.position.x, caixa.position.z), Vector2(caixa.size.x, caixa.size.z)
		)
		limites = retangulo if primeiro else limites.merge(retangulo)
		primeiro = false
	return limites


func _preparar_consultas_tomate(raio: float, mascara: int) -> void:
	if _consulta_raio_piso_tomate == null:
		_consulta_raio_piso_tomate = PhysicsRayQueryParameters3D.new()

	if _consulta_raio_borda_tomate == null:
		_consulta_raio_borda_tomate = PhysicsRayQueryParameters3D.new()

	if _forma_area_tomate == null:
		_forma_area_tomate = BoxShape3D.new()

	if _consulta_forma_tomate == null:
		_consulta_forma_tomate = PhysicsShapeQueryParameters3D.new()
		_consulta_forma_tomate.shape = _forma_area_tomate

	# Atualiza o tamanho apenas quando o raio muda.
	if not is_equal_approx(_raio_forma_area_tomate, raio):
		_forma_area_tomate.size = Vector3(
			raio * 2.0,
			0.8,
			raio * 2.0
		)
		_raio_forma_area_tomate = raio

	# Reutiliza a lista de corpos ignorados.
	_exclusoes_consulta_tomate.clear()
	_exclusoes_consulta_tomate.append(get_rid())

	if is_instance_valid(player):
		_exclusoes_consulta_tomate.append(player.get_rid())

	_consulta_raio_piso_tomate.collision_mask = mascara
	_consulta_raio_piso_tomate.exclude = _exclusoes_consulta_tomate

	_consulta_raio_borda_tomate.collision_mask = mascara
	_consulta_raio_borda_tomate.exclude = _exclusoes_consulta_tomate

	_consulta_forma_tomate.collision_mask = mascara
	_consulta_forma_tomate.exclude = _exclusoes_consulta_tomate

func _sortear_ponto_tomate() -> Dictionary:
	if get_world_3d() == null:
		return {}
	var raio: float = maxf(0.1, raio_impacto_tomate)
	var margem: float = maxf(0.15, margem_queda_tomates)
	var mascara_consulta: int = collision_mask | camadas_mundo

	_preparar_consultas_tomate(raio, mascara_consulta)

	var espaco: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state

	# Primeira verificação do chão.
	_consulta_raio_piso_tomate.from = global_position + Vector3.UP * 2.0
	_consulta_raio_piso_tomate.to = global_position - Vector3.UP * 6.0

	var referencia: Dictionary = espaco.intersect_ray(
		_consulta_raio_piso_tomate
	)

	var altura_chao: float = (
		(referencia["position"] as Vector3).y
		if not referencia.is_empty()
		else _posicao_inicial.y
	)
	var volumes: Array[Dictionary] = (
		_volumes_queda_tomates if not _volumes_queda_tomates.is_empty() else _volumes
	)
	var limites: Rect2 = _limites_chuva_tomates(volumes)
	if not _volumes_queda_tomates.is_empty() and not _volumes.is_empty():
		limites = limites.intersection(_limites_chuva_tomates(_volumes))
	if not volumes.is_empty():
		limites = limites.grow(-(raio + margem))
		if limites.size.x <= 0.0 or limites.size.y <= 0.0:
			return {}
	for tentativa in range(100):
		var candidato: Vector3
		if volumes.is_empty():
			var angulo: float = randf() * TAU
			var alcance: float = alcance_deteccao - raio - margem
			if alcance <= 0.0:
				return {}
			var distancia: float = sqrt(randf()) * alcance
			candidato = _centro + Vector3(cos(angulo), 0.0, sin(angulo)) * distancia
		else:
			candidato = (Vector3(
				randf_range(limites.position.x, limites.end.x),
				altura_chao,
				randf_range(limites.position.y, limites.end.y)
			))
		if not EFEITOS_PLAYER.ponto_dentro(candidato, volumes, raio + margem):
			continue
		if not EFEITOS_PLAYER.ponto_dentro(candidato, _volumes, raio + margem):
			continue
		_consulta_raio_piso_tomate.from = Vector3(
			candidato.x,
			altura_chao + 2.0,
			candidato.z
		)

		_consulta_raio_piso_tomate.to = Vector3(
			candidato.x,
			altura_chao - 6.0,
			candidato.z
		)

		var chao: Dictionary = espaco.intersect_ray(
			_consulta_raio_piso_tomate
		)
		if chao.is_empty() or (chao["normal"] as Vector3).y < 0.85:
			continue
		var posicao: Vector3 = chao["position"]
		if absf(posicao.y - altura_chao) > 0.75:
			continue
		# O centro no piso nao basta: confere tambem a borda do impacto.
		var borda_no_chao: bool = true
		for indice in range(8):
			var angulo: float = TAU * indice / 8.0
			var borda: Vector3 = posicao + Vector3(cos(angulo), 0.0, sin(angulo)) * raio
			_consulta_raio_borda_tomate.from = borda + Vector3.UP * 0.75
			_consulta_raio_borda_tomate.to = borda - Vector3.UP * 0.75

			var piso_borda: Dictionary = espaco.intersect_ray(
				_consulta_raio_borda_tomate
			)
			if (
				piso_borda.is_empty()
				or (piso_borda["normal"] as Vector3).y < 0.85
				or absf((piso_borda["position"] as Vector3).y - posicao.y) > 0.25
			):
				borda_no_chao = false
				break
		if not borda_no_chao:
			continue
		_consulta_forma_tomate.transform = Transform3D(
			Basis.IDENTITY,
			posicao + Vector3.UP * 0.5
		)

		if not espaco.intersect_shape(_consulta_forma_tomate, 1).is_empty():
			continue
		return {"posicao": posicao, "normal": chao["normal"]}
	return {}


func _receber_impacto_tomate(ponto: Vector3, raio: float, valor: float) -> bool:
	if morto or not is_inside_tree() or get_world_3d() == null or not _alvo_valido():
		return false
	if _espera_dano_tomates > 0.0 or valor <= 0.0:
		return false
	if player.get("invulneravel") == true or player.get("esquivando") == true:
		return false
	if not player.has_method("receive_damage"):
		return false
	var forma: CylinderShape3D = CylinderShape3D.new()
	forma.radius = raio
	forma.height = 0.5
	var consulta: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	consulta.shape = forma
	consulta.transform = Transform3D(Basis.IDENTITY, ponto + Vector3.UP * 0.25)
	consulta.collision_mask = 4294967295
	consulta.collide_with_areas = true
	consulta.exclude = [get_rid()]
	var contato: bool = false
	for resultado in get_world_3d().direct_space_state.intersect_shape(consulta, 64):
		if _contato_pertence_ao_player(resultado.get("collider") as Node):
			contato = true
			break
	if not contato:
		return false
	_espera_dano_tomates = maxf(0.0, intervalo_dano_tomates)
	_espera_dano_contato = maxf(0.05, intervalo_dano_contato)
	var alvo: CharacterBody3D = player
	_aplicar_dano_player_com_audio(alvo, valor)
	if diagnosticar_golpes:
		print("[TOURO][TOMATE] dano=%.2f | ponto=%s" % [valor, ponto])
	return true


func _limpar_chuva_tomates() -> void:
	_chuva_tomates_ativa = false
	_tempo_proximo_tomate = 0.0
	if _total_tomates_criados > 0:
		_log("[TOMATE] chuva encerrada | total_criados=%d" % _total_tomates_criados)
	_total_tomates_criados = 0
	if is_instance_valid(_chuva_tomates):
		# Interrompe imediatamente o dano; queue_free termina a remocao no frame.
		for tomate in _chuva_tomates.get_children():
			tomate.set_physics_process(false)
		_chuva_tomates.queue_free()
	_chuva_tomates = null


func _proximo_avanco_da_sequencia() -> void:
	if not _sequencia_ativa:
		return
	if not _alvo_valido():
		_iniciar_acao(Estado.DORMINDO, animacao_idle, 0.0)
		return
	if _ultimo_avanco_da_sequencia():
		# Em um cenario aberto, sem parede nem limite de arena, encerra a
		# tentativa pelo tempo maximo; nao inventa uma colisao com parede.
		_log("[SEQUENCIA] ultimo avanco sem parede; retornando ao centro.")
		_iniciar_pulo()
		return
	var direcao: Vector3 = player.global_position - global_position
	direcao.y = 0.0
	if direcao.length_squared() > 0.0001:
		global_rotation.y = atan2(-direcao.x, -direcao.z)
	# Recalcula a mira somente aqui. Dentro de cada avanco, segue reto.
	_iniciar_corrida()


func _iniciar_impacto_final(impacto: Dictionary) -> void:
	# Os ultimos avisos ainda podem concluir durante a reacao da parede.
	_chuva_tomates_ativa = false
	_corrida_bateu_parede = true
	_iniciar_acao(Estado.IMPACTO_FINAL, animacao_impacto_final, 0.0)
	var inicio: float = clampf(instante_impacto_final, 0.0, maxf(0.0, _duracao - 0.001))
	_tempo = inicio
	_anterior = inicio
	if animation_player != null and _animacoes.has(animacao_impacto_final):
		animation_player.clear_queue()
		animation_player.seek(inicio, true)
		_avancar_animacao_ancorada(0.0)
	# O limite virtual da arena pode encerrar a corrida, mas nao e uma parede.
	if str(impacto.get("corpo", "")) != "limite_da_arena":
		_emitir_evento_audio_touro(&"parede_impacto")
	_log(
		(
			"[SEQUENCIA] parede=%s | impacto final em %.2f s | restante=%.2f s"
			% [impacto.get("corpo", "colisor_fisico"), inicio, maxf(0.0, _duracao - inicio)]
		)
	)


func _iniciar_atordoamento() -> void:
	_limpar_chuva_tomates()
	_iniciar_acao(Estado.ATORDOADO, animacao_stun, 0.0)
	if _duracao <= 0.001:
		_duracao = 8.0
	var duracao_real: float = _duracao
	if duracao_stun_touro > 0.0:
		duracao_real = maxf(0.05, duracao_stun_touro)
		_ritmo = _duracao / duracao_real
	if animation_player != null:
		animation_player.clear_queue()
		animation_player.speed_scale = _ritmo
	_log(
		(
			"[SEQUENCIA] stunnado completo por %.2f s reais (%.2fx); depois, salto ao centro."
			% [duracao_real, _ritmo]
		)
	)


func _iniciar_pulo(destino: Vector3 = Vector3.ZERO, preparar_rochas: bool = false) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	_pulo_pendente = false
	_iniciar_acao(
		Estado.PULANDO,
		animacao_pulo,
		instante_saida_pulo + duracao_voo_pulo + 0.1,
		_multiplicador_velocidade()
	)
	_destino_pulo = destino if preparar_rochas else _centro
	_pulo_prepara_rochas = preparar_rochas
	_pulou = false
	_pousou = false
	_tempo_voo = 0.0
	_emitir_evento_audio_touro(
		&"pulo_preparacao", {"tempo_saida": maxf(0.001, instante_saida_pulo / _ritmo)}
	)
	if preparar_rochas:
		_log("[ROCHAS] salto de afastamento | destino=%s" % _destino_pulo)


func _processar_virada(delta: float) -> void:
	if not _curva_virada.is_empty():
		var giro: float = _giro_na_curva(_curva_virada["pontos"], _tempo)
		global_rotation.y = _virar_de + giro * _escala_giro_virada
		# Os ossos ja giram o visual. Converte esse giro em rotacao do corpo
		# sem soma-lo duas vezes; preserva escala, posicao e poses das pernas.
		var transformacao: Transform3D = _transform_modelo_virada
		transformacao.basis = Basis(Vector3.UP, -giro) * transformacao.basis
		model.transform = transformacao
		if _tempo >= _tempo_fim_virada - 0.00001:
			global_rotation.y = _virar_para
			_log("[VIRADA] corte aplicado em %.3f s; direcao alinhada." % _tempo)
			_concluir_alinhamento()
		return
	var passo: float = deg_to_rad(velocidade_virada_graus) * _ritmo * delta
	global_rotation.y = rotate_toward(global_rotation.y, _virar_para, passo)
	var restante: float = absf(angle_difference(global_rotation.y, _virar_para))
	if restante <= deg_to_rad(precisao_fim_virada_graus):
		global_rotation.y = _virar_para
		_concluir_alinhamento()


func _processar_corrida(delta: float) -> void:
	var trecho: float = maxf(0.0, minf(_tempo, fim_avanco) - maxf(_anterior, inicio_avanco))
	if _ultimo_avanco_da_sequencia():
		trecho = maxf(0.0, delta - maxf(0.0, inicio_avanco - _anterior))
		_tempo_avanco_final += trecho
	if trecho > 0.0 and not _corrida_bateu_parede:
		_permitir_passagem_corrida()
		var corrida: float = velocidade_corrida_fase_2 if _fase_corrida == 2 else velocidade_corrida
		var horizontal: Vector3 = _direcao_corrida * corrida * trecho / delta
		velocity.x = horizontal.x
		velocity.z = horizontal.z
	_tentar_contato_corrida()
	if _sequencia_ativa:
		_fim_avanco_pendente = (
			_tempo_avanco_final >= limite_tempo_ultimo_avanco
			if _ultimo_avanco_da_sequencia()
			else _tempo >= fim_avanco
		)
		return
	if (
		(_atingiu and not _corrida_bateu_parede and _tempo >= fim_dano_corrida)
		or _tempo >= _duracao
	):
		_pulo_pendente = true
		_ficar_parado()


func _tentar_contato_corrida() -> void:
	if _corrida_bateu_parede:
		return
	# Inclui o avanco mesmo se a cena ainda salvar o antigo inicio em 3.40.
	var inicio: float = minf(inicio_avanco, inicio_dano_corrida)
	var fim: float = maxf(fim_avanco, fim_dano_corrida)
	if _na_janela(inicio, fim):
		_tentar_golpe("Hitbox_Corrida", multiplicador_corrida)


func _permitir_passagem_corrida() -> void:
	if not is_instance_valid(player):
		return
	if _corpo_ignorado_corrida == player:
		# A esquiva do jogador pode ter criado a exceção antes desta corrida.
		# Se ela terminar no meio do avanço, a corrida precisa manter a sua.
		if not get_collision_exceptions().has(player):
			add_collision_exception_with(player)
			_excecao_corrida_adicionada = true
		return
	_restaurar_colisao_corrida(true)
	_corpo_ignorado_corrida = player
	_excecao_corrida_adicionada = not get_collision_exceptions().has(player)
	if _excecao_corrida_adicionada:
		# Mantem piso/parede nas mesmas camadas. A consulta de dano continua ativa.
		add_collision_exception_with(player)


func _restaurar_colisao_corrida(forcar: bool = false) -> void:
	if not _excecao_corrida_adicionada or not is_instance_valid(_corpo_ignorado_corrida):
		_corpo_ignorado_corrida = null
		_excecao_corrida_adicionada = false
		return
	# Evita restaurar corpos ainda sobrepostos, por exemplo durante uma esquiva.
	if not forcar and _sobreposto_ao_player_corrida():
		return
	remove_collision_exception_with(_corpo_ignorado_corrida)
	_corpo_ignorado_corrida = null
	_excecao_corrida_adicionada = false


func _sobreposto_ao_player_corrida() -> bool:
	return _corpo_encosta_player(_corpo_ignorado_corrida)


func _limites_caixas_corpo() -> AABB:
	# Caixa envolvente conservadora: so descarta contatos impossiveis.
	# Se o corpo ganhar uma forma diferente de BoxShape3D, mantem a consulta exata.
	var limites: AABB
	for dono in get_shape_owners():
		if is_shape_owner_disabled(dono):
			continue
		var t: Transform3D = global_transform * shape_owner_get_transform(dono)
		for indice in range(shape_owner_get_shape_count(dono)):
			var forma := shape_owner_get_shape(dono, indice) as BoxShape3D
			if forma == null:
				return AABB()
			var caixa: AABB = t * AABB(-forma.size * 0.5, forma.size)
			limites = limites.merge(caixa) if limites.has_volume() else caixa
	return limites


func _corpo_encosta_player(alvo: CharacterBody3D) -> bool:
	if not is_inside_tree() or get_world_3d() == null:
		return false
	if not is_instance_valid(alvo) or not alvo.is_inside_tree():
		return false
	var limites: AABB = _limites_caixas_corpo()
	var pode_descartar: bool = limites.has_volume()
	# A folga cobre a margem da consulta e o contato nas bordas.
	limites = limites.grow(0.1)
	var espaco: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if espaco == null:
		return false
	var consulta: PhysicsShapeQueryParameters3D = _consulta_contato
	consulta.collision_mask = collision_layer
	consulta.margin = 0.02
	consulta.exclude = [alvo.get_rid()]
	for dono in alvo.get_shape_owners():
		if alvo.is_shape_owner_disabled(dono):
			continue
		var t: Transform3D = alvo.global_transform * alvo.shape_owner_get_transform(dono)
		for indice in range(alvo.shape_owner_get_shape_count(dono)):
			var forma: Shape3D = alvo.shape_owner_get_shape(dono, indice)
			if pode_descartar and forma is BoxShape3D:
				var caixa: BoxShape3D = forma as BoxShape3D
				if not limites.intersects(t * AABB(-caixa.size * 0.5, caixa.size)):
					continue
			consulta.shape = forma
			consulta.transform = t
			for contato in espaco.intersect_shape(consulta, 64):
				if contato.get("collider") == self:
					return true
	return false


func _processar_dano_contato() -> void:
	if (
		not ativar_dano_contato
		or morto
		or _em_cutscene_entrada()
		or not is_inside_tree()
		or _espera_dano_contato > 0.0
		or dano_contato <= 0.0
		or not _alvo_valido()
	):
		return
	if player.get("invulneravel") == true or player.get("esquivando") == true:
		return
	if not player.has_method("receive_damage") or not _corpo_encosta_player(player):
		return
	if (
		estado == Estado.CORRIDA
		and not _corrida_bateu_parede
		and _tempo >= minf(inicio_avanco, inicio_dano_corrida)
		and _tempo <= maxf(fim_avanco, fim_dano_corrida)
	):
		# Um contato do corpo durante o avanco pertence a propria Corrida,
		# mesmo se a consulta da hitbox ainda nao enxergou esse contato.
		_contato_do_golpe = String(player.get_path())
		_tentar_golpe("Hitbox_Corrida", multiplicador_corrida, true)
		return
	# Consulta somente os corpos fisicos, que usam o CollisionShape3D normal;
	# Hurtbox, arma e areas de ataque nao aumentam o alcance deste dano.
	var alvo: CharacterBody3D = player
	_espera_dano_contato = maxf(0.05, intervalo_dano_contato)
	var antes: float = _consultar_vida_player(alvo)
	_aplicar_dano_player_com_audio(alvo, dano_contato, &"dano_contato")
	if diagnosticar_golpes:
		print(
			(
				"[TOURO][CONTATO] dano=%.2f | vida_antes=%.2f | vida_depois=%.2f"
				% [dano_contato, antes, _consultar_vida_player(alvo)]
			)
		)


func _exit_tree() -> void:
	_limpar_rochas()
	_limpar_ondas_pisao()
	_limpar_chuva_tomates()
	_restaurar_colisao_corrida(true)


func _processar_pulo(delta: float) -> void:
	if not _pulou and _tempo >= instante_saida_pulo:
		_pulou = true
		var tempo_real: float = maxf(0.2, duracao_voo_pulo / _ritmo)
		var deslocamento: Vector3 = _destino_pulo - global_position
		_velocidade_pulo = Vector3(deslocamento.x, 0.0, deslocamento.z) / tempo_real
		velocity.y = -get_gravity().y * tempo_real * 0.5 + deslocamento.y / tempo_real
		_emitir_evento_audio_touro(&"pulo_saida", {"tempo_voo": tempo_real})
	if _pulou and not _pousou:
		_tempo_voo += delta
		velocity.x = _velocidade_pulo.x
		velocity.z = _velocidade_pulo.z
		if (
			_distancia_horizontal(global_position, _destino_pulo)
			<= _velocidade_pulo.length() * delta
		):
			velocity.x = (_destino_pulo.x - global_position.x) / delta
			velocity.z = (_destino_pulo.z - global_position.z) / delta
			_velocidade_pulo = Vector3.ZERO
	# Termina no pouso, sem esperar a sobra da animacao de reposicionamento.
	if _pousou or (_pulou and _tempo_voo > 4.0):
		velocity.x = 0.0
		velocity.z = 0.0
		if _pousou and _pulo_prepara_rochas and _alvo_valido():
			# Alinha com a posicao atual do Sonata; nao encadeia outro salto.
			_preparar_chifrada_rochas(false)
		else:
			_ficar_parado()


func _iniciar_rugido() -> void:
	_abertura_usada = true
	_iniciar_acao(
		Estado.RUGIDO, animacao_rugido, instante_rugido + 0.2, _multiplicador_velocidade()
	)


func _aplicar_rugido() -> void:
	if not _alvo_valido():
		return
	var global: Node = get_node_or_null("/root/Global")
	var folego: float = 1000000.0
	if global != null:
		var save: Variant = global.get("save_data")
		if save is Dictionary:
			folego = float(save.get("player", {}).get("municao", {}).get("atual", folego))
	if player.has_method("carcereiro_receber_grito"):
		player.call(
			"carcereiro_receber_grito", folego, fator_lentidao_rugido, duracao_lentidao_rugido
		)
	else:
		if player.has_method("lose_breath"):
			player.call("lose_breath", folego)
		if player.has_method("carcereiro_aplicar_lentidao"):
			player.call(
				"carcereiro_aplicar_lentidao", fator_lentidao_rugido, duracao_lentidao_rugido
			)


func _na_janela(inicio: float, fim: float) -> bool:
	return not _atingiu and _tempo >= inicio and _anterior <= fim


func _player_na_hitbox(nome: String) -> bool:
	if not _alvo_valido() or get_world_3d() == null:
		return false
	var area: Area3D = get_node_or_null(nome) as Area3D
	if area == null:
		return false
	var espaco: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if espaco == null:
		return false
	var consulta: PhysicsShapeQueryParameters3D = _consulta_golpe
	# O corpo fisico e a Hurtbox podem usar camadas diferentes.
	consulta.collision_mask = 4294967295
	consulta.collide_with_bodies = true
	consulta.collide_with_areas = true
	consulta.exclude = [get_rid()]
	for filho in area.get_children():
		var forma: CollisionShape3D = filho as CollisionShape3D
		if forma == null or forma.disabled or forma.shape == null:
			continue
		consulta.shape = forma.shape
		consulta.transform = forma.global_transform
		for contato in espaco.intersect_shape(consulta, 64):
			var atingido: Node = contato.get("collider") as Node
			if _contato_pertence_ao_player(atingido):
				_contato_do_golpe = String(atingido.get_path())
				return true
	return false


func _contato_pertence_ao_player(atingido: Node) -> bool:
	if atingido == null or not is_instance_valid(player):
		return false
	if atingido == player:
		return true
	if not atingido is Area3D:
		return false
	var eh_hurtbox: bool = (
		String(atingido.name).to_lower().contains("hurtbox") or atingido.is_in_group("hurtbox")
	)
	if not eh_hurtbox:
		return false
	# Nao confunde a arma do Sonata, nem a Hurtbox de outro inimigo, com o alvo.
	return player.is_ancestor_of(atingido) or atingido.get_meta("owner", null) == player


func _tentar_golpe(hitbox: String, multiplicador: float, contato_corpo: bool = false) -> void:
	if _atingiu:
		return
	_janela_dano_testada = true
	if not contato_corpo and not _player_na_hitbox(hitbox):
		_motivo_sem_dano = "SEM_CONTATO_COM_CORPO_OU_HURTBOX"
		return
	if player.get("invulneravel") == true or player.get("esquivando") == true:
		_motivo_sem_dano = "PLAYER_INVULNERAVEL_OU_ESQUIVANDO"
		return
	if not player.has_method("receive_damage"):
		_motivo_sem_dano = "PLAYER_SEM_RECEIVE_DAMAGE"
		return
	_atingiu = true
	var alvo: CharacterBody3D = player
	var valor: float = (dano + (bonus_base_fase_2 if fase == 2 else 0.0)) * multiplicador
	var direcao: Vector3 = global_basis.z.normalized()
	var velocidade: float = 0.0
	var duracao: float = 0.0
	var stun: float = 0.0
	var vertical: float = 0.0
	match estado:
		Estado.CHIFRADA:
			var parede: Dictionary = _parede_mais_proxima(alvo)
			direcao = parede.get("direcao", (alvo.global_position - global_position).normalized())
			velocidade = velocidade_arremesso_chifrada
			duracao = float(parede.get("distancia", 4.0)) / maxf(0.1, velocidade) + 0.1
			stun = atordoamento_chifrada
		Estado.COICE:
			velocidade = velocidade_empurrao_coice
			duracao = duracao_empurrao_coice
		Estado.CORRIDA:
			# A Corrida tem bonus proprio: 20 -> 35. Os outros golpes usam base 25.
			valor = (
				dano * multiplicador_corrida
				+ (bonus_dano_corrida_fase_2 if _fase_corrida == 2 else 0.0)
			)
			if _fase_corrida == 2:
				vertical = impulso_vertical_corrida_fase_2
			else:
				direcao = Vector3(-_direcao_corrida.z, 0.0, _direcao_corrida.x)
				if direcao.dot(alvo.global_position - global_position) < 0.0:
					direcao = -direcao
				velocidade = velocidade_empurrao_corrida
				duracao = duracao_empurrao_corrida
	var vida_antes: float = _consultar_vida_player(alvo)
	# Um golpe que acertou adia o contato corporal, evitando dois danos no
	# mesmo frame quando a Corrida atravessa o corpo do Sonata.
	_espera_dano_contato = maxf(0.05, intervalo_dano_contato)
	var som_acerto: StringName = &""
	match estado:
		Estado.CHIFRADA:
			som_acerto = &"chifrada_acerto"
		Estado.COICE:
			som_acerto = &"coice_acerto"
		Estado.CORRIDA:
			som_acerto = &"corrida_acerto"
	_aplicar_dano_player_com_audio(alvo, valor, som_acerto)
	if diagnosticar_golpes:
		var vida_depois: float = _consultar_vida_player(alvo)
		print(
			(
				"[TOURO][GOLPE] acao=%s | contato=%s | dano_enviado=%.2f | vida_antes=%.2f | vida_depois=%.2f"
				% [Estado.keys()[estado], _contato_do_golpe, valor, vida_antes, vida_depois]
			)
		)
	_log("Acertou %s: %.2f de dano" % [Estado.keys()[estado], valor])
	# receive_damage pode trocar a cena. Nao consultar o mundo depois de uma morte.
	if (
		not is_inside_tree()
		or not is_instance_valid(alvo)
		or not alvo.is_inside_tree()
		or alvo.get("morto") == true
	):
		return
	if velocidade > 0.0 or vertical > 0.0 or stun > 0.0:
		var efeito: Node = alvo.get_node_or_null("EfeitosTouro")
		if efeito == null:
			efeito = EFEITOS_PLAYER.new()
			efeito.name = "EfeitosTouro"
			alvo.add_child(efeito)
		if efeito.has_method("aplicar"):
			efeito.call(
				"aplicar",
				self,
				direcao,
				velocidade,
				duracao,
				stun,
				vertical,
				_volumes,
				collision_mask | camadas_mundo
			)


func _aplicar_dano_player_com_audio(
	alvo: CharacterBody3D, valor: float, tipo_audio: StringName = &""
) -> void:
	# Observa so esta chamada: outro inimigo nao pode disparar o aplauso do Touro.
	var callback := Callable(self, "_on_dano_player_confirmado").bind(tipo_audio)
	if alvo.has_signal(&"dano_recebido") and not alvo.is_connected(&"dano_recebido", callback):
		alvo.connect(&"dano_recebido", callback, CONNECT_ONE_SHOT)
	alvo.call("receive_damage", valor)
	# Se o dano foi bloqueado, o sinal nao veio. Remove o observador pendente.
	if is_instance_valid(alvo) and alvo.is_connected(&"dano_recebido", callback):
		alvo.disconnect(&"dano_recebido", callback)


func _on_dano_player_confirmado(valor: float, tipo_audio: StringName = &"") -> void:
	if valor > 0.0:
		# O Player emite antes de trocar para a tela de morte, inclusive no golpe fatal.
		golpe_acertou_player.emit()
		if tipo_audio != &"":
			_emitir_evento_audio_touro(tipo_audio)


func _consultar_vida_player(alvo: CharacterBody3D) -> float:
	if is_instance_valid(alvo):
		var propria: Variant = alvo.get("vida")
		if propria is int or propria is float:
			return float(propria)
	if not is_inside_tree():
		return -1.0
	var global: Node = get_node_or_null("/root/Global")
	if global != null:
		var save: Variant = global.get("save_data")
		if save is Dictionary:
			return float(save.get("player", {}).get("vida", {}).get("atual", -1.0))
	return -1.0



func _parede_mais_proxima(alvo: CharacterBody3D) -> Dictionary:
	var resultado: Dictionary = {}
	var mundo: World3D = get_world_3d()

	if mundo == null:
		return resultado

	var origem: Vector3 = alvo.global_position + Vector3.UP * 0.7
	var menor: float = INF

	# Reutiliza a mesma consulta durante toda a busca.
	var consulta := PhysicsRayQueryParameters3D.new()
	consulta.collision_mask = collision_mask | camadas_mundo
	consulta.collide_with_bodies = true
	consulta.collide_with_areas = false

	# Lista reutilizada para ignorar os objetos já encontrados.
	var ignorados: Array[RID] = [get_rid(), alvo.get_rid()]
	consulta.exclude = ignorados

	var espaco: PhysicsDirectSpaceState3D = mundo.direct_space_state

	for indice in range(64):
		var angulo: float = TAU * float(indice) / 64.0
		var direcao: Vector3 = Vector3(sin(angulo), 0.0, cos(angulo))

		ignorados.clear()
		ignorados.append(get_rid())
		ignorados.append(alvo.get_rid())
		consulta.exclude = ignorados

		consulta.from = origem
		consulta.to = origem + direcao * alcance_busca_parede

		for tentativa in range(12):
			var contato: Dictionary = espaco.intersect_ray(consulta)

			if contato.is_empty():
				break

			var corpo: Object = contato.get("collider")
			var normal: Vector3 = contato["normal"]

			if corpo is CharacterBody3D or corpo is RigidBody3D or absf(normal.y) > 0.5:
				ignorados.append(contato["rid"])
				consulta.exclude = ignorados
				continue

			var ponto: Vector3 = contato["position"]

			if not EFEITOS_PLAYER.ponto_dentro(ponto, _volumes, -0.5):
				break

			var distancia: float = origem.distance_to(ponto)

			if distancia < menor:
				menor = distancia
				resultado = {
					"direcao": direcao,
					"distancia": distancia
				}

			break

	return resultado

func _bateu_parede() -> bool:
	for indice in range(get_slide_collision_count()):
		var contato: KinematicCollision3D = get_slide_collision(indice)
		if _colisao_bloqueia_corrida(contato):
			return true
	return false

func _parede_a_frente(distancia: float = 0.05) -> bool:
	var contato: KinematicCollision3D = KinematicCollision3D.new()
	if not test_move(
		global_transform, _direcao_corrida * distancia, contato, safe_margin, true, 16
	):
		return false
	return _colisao_bloqueia_corrida(contato)

func _colisao_bloqueia_corrida(contato: KinematicCollision3D) -> bool:
	for indice in range(contato.get_collision_count()):
		var normal: Vector3 = contato.get_normal(indice)
		if (
			absf(normal.y) < 0.5
			and normal.dot(_direcao_corrida) < -0.01
			and not contato.get_collider(indice) is CharacterBody3D
		):
			return true
	return false

func _configurar_sonda_corrida() -> void:
	_sonda_corrida = null
	var area: Area3D = get_node_or_null("Hitbox_Corrida") as Area3D
	if area == null:
		return
	var base: Basis = Basis.looking_at(_direcao_corrida, Vector3.UP)
	var referencial: Transform3D = Transform3D(base, global_position).affine_inverse()
	var limites: AABB
	var encontrou: bool = false
	for filho in area.get_children():
		var forma: CollisionShape3D = filho as CollisionShape3D
		if forma == null or forma.disabled or forma.shape == null:
			continue
		var caixa: AABB = (
			referencial * forma.global_transform * forma.shape.get_debug_mesh().get_aabb()
		)
		limites = limites.merge(caixa) if encontrou else caixa
		encontrou = true
	if not encontrou:
		return
	# Recorta somente a parte enterrada no piso. Escalar uma forma sem mover
	# sua origem pode deixa-la sob o chao; isso nao deve mascarar a parede.
	var base_corpo: float = INF
	for dono in get_shape_owners():
		if is_shape_owner_disabled(dono):
			continue
		for indice in range(shape_owner_get_shape_count(dono)):
			var forma: Shape3D = shape_owner_get_shape(dono, indice)
			var t: Transform3D = referencial * global_transform * shape_owner_get_transform(dono)
			var caixa: AABB = t * forma.get_debug_mesh().get_aabb()
			base_corpo = minf(base_corpo, caixa.position.y)
	if is_finite(base_corpo):
		var fim: Vector3 = limites.end
		limites.position.y = maxf(limites.position.y, base_corpo + 0.04)
		limites.size.y = fim.y - limites.position.y
	if limites.size.y <= 0.01:
		return
	var caixa_sonda: BoxShape3D = BoxShape3D.new()
	caixa_sonda.size = limites.size
	_centro_sonda_corrida = limites.get_center()
	_sonda_corrida = PhysicsShapeQueryParameters3D.new()
	_sonda_corrida.shape = caixa_sonda
	_sonda_corrida.margin = 0.01
	_sonda_corrida.collide_with_bodies = true
	_sonda_corrida.collide_with_areas = false

func _consultar_parede_corrida(movimento: Vector3) -> Dictionary:
	if _sonda_corrida == null or get_world_3d() == null:
		return {}
	var base: Basis = Basis.looking_at(_direcao_corrida, Vector3.UP)
	var origem: Transform3D = Transform3D(base, global_position + base * _centro_sonda_corrida)
	_sonda_corrida.transform = origem
	_sonda_corrida.motion = movimento
	_sonda_corrida.collision_mask = collision_mask | camadas_mundo
	var excluidos: Array[RID] = [get_rid()]
	if is_instance_valid(player):
		excluidos.append(player.get_rid())
	for corpo in get_collision_exceptions():
		if is_instance_valid(corpo):
			excluidos.append(corpo.get_rid())
	var espaco: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for tentativa in range(16):
		_sonda_corrida.exclude = excluidos
		_sonda_corrida.transform = origem
		# cast_motion ignora sobreposicoes iniciais: testa-as separadamente.
		var contato: Dictionary = espaco.get_rest_info(_sonda_corrida)
		var fracao: float = 0.0
		if contato.is_empty():
			var percurso: PackedFloat32Array = espaco.cast_motion(_sonda_corrida)
			if percurso.size() < 2 or percurso[0] >= 1.0:
				return {}
			fracao = maxf(0.0, percurso[0] - 0.01 / maxf(0.001, movimento.length()))
			_sonda_corrida.transform.origin += movimento * minf(1.0, percurso[1] + 0.01)
			contato = espaco.get_rest_info(_sonda_corrida)
			if contato.is_empty():
				return {"fracao": fracao, "corpo": "varredura_frontal"}
		var corpo: Object = instance_from_id(int(contato.get("collider_id", 0)))
		if corpo is CharacterBody3D:
			excluidos.append(contato["rid"])
			continue
		var normal: Vector3 = contato.get("normal", Vector3.ZERO)
		if absf(normal.y) >= 0.5 or normal.dot(_direcao_corrida) >= -0.01:
			return {}
		return {
			"fracao": fracao,
			"corpo": String((corpo as Node).get_path()) if corpo is Node else str(corpo)
		}
	return {}


func _interromper_corrida_na_parede(impacto: Dictionary = {}) -> void:
	if estado != Estado.CORRIDA or _corrida_bateu_parede:
		return
	velocity.x = 0.0
	velocity.z = 0.0
	if _sequencia_ativa:
		if _ultimo_avanco_da_sequencia():
			_iniciar_impacto_final(impacto)
		else:
			if str(impacto.get("corpo", "")) != "limite_da_arena":
				_emitir_evento_audio_touro(&"parede_intermediaria")
			_proximo_avanco_da_sequencia()
		return
	if str(impacto.get("corpo", "")) != "limite_da_arena":
		_emitir_evento_audio_touro(&"parede_intermediaria")
	_pulo_pendente = true
	_corrida_bateu_parede = true
	_restaurar_colisao_corrida()
	# Continua a mesma Attack na recuperacao; nao troca para outro clipe.
	var inicio: float = maxf(fim_avanco, instante_impacto_attack)
	if animation_player != null:
		animation_player.clear_queue()
		var nome: StringName = _animacoes.get(animacao_corrida, &"")
		if nome != &"":
			if animation_player.current_animation != nome:
				_tocar_animacao(animacao_corrida)
			_duracao = minf(fim_recuperacao_corrida, animation_player.get_animation(nome).length)
			inicio = clampf(inicio, 0.0, maxf(0.0, _duracao - 0.001))
			animation_player.seek(inicio, true)
			_avancar_animacao_ancorada(0.0)
	_tempo = inicio
	_anterior = inicio
	if diagnosticar_golpes:
		print(
			(
				"[TOURO][PAREDE] corpo=%s | animacao=%s | inicio=%.2f | recuperacao_restante=%.2f | posicao=%s"
				% [
					impacto.get("corpo", "colisor_fisico"),
					animacao_corrida,
					inicio,
					maxf(0.0, _duracao - inicio),
					global_position
				]
			)
		)


func _alvo_valido() -> bool:
	if not is_instance_valid(player) or not player.is_inside_tree() or player.get("morto") == true:
		return false
	if not _volumes.is_empty():
		return EFEITOS_PLAYER.ponto_dentro(player.global_position, _volumes)
	return _distancia_horizontal(player.global_position, _centro) <= alcance_deteccao


func _procurar_player() -> void:
	for grupo in ["Player3d", "Player"]:
		for candidato in get_tree().get_nodes_in_group(grupo):
			if candidato is CharacterBody3D and candidato.get("morto") != true:
				player = candidato as CharacterBody3D
				if _alvo_valido():
					if not _abertura_usada:
						_iniciar_acao(Estado.ENTRADA, animacao_entrada, 0.1)
					else:
						_ficar_parado()
					return
	player = null


func _atualizar_arena() -> void:
	var sala: Node = current_room
	if sala == null and ai != null:
		sala = ai.get("current_room") as Node
	if sala == null:
		var ancestral: Node = get_parent()
		while ancestral != null:
			if ancestral.get_node_or_null("CombatArea") is Area3D:
				sala = ancestral
				break
			ancestral = ancestral.get_parent()
	if sala == _sala_configurada and not _volumes.is_empty():
		return
	_sala_configurada = sala
	# A arena é conhecida antes de iniciar os ataques, inclusive no spawn
	# feito pelo Room através do EnemyAI. Não depende do gerenciador de áudio.
	if is_instance_valid(sala):
		var camera: Node = sala.get_node_or_null("CameraAnchor/Camera3D")
		if camera != null and camera.has_method(&"registrar_touro"):
			camera.call(&"registrar_touro", self)
	var area: Area3D = get_node_or_null(area_arena) as Area3D if not area_arena.is_empty() else null
	if area == null and sala != null:
		area = sala.get_node_or_null("CombatArea") as Area3D
	_volumes = EFEITOS_PLAYER.volumes_da_area(area)
	_atualizar_limite_queda_tomates(sala)
	_centro = _posicao_inicial
	if area != null:
		for filho in area.get_children():
			if filho is CollisionShape3D and not filho.disabled:
				_centro = Vector3(
					filho.global_position.x, _posicao_inicial.y, filho.global_position.z
				)
				break
	if not centro_arena.is_empty():
		var marcador: Node3D = get_node_or_null(centro_arena) as Node3D
		if marcador != null:
			_centro = marcador.global_position
	if sala != null:
		var portas: Node = sala.get_node_or_null("PhysicalDoors/Portas")
		if portas != null:
			for porta in portas.get_children():
				if porta is StaticBody3D:
					collision_mask |= porta.collision_layer
		for propriedade in sala.get_property_list():
			if propriedade["name"] in ["north_door", "south_door", "east_door", "west_door"]:
				var porta: StaticBody3D = sala.get(propriedade["name"]) as StaticBody3D
				if is_instance_valid(porta):
					collision_mask |= porta.collision_layer
	collision_mask |= camadas_mundo


func _atualizar_limite_queda_tomates(sala: Node) -> void:
	_volumes_queda_tomates.clear()
	_forma_queda_tomates = null
	if not forma_limite_queda_tomates.is_empty():
		_forma_queda_tomates = get_node_or_null(forma_limite_queda_tomates) as CollisionShape3D
	if not is_instance_valid(_forma_queda_tomates) and is_instance_valid(sala):
		_forma_queda_tomates = (
			sala.get_node_or_null("Collision/Floor/CollisionShape3D") as CollisionShape3D
		)
	# A forma do piso tambem pode existir apenas como fonte da navegacao.
	if not is_instance_valid(_forma_queda_tomates):
		return
	var forma: Shape3D = _forma_queda_tomates.shape
	if not (
		forma is BoxShape3D
		or forma is CylinderShape3D
		or forma is CapsuleShape3D
		or forma is SphereShape3D
	):
		return
	var transformacao: Transform3D = _forma_queda_tomates.global_transform
	_volumes_queda_tomates.append(
		{
			"forma": forma,
			"inversa": transformacao.affine_inverse(),
			"escala": minf(transformacao.basis.x.length(), transformacao.basis.z.length())
		}
	)
	_log("[TOMATE] limite=%s | centro=%s" % [_forma_queda_tomates.get_path(), transformacao.origin])


func _configurar_animacoes() -> void:
	if animation_player == null:
		push_warning("Touro: AnimationPlayer nao encontrado dentro de Chefe.")
		return
	animation_player.stop()
	animation_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for nome in animation_player.get_animation_library_list():
		var biblioteca: AnimationLibrary = (
			animation_player.get_animation_library(nome).duplicate(true) as AnimationLibrary
		)
		animation_player.remove_animation_library(nome)
		animation_player.add_animation_library(nome, biblioteca)
	_configurar_animacoes_no_lugar()
	for preferida in [
		animacao_entrada,
		animacao_rugido,
		animacao_pisao,
		animacao_corrida,
		animacao_impacto_final,
		animacao_stun,
		animacao_virar_1,
		animacao_virar_2,
		animacao_chifrada,
		animacao_coice,
		animacao_idle,
		animacao_morte,
		animacao_pulo,
	]:
		for disponivel in animation_player.get_animation_list():
			var curto: String = String(disponivel).get_file().get_slice(
				"|", String(disponivel).get_file().get_slice_count("|") - 1
			)
			if curto.to_lower() == String(preferida).to_lower():
				_animacoes[preferida] = StringName(disponivel)
				var animacao: Animation = animation_player.get_animation(disponivel)
				animacao.loop_mode = (
					Animation.LOOP_LINEAR if preferida == animacao_idle else Animation.LOOP_NONE
				)
				break
		if not _animacoes.has(preferida):
			push_warning("Touro: animacao nao encontrada: " + String(preferida))
	_configurar_curvas_virada()
	_log("Animacoes disponiveis: " + str(animation_player.get_animation_list()))
	_tocar_animacao(animacao_idle)


func _configurar_curvas_virada() -> void:
	_curvas_virada.clear()
	if model == null:
		return
	var raiz: Node = animation_player.get_node_or_null(animation_player.root_node)
	if raiz == null:
		return
	for preferida in [animacao_virar_1, animacao_virar_2]:
		if not _animacoes.has(preferida):
			continue
		var animacao: Animation = animation_player.get_animation(_animacoes[preferida])
		var maior_giro: float = deg_to_rad(5.0)
		for faixa in range(animacao.get_track_count()):
			if (
				animacao.track_get_type(faixa) != Animation.TYPE_ROTATION_3D
				or not animacao.track_is_enabled(faixa)
				or animacao.track_get_key_count(faixa) == 0
			):
				continue
			var caminho: NodePath = animacao.track_get_path(faixa)
			if caminho.get_subname_count() != 1 or caminho == animation_player.root_motion_track:
				continue
			var esqueleto: Skeleton3D = (
				raiz.get_node_or_null(NodePath(caminho.get_concatenated_names())) as Skeleton3D
			)
			if esqueleto == null or not model.is_ancestor_of(esqueleto):
				continue
			var osso: int = esqueleto.find_bone(String(caminho.get_subname(0)))
			if osso < 0 or esqueleto.get_bone_parent(osso) != -1:
				continue
			# O Armature do GLB pode ter seus eixos invertidos. Mede o giro
			# no espaco global, incluindo a orientacao real do esqueleto.
			var referencia: Basis = (
				(esqueleto.global_basis * Basis(animacao.rotation_track_interpolate(faixa, 0.0)))
				. orthonormalized()
				. inverse()
			)
			var pontos: PackedVector2Array = PackedVector2Array()
			var amostras: int = maxi(1, int(ceil(animacao.length * 120.0)))
			var anterior: float = 0.0
			var acumulado: float = 0.0
			for indice in range(amostras + 1):
				var instante: float = animacao.length * float(indice) / float(amostras)
				var base: Basis = (
					(
						esqueleto.global_basis
						* Basis(animacao.rotation_track_interpolate(faixa, instante))
					)
					. orthonormalized()
				)
				var frente: Vector3 = base * referencia * Vector3.FORWARD
				var angulo: float = atan2(-frente.x, -frente.z)
				acumulado += angle_difference(anterior, angulo)
				pontos.append(Vector2(instante, acumulado))
				anterior = angulo
			if absf(acumulado) > maior_giro:
				maior_giro = absf(acumulado)
				_curvas_virada[preferida] = {"pontos": pontos, "total": acumulado}


func _giro_na_curva(pontos: PackedVector2Array, instante: float) -> float:
	var posicao: float = clampf(instante / pontos[-1].x, 0.0, 1.0) * (pontos.size() - 1)
	var indice: int = mini(int(posicao), pontos.size() - 2)
	return lerpf(pontos[indice].y, pontos[indice + 1].y, posicao - indice)


func _instante_para_giro(pontos: PackedVector2Array, giro: float) -> float:
	var sentido: float = signf(giro)
	for indice in range(1, pontos.size()):
		if pontos[indice].y * sentido >= absf(giro):
			var antes: Vector2 = pontos[indice - 1]
			var depois: Vector2 = pontos[indice]
			var fracao: float = inverse_lerp(antes.y, depois.y, giro)
			return lerpf(antes.x, depois.x, fracao)
	return pontos[-1].x


func _tocar_animacao(preferida: StringName, mistura: float = 0.05) -> float:
	if animation_player == null or not _animacoes.has(preferida):
		return 0.0
	var nome: StringName = _animacoes[preferida]
	var tamanho: float = animation_player.get_animation(nome).length
	animation_player.speed_scale = _ritmo
	# So e chamado nas transicoes de estado, nunca reinicia em cada frame.
	animation_player.stop()
	animation_player.play(nome, mistura)
	_avancar_animacao_ancorada(0.0)
	return tamanho


func _capturar_ancoras_modelo() -> void:
	_ancoras_modelo.clear()
	if not manter_modelo_no_lugar or model == null:
		return
	var nos: Array[Node3D] = [model]
	# Trava somente os pivots externos ao esqueleto. Os ossos dos golpes,
	# as pernas e os acessorios continuam sendo animados normalmente.
	for filho in model.find_children("*", "Skeleton3D", true, false):
		var ancestral: Node = filho
		while ancestral != null and ancestral != self:
			if ancestral is Node3D and not nos.has(ancestral):
				nos.append(ancestral as Node3D)
			ancestral = ancestral.get_parent()
	for no in nos:
		_ancoras_modelo.append({"no": no, "transform": no.transform})


func _configurar_animacoes_no_lugar() -> void:
	if not manter_modelo_no_lugar or animation_player == null:
		return
	var raiz_animacao: Node = animation_player.get_node_or_null(animation_player.root_node)
	if raiz_animacao == null:
		return
	var trilha_raiz: NodePath = NodePath("")
	for nome in animation_player.get_animation_list():
		var animacao: Animation = animation_player.get_animation(nome)
		for indice in range(animacao.get_track_count()):
			var caminho: NodePath = animacao.track_get_path(indice)
			var alvo: Node = raiz_animacao.get_node_or_null(
				NodePath(caminho.get_concatenated_names())
			)
			var tipo: Animation.TrackType = animacao.track_get_type(indice)
			if alvo == null:
				continue
			if alvo is Skeleton3D and caminho.get_subname_count() == 1:
				if tipo == Animation.TYPE_POSITION_3D:
					var esqueleto: Skeleton3D = alvo as Skeleton3D
					var osso: int = esqueleto.find_bone(String(caminho.get_subname(0)))
					if _eh_osso_movimento_raiz(esqueleto, osso) and trilha_raiz.is_empty():
						trilha_raiz = caminho
				continue
			var estrutura: bool = alvo == self
			for ancora in _ancoras_modelo:
				if ancora["no"] == alvo:
					estrutura = true
					break
			if not estrutura:
				continue
			var transformar: bool = (
				caminho.get_subname_count() == 0
				and (
					tipo
					in [
						Animation.TYPE_POSITION_3D,
						Animation.TYPE_ROTATION_3D,
						Animation.TYPE_SCALE_3D
					]
				)
			)
			if tipo == Animation.TYPE_VALUE and caminho.get_subname_count() == 1:
				transformar = (
					String(caminho.get_subname(0))
					in [
						"position",
						"rotation",
						"rotation_degrees",
						"quaternion",
						"scale",
						"transform",
						"global_position",
						"global_rotation",
						"global_transform"
					]
				)
			if transformar:
				animacao.track_set_enabled(indice, false)
				_log("Movimento global bloqueado: %s | %s" % [nome, caminho])
	if not trilha_raiz.is_empty():
		# Extrai o movimento do osso raiz sem aplica-lo ao corpo. O avanco e
		# o pulo ja sao calculados pelo moveset com suas respectivas colisoes.
		animation_player.root_motion_track = trilha_raiz
		_log("Animacoes no lugar: osso raiz " + String(trilha_raiz))
	animation_player.clear_caches()


func _eh_osso_movimento_raiz(esqueleto: Skeleton3D, osso: int) -> bool:
	if osso < 0 or model == null or not model.is_ancestor_of(esqueleto):
		return false
	if osso_movimento_raiz != &"":
		return esqueleto.get_bone_name(osso) == String(osso_movimento_raiz)
	if esqueleto.get_bone_parent(osso) != -1:
		return false
	var raizes: int = 0
	for indice in range(esqueleto.get_bone_count()):
		if esqueleto.get_bone_parent(indice) == -1:
			raizes += 1
	return raizes == 1


func _avancar_animacao_ancorada(delta: float) -> void:
	var corpo_antes: Transform3D = global_transform
	animation_player.advance(delta)
	if not manter_modelo_no_lugar:
		return
	if global_transform != corpo_antes:
		global_transform = corpo_antes
	for ancora in _ancoras_modelo:
		var no: Node3D = ancora["no"] as Node3D
		if is_instance_valid(no) and no.transform != ancora["transform"]:
			no.transform = ancora["transform"]


func _iniciar_acao(
	novo_estado: Estado, animacao: StringName, minimo: float, ritmo: float = 1.0
) -> void:
	if novo_estado != Estado.ENTRADA and is_instance_valid(_cutscene_entrada):
		_cutscene_entrada.call(&"encerrar_apresentacao")
		_cutscene_entrada = null
	if novo_estado != Estado.PULANDO:
		_pulo_prepara_rochas = false
	_limpar_rochas()
	_chifrada_com_rochas = novo_estado == Estado.CHIFRADA and fase == 2
	_rochas_disparadas = false
	if novo_estado != Estado.VIRANDO:
		_acao_apos_virada = Estado.CORRIDA
	if novo_estado == Estado.CHIFRADA:
		_direcao_rochas = -global_basis.z
		_direcao_rochas.y = 0.0
		_direcao_rochas = _direcao_rochas.normalized()
	_limpar_ondas_pisao()
	_pisao_com_ondas = novo_estado == Estado.PISAO and fase == 2
	_ondas_pisao_disparadas = false
	if _contar_ataque_fase_2:
		if novo_estado == Estado.PARADO:
			_ataques_fase_2 += 1
		_contar_ataque_fase_2 = false
	if novo_estado in [Estado.PISAO, Estado.CHIFRADA, Estado.COICE] and fase == 2:
		_contar_ataque_fase_2 = true
	if novo_estado in [Estado.DORMINDO, Estado.MORTO]:
		_ataques_fase_2 = 0
	var mistura: float = (
		0.0
		if (
			estado == Estado.VIRANDO
			or novo_estado == Estado.VIRANDO
			or novo_estado in [Estado.CORRIDA, Estado.IMPACTO_FINAL, Estado.ATORDOADO]
		)
		else 0.05
	)
	_fim_avanco_pendente = false
	if novo_estado not in [Estado.VIRANDO, Estado.CORRIDA, Estado.IMPACTO_FINAL, Estado.ATORDOADO]:
		if _sequencia_ativa:
			_log(
				(
					"[SEQUENCIA] fim | avanco=%d/%d | transicao=%s -> %s"
					% [
						_avanco_atual,
						_total_avancos,
						Estado.keys()[estado],
						Estado.keys()[novo_estado]
					]
				)
			)
		_limpar_chuva_tomates()
		_sequencia_ativa = false
		_avanco_atual = 0
		_total_avancos = 0
	if not _curva_virada.is_empty():
		if is_instance_valid(model):
			model.transform = _transform_modelo_virada
		_curva_virada = {}
	if estado == Estado.CORRIDA and novo_estado != Estado.CORRIDA:
		_restaurar_colisao_corrida(novo_estado == Estado.MORTO)
	if (
		diagnosticar_golpes
		and estado in [Estado.PISAO, Estado.CHIFRADA, Estado.COICE, Estado.CORRIDA]
		and not _atingiu
	):
		print(
			(
				"[TOURO][GOLPE] acao=%s | sem_dano=%s | janela_testada=%s | tempo=%.2f | alvo=%s"
				% [
					Estado.keys()[estado],
					_motivo_sem_dano,
					_janela_dano_testada,
					_tempo,
					player.global_position if is_instance_valid(player) else Vector3.ZERO
				]
			)
		)
	_audio_acao_id += 1
	_audio_pisao_disparado = false
	_audio_chifrada_disparada = false
	_audio_movimento_corrida = false
	estado = novo_estado
	_tempo = 0.0
	_anterior = 0.0
	_atingiu = false
	_janela_dano_testada = false
	_motivo_sem_dano = "JANELA_NAO_ALCANCADA"
	_contato_do_golpe = ""
	_ritmo = maxf(0.01, ritmo)
	# A troca da virada para Attack aplica a pose inicial imediatamente.
	# Misturar a cauda da virada faria o visual continuar girando apos o corte.
	_duracao = maxf(minimo, _tocar_animacao(animacao, mistura))
	if novo_estado == Estado.ENTRADA and is_instance_valid(_sala_configurada):
		var apresentacao: Node = _sala_configurada.get_node_or_null("CutsceneTouro")
		if apresentacao != null and apresentacao.has_method(&"iniciar_apresentacao"):
			if bool(apresentacao.call(&"iniciar_apresentacao", self, player, _duracao / _ritmo)):
				_cutscene_entrada = apresentacao
	atacando = (
		estado in [Estado.RUGIDO, Estado.PISAO, Estado.CHIFRADA, Estado.COICE, Estado.CORRIDA]
	)
	pode_atacar = estado == Estado.PARADO
	_emitir_evento_audio_touro(
		&"acao",
		{
			"estado": StringName(Estado.keys()[estado].to_lower()),
			"tempo_pisao": maxf(0.001, instante_pisao / _ritmo),
			"ritmo": _ritmo
		}
	)
	_log("Estado: %s | fase %d | animacao %.2fx" % [Estado.keys()[estado], fase, _ritmo])


func _ficar_parado() -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	_iniciar_acao(Estado.PARADO, animacao_idle, 0.0)
	_espera = intervalo_entre_acoes / _multiplicador_velocidade()


func _em_cutscene_entrada() -> bool:
	return (
		is_instance_valid(_cutscene_entrada)
		and bool(_cutscene_entrada.call(&"apresentacao_ativa"))
	)


func receive_damage(damage: float, attacker = null, _weapon_data = null) -> void:
	if morto or damage <= 0.0 or _em_cutscene_entrada():
		return
	vida = maxf(0.0, vida - damage)
	IMPACTO_VISUAL.tocar(self, model)
	vida_alterada.emit(vida, vida_max)
	if _texto_dano != null:
		var texto: Node = _texto_dano.instantiate()
		get_tree().root.add_child(texto)
		if texto.has_method("configurar"):
			texto.call("configurar", damage, self)
	if vida <= 0.0:
		die()
		return
	if fase == 1 and vida <= vida_max * 0.5:
		fase = 2
		_ataques_fase_2 = 0
		_rugido_fase_pendente = true
		fase_alterada.emit(fase)
		_log("FASE 2: rugido agendado para o fim da acao atual.")
	if not is_instance_valid(player) and attacker is CharacterBody3D:
		if attacker.is_in_group("Player3d") or attacker.is_in_group("Player"):
			player = attacker
			if _alvo_valido() and estado == Estado.DORMINDO:
				if not _abertura_usada:
					_iniciar_acao(Estado.ENTRADA, animacao_entrada, 0.1)
				else:
					_ficar_parado()



func die() -> void:
	if morto:
		return

	morto = true
	IMPACTO_VISUAL.morrer(self, model, true)
	velocity = Vector3.ZERO

	# Inicia a animação de morte normalmente.
	_iniciar_acao(Estado.MORTO, animacao_morte, 0.1)

	# Desativa as colisões.
	collision_layer = 0
	collision_mask = 0

	if hurtbox != null:
		hurtbox.collision_layer = 0
		hurtbox.collision_mask = 0
		hurtbox.set_deferred("monitorable", false)

	var global: Node = get_node_or_null("/root/Global")
	if global != null and global.get("inimigos_mortos") != null:
		global.set(
			"inimigos_mortos",
			int(global.get("inimigos_mortos")) + 1
		)

	# Entregar recompensa
	var recompensa: Node = get_node_or_null("RecompensaInimigo")
	if recompensa != null and recompensa.has_method("entregar_recompensa"):
		recompensa.call("entregar_recompensa")

	if ai != null and ai.has_method("notify_room_defeated"):
		ai.call("notify_room_defeated")

	morreu.emit()



func _log(mensagem: String) -> void:
	if mostrar_debug:
		print("[TOURO] ", mensagem)


static func _distancia_horizontal(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# ------------------------------------------------------------
# Eventos de audio: nao mudam dano, deslocamento nem animacoes.
# ------------------------------------------------------------
func _emitir_evento_audio_touro(tipo: StringName, dados: Dictionary = {}) -> void:
	if not is_inside_tree():
		return
	var evento: Dictionary = dados.duplicate()
	evento["acao_id"] = _audio_acao_id
	evento_audio_touro.emit(tipo, evento)


func _on_onda_pisao_iniciada(indice: int, ponto: Vector3) -> void:
	_emitir_evento_audio_touro(&"onda", {"indice": indice, "posicao": ponto})


func _on_tomate_impactou(ponto: Vector3, acertou: bool) -> void:
	# A queda tem som mesmo quando nao causa dano ao Sonata.
	_emitir_evento_audio_touro(&"tomate", {"posicao": ponto, "acertou": acertou})


func _on_tomate_caindo(ponto: Vector3) -> void:
	_emitir_evento_audio_touro(&"tomate_queda", {"posicao": ponto})


func _on_rocha_passou(ponto: Vector3, indice: int) -> void:
	_emitir_evento_audio_touro(&"rocha_passagem", {"posicao": ponto, "indice": indice})


func _on_rocha_colidiu(ponto: Vector3, indice: int) -> void:
	_emitir_evento_audio_touro(&"rocha_impacto", {"posicao": ponto, "indice": indice})


func get_touro_audio_snapshot() -> Dictionary:
	return {
		"acao_id": _audio_acao_id,
		"estado": StringName(Estado.keys()[estado].to_lower()),
		"movendo": _audio_movimento_corrida and estado == Estado.CORRIDA and not _corrida_bateu_parede,
		"avanco_encerrado": (
			estado != Estado.CORRIDA or _corrida_bateu_parede
			or (not _ultimo_avanco_da_sequencia() and _tempo >= fim_avanco)
		),
		"morto": morto,
		"velocidade": Vector2(velocity.x, velocity.z).length()
	}
