extends Node
## Reproducao dos sons do Touro por eventos de gameplay; relogio pausavel.

signal som_tocado(fonte_id: int, tipo: StringName, arquivo: String)

const PASTA: String = "res://Assets/Audio/SFX/Enemies/Touro/Novo/"
const INTERVALO_MUGIDO_DANO: float = 8.0
const ARQUIVOS: Dictionary = {
	"entrada": [
		"geral/entrada/entrada.wav"
	],
	"bufada": [
		"geral/bufada-rosnado/bufada_rosnado 1.wav",
		"geral/bufada-rosnado/bufada_rosnado 2.wav",
		"geral/bufada-rosnado/bufada_rosnado 3.wav"
	],
	"esforco": [
		"geral/esforço/esforço 1.wav",
		"geral/esforço/esforço 2.wav",
		"geral/esforço/esforço 3.wav"
	],
	"passo": [
		"geral/passo/passo 1.wav",
		"geral/passo/passo 2.wav",
		"geral/passo/passo 3.wav",
		"geral/passo/passo 4.wav",
		"geral/passo/passo 5.wav"
	],
	"arrasto": [
		"geral/casco-arrastando/arrastando.wav"
	],
	"dano": [
		"geral/recebendo-dano/dano 1.wav",
		"geral/recebendo-dano/dano 2.wav",
		"geral/recebendo-dano/dano 3.wav"
	],
	"contato": [
		"geral/contato-corporal/contato.wav"
	],
	"morte": [
		"geral/morte/grito/grito morte.wav"
	],
	"morte_queda": [
		"geral/morte/queda/cair morte.wav"
	],
	"respiracao": [
		"geral/respiração/respiração 1.wav",
		"geral/respiração/respiração 2.wav"
	],
	"rugido_pre": [
		"rugido/preparação/preparação.wav"
	],
	"rugido": [
		"rugido/rugido/grito rugido.wav",
		"rugido/rugido/grito rugido 2.wav"
	],
	"rugido_pressao": [
		"rugido/pressão/pressão.wav"
	],
	"corrida_aviso": [
		"corrida/aviso/aviso.wav"
	],
	"corrida_arranque": [
		"corrida/arranque/arrancada.wav"
	],
	"parede_grande": [
		"corrida/batida/grande batida.wav"
	],
	"parede_pequena": [
		"corrida/batida/pequena batida.wav"
	],
	"golpe_movimento": [
		"chifrada-coice/movimento.wav"
	],
	"golpe_batida": [
		"chifrada-coice/batida.wav"
	],
	"onda": [
		"pisão/onda/onda.wav"
	],
	"pisao": [
		"pisão/pisão/pisão.wav"
	],
	"pulo_saida": [
		"pulo/pulo.wav"
	],
	"pouso": [
		"pulo/cair.wav"
	],
	"rocha_voo": [
		"rochas/assobio 1.wav",
		"rochas/assobio 2.wav"
	],
	"rocha_impacto": [
		"rochas/rochas.wav"
	],
	"tomate_queda": [
		"tomates/queda/tomate (1).wav",
		"tomates/queda/tomate (2).wav",
		"tomates/queda/tomate (3).wav",
		"tomates/queda/tomate (4).wav",
		"tomates/queda/tomate (5).wav",
		"tomates/queda/tomate (6).wav",
		"tomates/queda/tomate (7).wav",
		"tomates/queda/tomate (8).wav"
	],
	"tomate_impacto": [
		"tomates/impacto/tomate impacto (1).wav",
		"tomates/impacto/tomate impacto (2).wav"
	]
}

# Referencias explicitas mantem os WAVs no pacote exportado.
const RECURSOS: Array[AudioStream] = [
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/geral/entrada/entrada.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/geral/bufada-rosnado/bufada_rosnado 1.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/geral/bufada-rosnado/bufada_rosnado 2.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/geral/bufada-rosnado/bufada_rosnado 3.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/geral/esforço/esforço 1.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/geral/esforço/esforço 2.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/geral/esforço/esforço 3.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/geral/passo/passo 1.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/geral/passo/passo 2.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/geral/passo/passo 3.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/geral/passo/passo 4.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/geral/passo/passo 5.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/geral/casco-arrastando/arrastando.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/geral/recebendo-dano/dano 1.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/geral/recebendo-dano/dano 2.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/geral/recebendo-dano/dano 3.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/geral/contato-corporal/contato.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/geral/morte/grito/grito morte.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/geral/morte/queda/cair morte.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/geral/respiração/respiração 1.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/geral/respiração/respiração 2.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/rugido/preparação/preparação.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/rugido/rugido/grito rugido.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/rugido/rugido/grito rugido 2.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/rugido/pressão/pressão.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/corrida/aviso/aviso.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/corrida/arranque/arrancada.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/corrida/batida/grande batida.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/corrida/batida/pequena batida.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/chifrada-coice/movimento.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/chifrada-coice/batida.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/pisão/onda/onda.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/pisão/pisão/pisão.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/pulo/pulo.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/pulo/cair.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/rochas/assobio 1.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/rochas/assobio 2.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/rochas/rochas.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/tomates/queda/tomate (1).wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/tomates/queda/tomate (2).wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/tomates/queda/tomate (3).wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/tomates/queda/tomate (4).wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/tomates/queda/tomate (5).wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/tomates/queda/tomate (6).wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/tomates/queda/tomate (7).wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/tomates/queda/tomate (8).wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/tomates/impacto/tomate impacto (1).wav"),
	preload("res://Assets/Audio/SFX/Enemies/Touro/Novo/tomates/impacto/tomate impacto (2).wav"),
]

var _manager: Node
var _bancos: Dictionary = {}
var _fontes: Dictionary = {}
var _caudas: Array[AudioStreamPlayer] = []
var _tempo: float = 0.0


func configurar(manager: Node) -> void:
	_manager = manager
	var recursos: Dictionary = {}
	for recurso in RECURSOS:
		recursos[recurso.resource_path] = recurso
	for nome in ARQUIVOS:
		var banco: Array[AudioStream] = []
		for arquivo in ARQUIVOS[nome]:
			var caminho: String = PASTA + String(arquivo)
			var som: AudioStream = recursos.get(caminho) as AudioStream
			if som == null:
				push_warning("TouroAudio: som nao encontrado: " + caminho)
				continue
			# Copia local: preserva os arquivos enviados e seus imports.
			var copia: AudioStream = som.duplicate() as AudioStream
			if copia is AudioStreamWAV:
				copia.loop_mode = AudioStreamWAV.LOOP_DISABLED
			copia.set_meta(&"arquivo_touro", caminho)
			banco.append(copia)
		_bancos[StringName(nome)] = banco


func registrar(fonte: Node) -> void:
	var id: int = fonte.get_instance_id()
	if _fontes.has(id):
		return
	_fontes[id] = {
		"acao_id": -2, "vistos": {}, "canais": {}, "ultimos": {},
		"estado": &"", "correndo": false, "passo": 0.0,
		"respiracao": 0.0, "idle": 0.0, "bufada": 0.0,
		"vida": float(fonte.get("vida")) if fonte.get("vida") != null else -1.0,
		"dano": -1.0, "rocha_voo": -1.0, "rocha_impacto": -1.0,
		"tomate_queda": -1.0, "tomate_impacto": -1.0
	}
	_conectar(fonte, &"evento_audio_touro", _evento.bind(id))
	_conectar(fonte, &"vida_alterada", _vida_alterada.bind(id))
	_conectar(fonte, &"morte_finalizada", _morte_finalizada.bind(id))
	_conectar(fonte, &"tree_exiting", _saiu.bind(id))


func _conectar(no: Node, sinal: StringName, callback: Callable) -> void:
	if no.has_signal(sinal) and not no.is_connected(sinal, callback):
		no.connect(sinal, callback)


func _audivel(fonte: Node) -> bool:
	if not is_instance_valid(_manager) or _manager.get("_music_mode") != &"game":
		return false
	if not is_instance_valid(fonte) or not fonte.is_inside_tree() or fonte.is_queued_for_deletion():
		return false
	if not fonte.can_process():
		return false
	var sala_id: int = int(fonte.get_meta(&"audio_room_id", 0))
	if sala_id == 0:
		var sala: Node = fonte.get("current_room") as Node
		if is_instance_valid(sala):
			sala_id = sala.get_instance_id()
	return sala_id == 0 or sala_id == int(_manager.get("_active_music_room_id"))


func _volume(propriedade: StringName, padrao: float) -> float:
	var valor: Variant = _manager.get(propriedade) if is_instance_valid(_manager) else null
	return float(valor) if valor is float or valor is int else padrao


func _canal(id: int, nome: StringName) -> AudioStreamPlayer:
	var dados: Dictionary = _fontes[id]
	var canais: Dictionary = dados["canais"]
	var som: AudioStreamPlayer = canais.get(nome) as AudioStreamPlayer
	if not is_instance_valid(som):
		som = AudioStreamPlayer.new()
		som.name = "Touro_%d_%s" % [id, nome]
		som.bus = &"Enemies"
		som.process_mode = Node.PROCESS_MODE_PAUSABLE
		som.set_meta(&"sala_touro", int(_manager.get("_active_music_room_id")))
		add_child(som)
		canais[nome] = som
	return som


func _tocar(id: int, canal: StringName, tipo: StringName, volume: float, tom: float = 1.0) -> AudioStreamPlayer:
	if not _fontes.has(id):
		return null
	var banco: Array = _bancos.get(tipo, [])
	if banco.is_empty():
		return null
	var dados: Dictionary = _fontes[id]
	var candidatos: Array = banco.duplicate()
	if candidatos.size() > 1:
		candidatos.erase((dados["ultimos"] as Dictionary).get(tipo))
	var escolhido: AudioStream = candidatos.pick_random() as AudioStream
	(dados["ultimos"] as Dictionary)[tipo] = escolhido
	var som: AudioStreamPlayer = _canal(id, canal)
	som.stop()
	som.stream = escolhido
	som.volume_db = volume
	som.pitch_scale = tom
	som.set_meta(&"tipo_touro", tipo)
	som.play()
	som_tocado.emit(id, tipo, String(escolhido.get_meta(&"arquivo_touro", "")))
	return som


func _pool(id: int, grupo: StringName, tipo: StringName, volume: float, vozes: int) -> AudioStreamPlayer:
	var canais: Dictionary = (_fontes[id] as Dictionary)["canais"]
	for indice in range(maxi(1, vozes)):
		var nome: StringName = StringName("%s_%d" % [grupo, indice])
		var som: AudioStreamPlayer = canais.get(nome) as AudioStreamPlayer
		if not is_instance_valid(som) or not som.playing:
			return _tocar(id, nome, tipo, volume)
	return null


func _parar_canal(id: int, nome: StringName) -> void:
	if not _fontes.has(id):
		return
	var canais: Dictionary = (_fontes[id] as Dictionary)["canais"]
	var som: AudioStreamPlayer = canais.get(nome) as AudioStreamPlayer
	if is_instance_valid(som):
		som.stop()


func _parar_fonte(id: int) -> void:
	if not _fontes.has(id):
		return
	for som in ((_fontes[id] as Dictionary)["canais"] as Dictionary).values():
		if is_instance_valid(som):
			som.stop()


func _saiu(id: int) -> void:
	if not _fontes.has(id):
		return
	for som in ((_fontes[id] as Dictionary)["canais"] as Dictionary).values():
		if not is_instance_valid(som):
			continue
		if som.playing and som.get_meta(&"tipo_touro", &"") in [&"morte", &"morte_queda"]:
			_caudas.append(som)
			som.finished.connect(som.queue_free, CONNECT_ONE_SHOT)
		else:
			som.stop()
			som.queue_free()
	_fontes.erase(id)


func parar_todos() -> void:
	for id in _fontes.keys():
		_parar_fonte(id)
		# Conserva os registros e conexoes para uma futura entrada na sala.
		(_fontes[id] as Dictionary)["acao_id"] = -2
	for som in _caudas:
		if is_instance_valid(som):
			som.stop()
			som.queue_free()
	_caudas.clear()


func atualizar(delta: float) -> void:
	if not is_instance_valid(_manager) or _manager.get("_music_mode") != &"game":
		parar_todos()
		return
	if get_tree().paused:
		return
	_tempo += maxf(0.0, delta)
	for indice in range(_caudas.size() - 1, -1, -1):
		var cauda: AudioStreamPlayer = _caudas[indice]
		if not is_instance_valid(cauda):
			_caudas.remove_at(indice)
		elif int(cauda.get_meta(&"sala_touro", 0)) != int(_manager.get("_active_music_room_id")):
			cauda.stop()
			cauda.queue_free()
			_caudas.remove_at(indice)
	for id in _fontes.keys():
		var fonte: Node = instance_from_id(id) as Node if is_instance_id_valid(id) else null
		if not is_instance_valid(fonte):
			_saiu(id)
			continue
		if not _audivel(fonte):
			_parar_fonte(id)
			continue
		if not fonte.has_method(&"get_touro_audio_snapshot"):
			continue
		var snapshot: Dictionary = fonte.call(&"get_touro_audio_snapshot")
		var dados: Dictionary = _fontes[id]
		var estado: StringName = StringName(snapshot.get("estado", &""))
		var movendo: bool = bool(snapshot.get("movendo", false)) and not bool(snapshot.get("avanco_encerrado", true))
		if movendo:
			if not bool(dados["correndo"]):
				_tocar(id, &"arranque", &"corrida_arranque", _volume(&"volume_corrida_touro_db", -10.0))
				dados["passo"] = 0.12
			dados["passo"] = float(dados["passo"]) - delta
			if float(dados["passo"]) <= 0.0:
				_pool(id, &"passos", &"passo", _volume(&"volume_corrida_touro_db", -10.0), 4)
				var velocidade: float = maxf(1.0, float(snapshot.get("velocidade", 8.0)))
				dados["passo"] = maxf(0.10, _volume(&"intervalo_passos_touro", 0.28) * 8.0 / velocidade)
		else:
			if bool(dados["correndo"]):
				_parar_canal(id, &"arranque")
				for indice in range(4):
					_parar_canal(id, StringName("passos_%d" % indice))
			dados["passo"] = 0.0
		dados["correndo"] = movendo
		var parado: bool = estado in [&"parado", &"atordoado"]
		dados["idle"] = float(dados["idle"]) + delta if parado else 0.0
		if parado and float(dados["idle"]) >= 0.5 and _tempo >= float(dados["respiracao"]):
			var som: AudioStreamPlayer = _tocar(id, &"respiracao", &"respiracao", _volume(&"volume_respiracao_touro_db", -5.0))
			dados["respiracao"] = _tempo + (som.stream.get_length() if som != null else 4.0) + randf_range(0.2, 0.6)


func _evento(tipo: StringName, evento: Dictionary, id: int) -> void:
	if not _fontes.has(id):
		return
	var fonte: Node = instance_from_id(id) as Node if is_instance_id_valid(id) else null
	if not _audivel(fonte) or get_tree().paused:
		return
	var dados: Dictionary = _fontes[id]
	var acao: int = int(evento.get("acao_id", -1))
	if tipo == &"acao":
		if int(dados["acao_id"]) == acao:
			return
		dados["acao_id"] = acao
		dados["vistos"] = {}
		dados["correndo"] = false
		dados["idle"] = 0.0
		dados["respiracao"] = _tempo
		for canal in [&"preparacao", &"voz", &"respiracao", &"arranque"]:
			_parar_canal(id, canal)
		for indice in range(4):
			_parar_canal(id, StringName("passos_%d" % indice))
		var estado: StringName = StringName(evento.get("estado", &""))
		dados["estado"] = estado
		var voz: float = _volume(&"volume_vozes_touro_db", 2.0)
		match estado:
			&"dormindo":
				_parar_fonte(id)
			&"entrada":
				_tocar(id, &"voz", &"entrada", voz)
			&"morto":
				_parar_fonte(id)
				_tocar(id, &"morte", &"morte", voz)
			&"rugido":
				_tocar(id, &"preparacao", &"rugido_pre", voz)
			&"pisao", &"chifrada", &"coice", &"pulando":
				_tocar(id, &"voz", &"esforco", voz - 4.0)
			&"virando":
				_tocar(id, &"movimento", &"arrasto", _volume(&"volume_corrida_touro_db", -10.0))
				if _tempo >= float(dados["bufada"]):
					_tocar(id, &"voz", &"bufada", voz - 3.0)
					dados["bufada"] = _tempo + randf_range(4.0, 7.0)
		return
	if int(dados["acao_id"]) != acao:
		return
	if fonte.get("morto") == true and tipo != &"morte_queda":
		return
	# Sons de objetos acontecem varias vezes dentro da mesma acao.
	if tipo not in [&"tomate", &"tomate_queda", &"rocha_passagem", &"rocha_impacto", &"dano_contato"]:
		var chave: String = "%s:%d" % [tipo, int(evento.get("indice", 0))]
		var vistos: Dictionary = dados["vistos"]
		if vistos.has(chave):
			return
		vistos[chave] = true
	var impacto: float = _volume(&"volume_impactos_touro_db", -6.0)
	match tipo:
		&"corrida":
			if bool(evento.get("primeiro", false)) or bool(evento.get("ultimo", false)):
				_tocar(id, &"preparacao", &"corrida_aviso", _volume(&"volume_acoes_touro_db", -3.0))
		&"parede_impacto", &"parede_intermediaria":
			_parar_canal(id, &"arranque")
			_tocar(id, &"parede", &"parede_grande" if tipo == &"parede_impacto" else &"parede_pequena", impacto)
		&"rugido":
			_parar_canal(id, &"preparacao")
			# A abertura já possui sua própria voz, iniciada com Entrada.
			# Não a interrompe nem sobrepõe um segundo grito.
			if not bool(evento.get("na_entrada", false)):
				_tocar(id, &"voz", &"rugido", _volume(&"volume_vozes_touro_db", 2.0))
			_tocar(id, &"pressao", &"rugido_pressao", _volume(&"volume_ondas_touro_db", -9.0))
		&"pulo_saida":
			_tocar(id, &"pulo", &"pulo_saida", impacto)
		&"pouso":
			_parar_canal(id, &"pulo")
			_tocar(id, &"pouso", &"pouso", impacto)
		&"pisao_impacto":
			_tocar(id, &"pisao", &"pisao", impacto)
		&"chifrada", &"coice":
			_tocar(id, &"movimento", &"golpe_movimento", impacto)
		&"chifrada_acerto", &"coice_acerto", &"corrida_acerto":
			_tocar(id, &"acerto", &"golpe_batida", impacto)
		&"dano_contato":
			_tocar(id, &"contato", &"contato", impacto - 2.0)
		&"onda":
			_pool(id, &"ondas", &"onda", _volume(&"volume_ondas_touro_db", -9.0), 4)
		&"tomate", &"tomate_queda":
			_objeto(fonte, id, evento, &"tomate_impacto" if tipo == &"tomate" else &"tomate_queda", tipo == &"tomate")
		&"rocha_passagem", &"rocha_impacto":
			_objeto(fonte, id, evento, &"rocha_voo" if tipo == &"rocha_passagem" else &"rocha_impacto", tipo == &"rocha_impacto")
		&"morte_queda":
			_tocar(id, &"morte_queda", &"morte_queda", impacto)


func _objeto(fonte: Node, id: int, evento: Dictionary, banco: StringName, impacto: bool) -> void:
	var dados: Dictionary = _fontes[id]
	var tomate: bool = banco in [&"tomate_queda", &"tomate_impacto"]
	var espera: float = maxf(0.05, _volume(&"intervalo_som_tomates_touro", 0.12)) if tomate and impacto else 0.10
	if _tempo < float(dados[banco]):
		return
	var vozes: int = clampi(int(_volume(&"vozes_tomates_touro", 4.0)), 1, 8) if tomate and impacto else 2
	var volume: float = _volume(&"volume_tomates_touro_db", -14.0) if tomate else _volume(&"volume_rochas_touro_db", -10.0)
	var alcance: float = _volume(&"alcance_som_tomates_touro", 14.0) if tomate else 16.0
	if not impacto:
		volume -= 6.0
		alcance *= 0.65
	var alvo: Node3D = fonte.get("player") as Node3D
	if is_instance_valid(alvo):
		var ponto: Vector3 = evento.get("posicao", alvo.global_position)
		var distancia: float = Vector2(ponto.x - alvo.global_position.x, ponto.z - alvo.global_position.z).length()
		if distancia >= alcance:
			return
		volume += linear_to_db(maxf(0.05, 1.0 - distancia / maxf(0.01, alcance)))
	if _pool(id, banco, banco, volume, vozes) != null:
		dados[banco] = _tempo + espera


func _vida_alterada(vida: float, _maxima: float, id: int) -> void:
	if not _fontes.has(id):
		return
	var dados: Dictionary = _fontes[id]
	var antes: float = float(dados["vida"])
	dados["vida"] = vida
	var fonte: Node = instance_from_id(id) as Node if is_instance_id_valid(id) else null
	if vida <= 0.0 or antes < 0.0 or vida >= antes or not _audivel(fonte) or get_tree().paused:
		return
	if _tempo < float(dados["dano"]):
		return
	# Nao interrompe a voz do Rugido para confirmar um golpe comum.
	_tocar(id, &"dano", &"dano", _volume(&"volume_vozes_touro_db", 2.0) - 2.0)
	dados["dano"] = _tempo + INTERVALO_MUGIDO_DANO


func _morte_finalizada(id: int) -> void:
	if _fontes.has(id):
		_evento(&"morte_queda", {"acao_id": (_fontes[id] as Dictionary)["acao_id"]}, id)
