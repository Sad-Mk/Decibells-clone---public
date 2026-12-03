extends SceneTree

const Audio = preload("res://Assets/Scripts/Systems/Audio/TouroAudio.gd")
const RealBoss = preload("res://Assets/Scripts/Enemies/3D/touro/touro.gd")
const Rocks = preload("res://Assets/Scripts/Enemies/3D/touro/touro_rochas.gd")
const Tomato = preload("res://Assets/Scripts/Enemies/3D/touro/touro_tomate.gd")


class Host:
	extends Node
	var _music_mode: StringName = &"game"
	var _active_music_room_id: int = 0
	var volume_vozes_touro_db: float = 2.0
	var volume_respiracao_touro_db: float = -5.0
	var volume_corrida_touro_db: float = -10.0
	var volume_acoes_touro_db: float = -3.0
	var volume_impactos_touro_db: float = -6.0
	var volume_ondas_touro_db: float = -9.0
	var volume_rochas_touro_db: float = -10.0
	var volume_tomates_touro_db: float = -14.0
	var intervalo_som_tomates_touro: float = 0.12
	var alcance_som_tomates_touro: float = 14.0
	var vozes_tomates_touro: int = 4
	var intervalo_passos_touro: float = 0.28

class Player:
	extends CharacterBody3D
	signal dano_recebido(valor: float)
	var morto: bool = false
	var invulneravel: bool = false
	var esquivando: bool = false
	var vida: float = 100.0
	func receive_damage(valor: float) -> void:
		if invulneravel:return
		vida -= valor
		dano_recebido.emit(valor)

class Boss:
	extends CharacterBody3D
	signal evento_audio_touro(tipo: StringName, dados: Dictionary)
	signal vida_alterada(vida: float, maxima: float)
	signal morte_finalizada
	var current_room: Node
	var player: CharacterBody3D
	var morto: bool = false
	var vida: float = 3000.0
	var estado_audio: StringName = &"parado"
	var movendo: bool = false
	var indice: int = 0
	func acao(estado: StringName) -> void:
		estado_audio = estado;indice += 1
		evento_audio_touro.emit(&"acao", {"acao_id":indice,"estado":estado})
	func evento(tipo: StringName, data: Dictionary = {}) -> void:
		data = data.duplicate();data["acao_id"] = indice
		evento_audio_touro.emit(tipo,data)
	func get_touro_audio_snapshot() -> Dictionary:
		return {"estado":estado_audio,"movendo":movendo,"avanco_encerrado":not movendo,"morto":morto,"velocidade":9.0}

class TestedBoss:
	extends RealBoss
	var avancou: int = 0
	func _ready() -> void:
		vida = vida_max;set_physics_process(false)
		mostrar_debug = false;diagnosticar_fisica = false;diagnosticar_golpes = false
	func _tocar_animacao(_nome: StringName, _mistura: float = 0.05) -> float:
		return 8.0
	func _proximo_avanco_da_sequencia() -> void:
		avancou += 1
	func _alvo_valido() -> bool:
		return is_instance_valid(player) and player.is_inside_tree() and not player.morto
	func _aplicar_rugido() -> void:
		pass

class RocksWithWallBeyondBoundary:
	extends Rocks
	func _fracao_mundo(_espaco: PhysicsDirectSpaceState3D, _inicio: Vector3, movimento: Vector3, _raio: float) -> float:
		return 0.8 if movimento.length() > 1.0 else 1.0

var checks: int = 0
var errors: int = 0
var host: Node
var audio: Node
var boss: CharacterBody3D
var player: CharacterBody3D
var records: Array[Dictionary] = []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if ok:print("OK: ",message)
	else:errors += 1;push_error("FAILED: "+message)

func count(kind: StringName) -> int:
	var found: int = 0
	for r in records:
		if r["tipo"] == kind:found += 1
	return found

func record(id: int, tipo: StringName, arquivo: String) -> void:
	records.append({"id":id,"tipo":tipo,"arquivo":arquivo})

func fixture() -> void:
	if is_instance_valid(host):host.queue_free()
	if is_instance_valid(boss):boss.queue_free()
	if is_instance_valid(player):player.queue_free()
	await process_frame
	host = Host.new();root.add_child(host)
	audio = Audio.new();host.add_child(audio);audio.configurar(host)
	player = Player.new();root.add_child(player)
	boss = Boss.new();boss.player = player;root.add_child(boss)
	audio.som_tocado.connect(record)
	audio.registrar(boss);records.clear()

func run() -> void:
	seed(2424)
	var manager_script: Script = load("res://Assets/Scripts/Systems/Audio/AudioManager.gd")
	check(manager_script != null and manager_script.can_instantiate(), "AudioManager completo compila com a integracao nova")
	if AudioServer.get_bus_index(&"Enemies") < 0:
		AudioServer.add_bus();AudioServer.set_bus_name(AudioServer.bus_count-1,&"Enemies")
	await fixture()
	var total: int = 0
	for bank in audio._bancos.values():total += bank.size()
	check(total == 48,"48 WAVs reais carregam em Godot 4.7")
	var roars: Dictionary = {};var breaths: Dictionary = {}
	for i in range(20):
		boss.acao(&"rugido");boss.evento(&"rugido");boss.evento(&"rugido")
		roars[records[-2]["arquivo"]] = true
		boss.acao(&"atordoado");audio.atualizar(0.6)
		breaths[records[-1]["arquivo"]] = true
	check(count(&"rugido") == 20 and count(&"rugido_pressao") == 20,"Cada rugido toca voz e pressao uma vez")
	check(roars.size() == 2 and breaths.size() == 2,"Rugidos e respiracoes sorteiam as duas variantes")
	var all_single: bool = true
	for stream in audio._bancos[&"respiracao"]:all_single = all_single and stream.loop_mode == AudioStreamWAV.LOOP_DISABLED
	check(all_single,"Respiracoes preservam arquivos avulsos sem presumir emenda de loop")
	await fixture()
	for i in range(5):
		boss.acao(&"corrida");boss.evento(&"corrida",{"primeiro":i==0,"ultimo":i==4})
	check(count(&"corrida_aviso") == 2,"Aviso toca no primeiro e no ultimo avanco")
	check(count(&"corrida_arranque") == 0 and count(&"passo") == 0,"Preparacao parada nao produz passos ou arrancada")
	boss.movendo = true;audio.atualizar(0.1)
	check(count(&"corrida_arranque") == 1,"Arrancada toca quando o deslocamento real comeca")
	for frame in range(100):audio.atualizar(1.0/60.0)
	check(count(&"passo") >= 4,"Corrida usa passos individuais durante o movimento")
	boss.movendo = false;audio.atualizar(0.02)
	var stopped: int = count(&"passo")
	for frame in range(60):audio.atualizar(1.0/60.0)
	check(count(&"passo") == stopped,"Passos param ao encerrar avanco")
	boss.evento(&"parede_impacto");check(count(&"parede_grande") == 1,"Parede final usa batida grande")
	boss.acao(&"corrida");boss.evento(&"parede_intermediaria")
	check(count(&"parede_pequena") == 1,"Parede intermediaria usa batida pequena")
	await fixture()
	boss.acao(&"chifrada");boss.evento(&"chifrada",{"rochas":true})
	check(count(&"golpe_movimento") == 1 and count(&"rocha_impacto") == 0,"Lancar pedras nao toca o arquivo de quebra")
	boss.evento(&"rocha_passagem",{"posicao":Vector3.ZERO})
	check(count(&"rocha_voo") == 1 and count(&"rocha_impacto") == 0,"Passagem usa apenas assobio")
	boss.evento(&"rocha_impacto",{"posicao":Vector3.ZERO})
	check(count(&"rocha_impacto") == 1,"Quebra toca somente ao receber impacto")
	boss.acao(&"coice");boss.evento(&"coice")
	check(count(&"golpe_movimento") == 2 and count(&"golpe_batida") == 0,"Golpe errado usa movimento sem som de acerto")
	boss.evento(&"coice_acerto")
	check(count(&"golpe_batida") == 1,"Acerto confirmado usa batida compartilhada")
	boss.acao(&"pisao")
	for i in range(1,4):boss.evento(&"onda",{"indice":i});boss.evento(&"onda",{"indice":i})
	check(count(&"onda") == 3,"Tres ondas geram tres pulsos sem duplicacao")
	await fixture();boss.acao(&"corrida")
	for i in range(250):
		boss.evento(&"tomate_queda",{"posicao":Vector3.ZERO})
		boss.evento(&"tomate",{"posicao":Vector3.ZERO})
	check(count(&"tomate_impacto") == 1 and count(&"tomate_queda") == 1,"250 tomates simultaneos respeitam limite e intervalo dos sons")
	audio.atualizar(1.0);boss.evento(&"tomate",{"posicao":Vector3(100,0,0)})
	check(count(&"tomate_impacto") == 1,"Tomates distantes ficam inaudiveis")
	var before: int = records.size()
	paused = true;audio.atualizar(5.0);boss.evento(&"pouso")
	check(records.size() == before,"Pausa bloqueia eventos e relogio de audio")
	paused = false
	host._active_music_room_id = 55;boss.set_meta(&"audio_room_id",123)
	boss.evento(&"pouso");audio.atualizar(0.1)
	check(records.size() == before,"Outra sala nao recebe sons do Touro")
	boss.set_meta(&"audio_room_id",0);host._active_music_room_id=0
	boss.acao(&"morto");boss.morto=true;boss.morte_finalizada.emit()
	check(count(&"morte") == 1 and count(&"morte_queda") == 1,"Morte combina voz e queda no fim da animacao")
	boss.queue_free();await process_frame
	check(audio._caudas.size() == 2,"Caudas da morte terminam depois da remocao do Touro")
	host._music_mode=&"menu";audio.atualizar(0.1)
	check(audio._caudas.is_empty(),"Troca de cena encerra caudas e demais sons")
	await real_events()
	await objects()
	print("RESULTADO TOURO AUDIO: %d verificacoes; %d falhas" % [checks,errors])
	for node in root.get_children():
		if node.name != "Global":node.queue_free()
	await process_frame
	await process_frame
	# Give the audio thread time to release stopped playback references.
	await create_timer(0.15).timeout
	quit(1 if errors else 0)

func real_events() -> void:
	await fixture()
	boss.queue_free();await process_frame
	boss = TestedBoss.new();boss.player = player;root.add_child(boss)
	audio.registrar(boss)
	boss._iniciar_acao(boss.Estado.RUGIDO,&"Gritando",2.0)
	boss._tempo=1.29;boss._physics_process(0.02)
	check(count(&"rugido") == 1,"Moveset real emite rugido no marco de 1.30")
	boss._physics_process(0.02)
	check(count(&"rugido") == 1,"Moveset real nao repete rugido em frames seguintes")
	boss._iniciar_acao(boss.Estado.COICE,&"coice",3.0)
	boss._tempo=1.79;boss._physics_process(0.02)
	check(count(&"golpe_movimento") == 1,"Moveset real emite movimento do Coice mesmo sem acertar")
	var applause: Array = []
	boss.golpe_acertou_player.connect(func():applause.append(true))
	player.invulneravel=true
	boss._aplicar_dano_player_com_audio(player,10.0,&"coice_acerto")
	check(count(&"golpe_batida") == 0 and applause.is_empty(),"Dano bloqueado nao produz batida nem aplausos")
	player.invulneravel=false
	boss._aplicar_dano_player_com_audio(player,10.0,&"coice_acerto")
	check(count(&"golpe_batida") == 1 and applause.size() == 1,"Dano confirmado conserva aplausos e adiciona som de acerto")
	boss._iniciar_acao(boss.Estado.CORRIDA,&"attack",6.5)
	boss._sequencia_ativa=true;boss._avanco_atual=1;boss._total_avancos=5
	boss._interromper_corrida_na_parede({"corpo":"parede"})
	check(count(&"parede_pequena") == 1 and boss.avancou == 1,"Colisao real intermediaria emite batida sem alterar encadeamento")
	boss._iniciar_acao(boss.Estado.CORRIDA,&"attack",6.5)
	boss._interromper_corrida_na_parede({"corpo":"limite_da_arena"})
	check(count(&"parede_pequena") == 1,"Limite virtual da arena nao inventa batida em parede")

func objects() -> void:
	var chef: CharacterBody3D = boss
	var volumes: Array[Dictionary] = []
	chef._iniciar_acao(chef.Estado.CHIFRADA,&"chifrada-perto",3.0)
	var rock: Node3D = Rocks.new();root.add_child(rock)
	var impacts: Array = [];var flybys: Array = []
	rock.colidiu.connect(func(p:Vector3,i:int):impacts.append([p,i]))
	rock.passou.connect(func(p:Vector3,i:int):flybys.append([p,i]))
	player.position=Vector3(0,0,-4)
	var shape: CollisionShape3D = CollisionShape3D.new();shape.shape=CapsuleShape3D.new();shape.shape.radius=0.25;shape.shape.height=1.4;shape.position.y=0.7;player.add_child(shape)
	rock.iniciar(chef,{"base":Vector3(0,0.38,0),"origem":Vector3(0,0.38,-1),"velocidade":14.0,"alcance":18.0,"raio":0.18,"dano":15.0,"camadas":1,"volumes":volumes,"combate":volumes,"quantidade":3,"abertura":deg_to_rad(15),"direcao":Vector3.FORWARD})
	check(impacts.is_empty() and flybys.is_empty(),"Criar rajada real nao emite impacto ou passagem antecipada")
	await physics_frame;await process_frame
	rock.avancar(0.5)
	check(not flybys.is_empty() and not impacts.is_empty(),"Pedras reais emitem assobio perto do Sonata e quebra no contato")
	var empty_rock: Node3D = Rocks.new();root.add_child(empty_rock)
	var silent: Array = []
	empty_rock.colidiu.connect(func(p:Vector3,i:int):silent.append([p,i]))
	player.position=Vector3(100,0,0)
	empty_rock.iniciar(chef,{"base":Vector3(10,0.38,0),"origem":Vector3(10,0.38,-1),"velocidade":14.0,"alcance":1.0,"raio":0.18,"dano":15.0,"camadas":1,"volumes":volumes,"combate":volumes,"quantidade":1,"abertura":0.0,"direcao":Vector3.FORWARD})
	empty_rock.avancar(1.0)
	check(silent.is_empty() and empty_rock.terminou,"Fim de alcance sem colisao nao produz quebra")
	var limited_rock: Node3D = RocksWithWallBeyondBoundary.new();root.add_child(limited_rock)
	var boundary_shape: BoxShape3D = BoxShape3D.new();boundary_shape.size=Vector3(2,2,2)
	var boundary: Array[Dictionary] = [{"forma":boundary_shape,"inversa":Transform3D(Basis.IDENTITY,Vector3(-10,0,1)),"escala":1.0}]
	limited_rock.colidiu.connect(func(p:Vector3,i:int):silent.append([p,i]))
	limited_rock.iniciar(chef,{"base":Vector3(10,0.38,0),"origem":Vector3(10,0.38,-1),"velocidade":14.0,"alcance":18.0,"raio":0.18,"dano":15.0,"camadas":1,"volumes":boundary,"combate":volumes,"quantidade":1,"abertura":0.0,"direcao":Vector3.FORWARD})
	limited_rock.avancar(0.5)
	check(silent.is_empty() and limited_rock.terminou,"Parede alem do limite virtual nao produz quebra antecipada")
	var tomato: Node3D = Tomato.new();root.add_child(tomato)
	var falls: Array = [];var hits: Array = []
	tomato.caindo.connect(func(p:Vector3):falls.append(p))
	tomato.impactou.connect(func(p:Vector3,a:bool):hits.append([p,a]))
	tomato.iniciar(chef,{"posicao":Vector3(10,0,0),"raio":0.85,"dano":15.0,"aviso":1.0,"altura":8.0})
	tomato.set_physics_process(false)
	tomato._physics_process(0.7)
	check(falls.is_empty() and hits.is_empty(),"Marca do tomate nao toca impacto antecipado")
	tomato._physics_process(0.1)
	check(falls.size()==1 and hits.is_empty(),"Som curto da queda ocorre na aproximacao do chao")
	tomato._physics_process(0.3)
	check(hits.size()==1 and falls.size()==1,"Tomate emite um impacto e uma queda por objeto")
	rock.queue_free();empty_rock.queue_free();limited_rock.queue_free();tomato.queue_free()
