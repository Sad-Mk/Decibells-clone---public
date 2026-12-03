extends CanvasLayer

signal ritmo_avaliado(instrumento: StringName, acertou: bool)

@onready var notes_container: Node2D = $FaixaNotas/NotesContainer
@onready var faixa_notas: Control = $FaixaNotas
@onready var fundo_faixa: Sprite2D = $Track/Sprite2D
@onready var spawn_timer: Timer = $SpawnTimer
@onready var resultado: Label = $resultado
@onready var combo_label: Label = $"combo-acerto"
@onready var animacao: AnimatedSprite2D = $HitZone/AnimatedSprite2D
@onready var spawn1: Marker2D = $spownNote
@onready var hit_center: CollisionShape2D = $HitZone/CollisionShape2D
# O AudioManager informa o BPM da faixa ativa. O Timer conserva o intervalo
# para o Player calcular a recarga do ataque; ele nao dispara as notas.
@export_range(1.0, 400.0, 0.1) var bpm: float = 162.0
@export_range(1.0, 2000.0, 1.0) var velocidade_notas: float = 300.0
@export_range(10.0, 200.0, 1.0) var janela_perfect_ms: float = 60.0
@export_range(-200.0, 200.0, 1.0) var calibracao_ritmo_ms: float = 0.0

var player: Node
var note_scene: PackedScene = preload("res://Assets/Scenes/UI/hud/sistema-ritmo/Note.tscn")
var notes_in_zone: Array[Area2D] = []
var combo: int = 0
var _scheduled_notes: Dictionary = {}
var _transport_generation: int = -1
var _music_time: float = 0.0
var _minimum_note_time: float = 0.0
var _last_bpm: float = -1.0
var _last_length: float = -1.0
var _last_first_beat: float = -1.0
var _last_travel: float = -1.0


func _enter_tree() -> void:
	add_to_group(&"audio_rhythm")


func _ready() -> void:
	spawn_timer.stop()
	spawn_timer.wait_time = 60.0 / maxf(1.0, bpm)
	_atualizar_limites_faixa()
	# O sinal apenas invalida a programacao; a proxima leitura ja usa a musica nova.
	AudioManager.relogio_ritmo_alterado.connect(_on_music_clock_changed)
	_update_notes_from_music()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_UNPAUSED:
		_transport_generation = -1


func _on_music_clock_changed() -> void:
	_transport_generation = -1


func _process(_delta: float) -> void:
	_update_notes_from_music()
	combo_label.text = "Combo: " + str(combo)


func _update_notes_from_music() -> void:
	_atualizar_limites_faixa()
	if get_tree().paused:
		return
	var snapshot: Dictionary = AudioManager.get_rhythm_snapshot()
	if not bool(snapshot.get("active", false)):
		_clear_notes()
		_transport_generation = -1
		return

	bpm = maxf(1.0, float(snapshot["bpm"]))
	var interval: float = 60.0 / bpm
	spawn_timer.wait_time = interval
	spawn_timer.stop()
	_music_time = float(snapshot["time"]) + calibracao_ritmo_ms / 1000.0
	var length: float = float(snapshot["length"])
	var first_beat: float = float(snapshot["first_beat"])
	var generation: int = int(snapshot["generation"])
	var velocity: float = maxf(1.0, velocidade_notas)
	var travel: float = spawn1.global_position.distance_to(hit_center.global_position) / velocity
	if (
		generation != _transport_generation
		or not is_equal_approx(bpm, _last_bpm)
		or not is_equal_approx(length, _last_length)
		or not is_equal_approx(first_beat, _last_first_beat)
		or not is_equal_approx(travel, _last_travel)
	):
		_clear_notes()
		_transport_generation = generation
		_last_bpm = bpm
		_last_length = length
		_last_first_beat = first_beat
		_last_travel = travel
		# Da o percurso completo ao entrar, trocar de musica ou retomar a pausa.
		_minimum_note_time = _music_time + travel

	var window: float = _obter_janela_perfect_segundos()
	var cleanup_margin: float = maxf(0.6, window + 0.05)
	for key in _scheduled_notes.keys():
		var record: Dictionary = _scheduled_notes[key]
		var note: Area2D = null
		if is_instance_valid(record["note"]):
			note = record["note"] as Area2D
		if _music_time > float(record["target"]) + cleanup_margin:
			if is_instance_valid(note) and not note.is_queued_for_deletion():
				note.queue_free()
			_scheduled_notes.erase(key)
		elif is_instance_valid(note) and not note.is_queued_for_deletion():
			note.call(&"atualizar_tempo_musica", _music_time, cleanup_margin)

	# Considera os dois lados do loop: uma nota da proxima volta pode precisar
	# aparecer antes de a musica atual terminar.
	var from_time: float = maxf(0.0, _music_time - window)
	var until_time: float = maxf(0.0, _music_time + travel)
	var first_cycle: int = floori(from_time / length) if length > 0.0 else 0
	var last_cycle: int = floori(until_time / length) if length > 0.0 else 0
	for cycle in range(first_cycle, last_cycle + 1):
		var cycle_start: float = cycle * length
		var first_index: int = maxi(0, ceili((from_time - cycle_start - first_beat) / interval))
		var last_index: int = floori((until_time - cycle_start - first_beat) / interval)
		for beat in range(first_index, last_index + 1):
			var relative_time: float = first_beat + beat * interval
			if length > 0.0 and relative_time >= length - 0.000001:
				continue
			var target: float = cycle_start + relative_time
			if target < _minimum_note_time:
				continue
			var key: String = "%d:%d" % [cycle, beat]
			if _scheduled_notes.has(key):
				continue
			var note := note_scene.instantiate() as Area2D
			if note == null:
				push_error("SistemaRitmo: a cena Note precisa ter raiz Area2D.")
				return
			notes_container.add_child(note)
			if not note.has_method(&"configurar_ritmo"):
				note.queue_free()
				push_error("SistemaRitmo: atualize tambem o script da cena Note com o Note.gd recebido.")
				return
			note.call(&"configurar_ritmo", target, spawn1.global_position, hit_center.global_position, velocity, cleanup_margin)
			note.call(&"atualizar_tempo_musica", _music_time, cleanup_margin)
			_scheduled_notes[key] = {"note": note, "target": target, "consumed": false}


func _atualizar_limites_faixa() -> void:
	# Recorta somente o desenho. Notas atrasadas continuam válidas na janela
	# ampliada de Ritmo, sem aparecer fora da arte da barra nem perder sincronismo.
	var retangulo: Rect2 = fundo_faixa.global_transform * fundo_faixa.get_rect()
	retangulo.position.x += 64.0
	retangulo.size.x -= 64.0
	faixa_notas.position = retangulo.position
	faixa_notas.size = retangulo.size


func _clear_notes() -> void:
	for record in _scheduled_notes.values():
		if is_instance_valid(record["note"]):
			var note := record["note"] as Area2D
			if not note.is_queued_for_deletion():
				note.queue_free()
	_scheduled_notes.clear()
	notes_in_zone.clear()


func _get_perfect_note() -> Area2D:
	var closest: Area2D = null
	var best_distance: float = _obter_janela_perfect_segundos()
	for record in _scheduled_notes.values():
		if bool(record["consumed"]):
			continue
		if not is_instance_valid(record["note"]):
			continue
		var note := record["note"] as Area2D
		if note.is_queued_for_deletion():
			continue
		var distance: float = absf(_music_time - float(record["target"]))
		if distance <= best_distance:
			best_distance = distance
			closest = note
	return closest

# ============================================================
# MELHORIA DE RITMO - MARGEM DE ERRO
# ============================================================

func _obter_janela_perfect_segundos() -> float:
	# Janela de tempo original, convertida de milissegundos.
	var janela_base: float = maxf(
		janela_perfect_ms,
		0.0
	) / 1000.0

	# O bônus é um acréscimo em segundos e independe da presença do menu.
	return janela_base + ProgressionManager.obter_bonus_categoria("ritmo", "margem_erro")

func verificar_timing(instrumento: StringName = &"") -> Dictionary:
	if instrumento == &"":
		instrumento = StringName(Global.save_data["weapons"]["ativa"])
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("Player3d")
		if not is_instance_valid(player):
			player = get_tree().get_first_node_in_group("Player")

	# Consulta o audio no momento do ataque, sem depender da ultima consulta fisica.
	_update_notes_from_music()
	var note: Area2D = _get_perfect_note()
	if note == null:
		resultado.text = "MISS"
		combo = 0
		if is_instance_valid(player):
			player.lose_breath(5)
		ritmo_avaliado.emit(instrumento, false)
		return {"resultado": "miss", "critico": false, "multiplicador": 1.0}

	for record in _scheduled_notes.values():
		if record["note"] == note:
			record["consumed"] = true
			record["note"] = null
			break
	notes_in_zone.erase(note)
	note.queue_free()
	animacao.play("acerto")
	combo += 1
	if is_instance_valid(player):
		player.gain_breath(5)
	resultado.text = "PERFECT"
	ritmo_avaliado.emit(instrumento, true)
	return {"resultado": "perfect", "critico": true, "multiplicador": 1.0}


func _spawn_note() -> void:
	# Compatibilidade com eventuais conexoes antigas do SpawnTimer no editor.
	_update_notes_from_music()


func _on_hit_zone_area_entered(area: Area2D) -> void:
	if area not in notes_in_zone:
		notes_in_zone.append(area)


func _on_hit_zone_area_exited(area: Area2D) -> void:
	notes_in_zone.erase(area)
