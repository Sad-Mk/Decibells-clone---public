extends Node
## godot --headless --path . res://tests/test_mosqueteiro_audio.tscn

const GerenteAudio = preload("res://Assets/Scripts/Systems/Audio/AudioManager.gd")


class GerenteTeste:
	extends GerenteAudio

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		_music_mode = &"game"
		_prepare_mosqueteiro_audio()
		set_process(false)


class MosqueteiroTeste:
	extends Node3D
	signal disparo_efetuado
	signal morreu
	var morto: bool = false
	var atacando: bool = true
	var aviso: Dictionary = {}

	func get_audio_warning_snapshot() -> Dictionary:
		return aviso


var verificacoes: int = 0
var falhas: int = 0


func _ready() -> void:
	call_deferred("_run")


func _check(condicao: bool, mensagem: String) -> void:
	verificacoes += 1
	if condicao:
		print("OK: ", mensagem)
	else:
		falhas += 1
		push_error(mensagem)


func _mosqueteiro(gerente: GerenteTeste, sala: int) -> MosqueteiroTeste:
	var fonte := MosqueteiroTeste.new()
	fonte.add_to_group(&"audio_mosqueteiro")
	fonte.set_meta(&"audio_room_id", sala)
	add_child(fonte)
	gerente._register_mosqueteiro_events(fonte)
	return fonte


func _playback_id(canal: AudioStreamPlayer) -> int:
	if not canal.has_stream_playback():
		return 0
	return canal.get_stream_playback().get_instance_id()


func _run() -> void:
	if AudioServer.get_bus_index(&"Enemies") < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, &"Enemies")
	var gerente := GerenteTeste.new()
	for nome in ["UIPlayer", "EnemyPlayer", "WeaponsPlayer"]:
		var audio := AudioStreamPlayer.new()
		audio.name = nome
		gerente.add_child(audio)
	add_child(gerente)
	gerente._active_music_room_id = 101
	gerente.volume_disparo_mosqueteiro_db = -4.0
	gerente.janela_salva_mosqueteiro = 0.08
	var primeiro := _mosqueteiro(gerente, 101)
	var segundo := _mosqueteiro(gerente, 101)
	var terceiro := _mosqueteiro(gerente, 101)
	var outra_sala := _mosqueteiro(gerente, 202)
	var canal := gerente._mosqueteiro_shot_player
	_check(canal.max_polyphony == 1 and canal.stream == gerente.attacking_mosqueteiro
		and not canal.stream is AudioStreamPolyphonic,
		"O canal de disparo e monofonico, sem vozes internas sobrepostas.")
	_check(canal.bus == &"Enemies" and canal.process_mode == Node.PROCESS_MODE_PAUSABLE,
		"O volume de inimigos e a pausa continuam controlando o audio.")

	segundo.aviso = {"restante": 0.3, "duracao": 4.5}
	gerente._update_mosqueteiro_warning(0.0)
	_check(gerente._mosqueteiro_warning_source_id == segundo.get_instance_id()
		and gerente._mosqueteiro_warning_player.max_polyphony == 1,
		"O bip continua representando somente o tiro mais iminente.")
	await get_tree().create_timer(0.05).timeout

	primeiro.disparo_efetuado.emit()
	var salva := _playback_id(canal)
	_check(salva != 0 and canal.playing and is_equal_approx(canal.volume_db, -4.0),
		"Um mosqueteiro toca o disparo imediatamente no volume configurado.")
	segundo.disparo_efetuado.emit()
	terceiro.disparo_efetuado.emit()
	for indice in range(16):
		terceiro.disparo_efetuado.emit()
	_check(_playback_id(canal) == salva and is_equal_approx(canal.volume_db, -4.0),
		"Varios sinais no mesmo quadro nao somam volume nem reiniciam o audio.")
	_check(gerente._mosqueteiro_warning_source_id == 0,
		"Mesmo um disparo agrupado encerra o aviso de sua propria fonte.")
	segundo.aviso.clear()

	gerente._update_mosqueteiro_audio(0.04)
	terceiro.disparo_efetuado.emit()
	_check(_playback_id(canal) == salva,
		"Uma pequena diferenca de tempo ainda pertence a mesma salva.")
	await get_tree().create_timer(0.1).timeout
	gerente._update_mosqueteiro_audio(0.05)
	primeiro.disparo_efetuado.emit()
	var disparo_separado := _playback_id(canal)
	_check(disparo_separado != 0 and disparo_separado != salva and canal.playing,
		"Um disparo posterior toca novamente sem sobrepor a cauda do anterior.")

	gerente._update_mosqueteiro_audio(0.1)
	outra_sala.disparo_efetuado.emit()
	segundo.morto = true
	segundo.disparo_efetuado.emit()
	_check(_playback_id(canal) == disparo_separado,
		"Fontes de outra sala e inimigos mortos nao reproduzem disparos.")
	var relogio: float = gerente._mosqueteiro_audio_time
	get_tree().paused = true
	gerente._update_mosqueteiro_audio(1.0)
	primeiro.disparo_efetuado.emit()
	get_tree().paused = false
	_check(_playback_id(canal) == disparo_separado
		and is_equal_approx(relogio, gerente._mosqueteiro_audio_time),
		"A pausa congela o relogio de audio e bloqueia novos disparos.")

	await get_tree().create_timer(0.1).timeout
	primeiro.disparo_efetuado.emit()
	var antes_troca := _playback_id(canal)
	await get_tree().create_timer(0.05).timeout
	gerente._active_music_room_id = 202
	outra_sala.disparo_efetuado.emit()
	_check(_playback_id(canal) != 0 and _playback_id(canal) != antes_troca,
		"A primeira salva de uma nova sala nao e suprimida pela anterior.")
	var antes_reset := _playback_id(canal)
	await get_tree().create_timer(0.05).timeout
	gerente._stop_mosqueteiro_audio()
	outra_sala.disparo_efetuado.emit()
	_check(_playback_id(canal) != 0 and _playback_id(canal) != antes_reset,
		"Ao reiniciar o contexto de jogo, o agrupamento de salvas e limpo.")
	var antes_menu := _playback_id(canal)
	gerente._music_mode = &"menu"
	gerente._update_mosqueteiro_audio(1.0)
	outra_sala.disparo_efetuado.emit()
	_check(_playback_id(canal) == antes_menu,
		"Nenhum disparo novo e reproduzido fora do modo de jogo.")

	# Deixa o servidor de audio liberar os playbacks interrompidos pelo teste.
	canal.stop()
	gerente._stop_mosqueteiro_audio()
	gerente.queue_free()
	await get_tree().create_timer(0.15).timeout
	print("AUDIO MOSQUETEIRO: %d verificacoes, %d falhas" % [verificacoes, falhas])
	get_tree().quit(1 if falhas > 0 else 0)
