extends Node

# Muda ao trocar a musica ou retomar o jogo; o HUD refaz a antecipacao das notas.
signal relogio_ritmo_alterado
signal metronome_volume_changed(level: float)
signal rhythm_feedback_mode_changed(mode: int)
## Emitido quando o efeito de palmas é reproduzido na arena do Touro.
signal aplausos_touro_iniciados(sala_id: int)

enum RhythmFeedbackMode { NORMAL, NO_FEEDBACK, NO_WRONG_NOTES }

const EXTRA_AUDIO_SETTINGS_PATH := "user://audio_extra_settings.cfg"

var _metronome_volume: float = 1.0
var _rhythm_feedback_mode: int = RhythmFeedbackMode.NORMAL
var _extra_audio_settings_dirty: bool = false
var _extra_audio_save_timer: Timer

# Nomes exatos dos buses usados no script original.
const BUS_MASTER: StringName = &"Master"
const BUS_GENERAL: StringName = &"GameMaster"
const BUS_MUSIC: StringName = &"Music"
const BUS_ENEMIES: StringName = &"Enemies"
const BUS_WEAPONS: StringName = &"Weapons"
const BUS_SFX: StringName = &"Sfx"

# Grupos configurados no editor, sem depender do nome do botao.
const GROUP_NEW_GAME: StringName = &"audio_new_game"
const GROUP_SILENT: StringName = &"audio_silent"
const GROUP_CARCERE: StringName = &"audio_carcere"
const GROUP_FANTASMA: StringName = &"audio_fantasma"
const GROUP_TOUREIRO: StringName = &"audio_toureiro"
const GROUP_MOSQUETEIRO: StringName = &"audio_mosqueteiro"
const GROUP_CARCEREIRO: StringName = &"audio_carcereiro"
const GROUP_PLAYER_AUDIO: StringName = &"audio_player"
const GROUP_RHYTHM_AUDIO: StringName = &"audio_rhythm"
const GROUP_DOOR_AUDIO: StringName = &"audio_door"
const GROUP_SAVE_AUDIO: StringName = &"audio_save"
const GROUP_SKELETON_AUDIO: StringName = &"audio_skeleton"
const GROUP_TOURO_AUDIO: StringName = &"audio_touro"

# Os scripts de jogo emitem estes sinais quando a acao for confirmada.
const PLAYER_EVENTS: Dictionary = {
	&"dash_iniciado": &"play_dash_sound",
	&"dano_recebido": &"play_damage_sound",
	&"morreu": &"play_death_sound",
	&"ataque_sem_folego": &"play_empty_inspiration_sound",
}
const DOOR_EVENTS: Dictionary = {
	&"abertura_iniciada": &"play_door_open_sound",
	&"fechamento_iniciado": &"play_door_close_sound",
}
const SAVE_EVENTS: Dictionary = {
	&"save_excluido": &"play_delete_save_sound",
}

# O ataque oferece um som ao iniciar; idle oferece ao entrar no estado.
# Acerto, erro, morte e movimento nao repetem a mesma vocalizacao.
const CARCERE_EVENTS: Dictionary = {
	&"ataque_iniciado": &"play_carcere_attack_sound",
	&"entrou_idle": &"play_idle_carcere_sound",
}
const FANTASMA_EVENTS: Dictionary = {
	&"entrou_idle": &"play_idle_fantasma_sound",
	&"preparacao_ataque_iniciada": &"play_fantasma_windup_sound",
	&"preparacao_ataque_encerrada": &"stop_fantasma_windup_sound",
}
const TOUREIRO_EVENTS: Dictionary = {
	&"entrou_idle": &"play_idle_toureiro_sound",
	&"ataque_iniciado": &"play_toureiro_attack_sound",
	&"som_ataque_encerrado": &"stop_toureiro_attack_sound",
}
const MOSQUETEIRO_EVENTS: Dictionary = {
	&"entrou_idle": &"play_idle_mosqueteiro_sound",
	&"disparo_efetuado": &"play_mosqueteiro_attack_sound",
	&"morreu": &"_on_mosqueteiro_exiting",
}

const CARCEREIRO_EVENTS: Dictionary = {
	&"entrou_idle": &"play_idle_carcereiro_sound",
	&"corte_rapido_iniciado": &"play_carcereiro_quick_sound",
	&"preparacao_dash_iniciada": &"play_carcereiro_windup_sound",
	&"impacto_dash": &"play_carcereiro_bump_sound",
	&"grito_iniciado": &"play_carcereiro_scream_sound",
	&"comandar_iniciado": &"play_carcereiro_command_sound",
	&"morreu": &"_on_carcereiro_exiting",
}

@export_category("Sons do Touro")
@export_range(-40.0, 6.0, 0.5) var volume_acoes_touro_db: float = -3.0
@export_range(-40.0, 6.0, 0.5) var volume_corrida_touro_db: float = -10.0
@export_range(-40.0, 6.0, 0.5) var volume_impactos_touro_db: float = -6.0
@export_range(-40.0, 6.0, 0.5) var volume_ondas_touro_db: float = -9.0
@export_range(-40.0, 6.0, 0.5) var volume_rochas_touro_db: float = -10.0
@export_range(-40.0, 6.0, 0.5) var volume_tomates_touro_db: float = -14.0
@export_range(0.05, 1.0, 0.01) var intervalo_som_tomates_touro: float = 0.12
@export_range(1.0, 40.0, 0.5) var alcance_som_tomates_touro: float = 14.0
@export_range(1, 8, 1) var vozes_tomates_touro: int = 4

@export_range(-40.0, 6.0, 0.5) var volume_vozes_touro_db: float = 2.0
@export_range(-40.0, 6.0, 0.5) var volume_respiracao_touro_db: float = -5.0
@export_range(0.10, 1.0, 0.01) var intervalo_passos_touro: float = 0.28
# Compatibilidade com cenas que guardaram os marcos dos WAVs antigos.
# Os arquivos novos sao independentes e usam os eventos reais de cada acao.
var salto_audio_touro: float = 0.5
var pouso_audio_touro: float = 2.1
var pisao_audio_touro: float = 1.4
var parede_audio_touro: float = 4.0

@export_category("Sons do Carcereiro")
@export_range(0.0, 1.0, 0.05) var chance_idle_carcereiro: float = 0.25
@export_range(0.0, 60.0, 0.5) var intervalo_idle_carcereiro_min: float = 8.0
@export_range(0.0, 60.0, 0.5) var intervalo_idle_carcereiro_max: float = 14.0
@export_range(0.0, 30.0, 0.25) var silencio_idle_carcereiro: float = 3.0
@export_range(-40.0, 6.0, 0.5) var volume_idle_carcereiro_db: float = 0.0
@export_range(-40.0, 6.0, 0.5) var volume_acoes_carcereiro_db: float = 0.0
@export_range(-40.0, 6.0, 0.5) var volume_corrida_carcereiro_db: float = -6.0
@export_range(0.1, 3.0, 0.05) var velocidade_som_dash_carcereiro: float = 1.5

@export_category("Vocalizações do Cárcere")
@export_range(0.0, 1.0, 0.05) var chance_ataque_carcere: float = 0.5
# Mantem o nome anterior no Inspector; agora controla apenas as entradas em idle.
@export_range(0.0, 1.0, 0.05) var chance_vocalizacao_carcere: float = 0.25
@export_range(0.0, 60.0, 0.5) var intervalo_carcere_min: float = 8.0
@export_range(0.0, 60.0, 0.5) var intervalo_carcere_max: float = 14.0
# Silencio entre vocalizacoes de quaisquer Carceres, contado apos o som acabar.
@export_range(0.0, 30.0, 0.25) var intervalo_ambiente_global: float = 3.0

@export_category("Vocalizações do Fantasma")
@export_range(0.0, 1.0, 0.05) var chance_idle_fantasma: float = 0.25
@export_range(0.0, 60.0, 0.5) var intervalo_idle_fantasma_min: float = 8.0
@export_range(0.0, 60.0, 0.5) var intervalo_idle_fantasma_max: float = 14.0
@export_range(0.0, 30.0, 0.25) var silencio_idle_fantasma: float = 3.0
@export_range(-40.0, 6.0, 0.5) var volume_idle_fantasma_db: float = 0.0
@export_range(-40.0, 6.0, 0.5) var volume_windup_fantasma_db: float = 0.0

@export_category("Sons do Esqueleto Toureiro")
@export_range(0.0, 1.0, 0.05) var chance_idle_toureiro: float = 0.25
@export_range(0.0, 60.0, 0.5) var intervalo_idle_toureiro_min: float = 8.0
@export_range(0.0, 60.0, 0.5) var intervalo_idle_toureiro_max: float = 14.0
@export_range(0.0, 30.0, 0.25) var silencio_idle_toureiro: float = 3.0
@export_range(-40.0, 6.0, 0.5) var volume_idle_toureiro_db: float = 0.0
@export_range(-40.0, 6.0, 0.5) var volume_ataque_toureiro_db: float = 0.0

@export_category("Sons do Mosqueteiro")
@export_range(0.0, 1.0, 0.05) var chance_idle_mosqueteiro: float = 0.25
@export_range(0.0, 60.0, 0.5) var intervalo_idle_mosqueteiro_min: float = 8.0
@export_range(0.0, 60.0, 0.5) var intervalo_idle_mosqueteiro_max: float = 14.0
@export_range(0.0, 30.0, 0.25) var silencio_idle_mosqueteiro: float = 3.0
@export_range(0.05, 3.0, 0.01) var intervalo_aviso_mosqueteiro_inicial: float = 0.9
@export_range(0.05, 1.0, 0.01) var intervalo_aviso_mosqueteiro_final: float = 0.12
## Disparos quase simultaneos da mesma sala compartilham um unico estampido.
@export_range(0.01, 0.25, 0.01) var janela_salva_mosqueteiro: float = 0.08
@export_range(-40.0, 6.0, 0.5) var volume_idle_mosqueteiro_db: float = 0.0
@export_range(-40.0, 6.0, 0.5) var volume_disparo_mosqueteiro_db: float = 0.0
@export_range(-40.0, 6.0, 0.5) var volume_aviso_mosqueteiro_db: float = -6.0

@export_category("Música de jogo")
@export_range(0.0, 10.0, 0.1) var tempo_entrada_batalha: float = 1.5
@export_range(0.0, 30.0, 0.5) var tempo_saida_batalha: float = 8.0
@export_range(-40.0, 6.0, 0.5) var volume_musica_jogo_db: float = -6.0
# Ajuste relativo aplicado so ao tema, preservando metronomo e solos.
@export_range(-40.0, 6.0, 0.5) var ajuste_volume_musica_carcereiro_db: float = -6.0
@export_range(0.0, 15.0, 0.1) var tempo_entrada_musica_carcereiro: float = 3.0

@export_category("Ritmo e solos")
@export_range(1.0, 400.0, 0.1) var bpm_normal: float = 162.0
@export_range(1.0, 400.0, 0.1) var bpm_carcereiro: float = 162.0
@export_range(1.0, 400.0, 0.1) var bpm_boss: float = 162.0
# Segundos entre o inicio de cada arquivo e o primeiro clique do metronomo.
@export_range(0.0, 30.0, 0.001) var primeira_batida_normal: float = 0.0
@export_range(0.0, 30.0, 0.001) var primeira_batida_carcereiro: float = 0.0
@export_range(0.0, 30.0, 0.001) var primeira_batida_boss: float = 0.0
@export_range(0.1, 8.0, 0.1) var duracao_solo_em_batidas: float = 1.0
@export_range(-40.0, 6.0, 0.5) var volume_solos_db: float = 0.0
@export var metronomo_ativo: bool = true
@export_range(-40.0, 6.0, 0.5) var volume_metronomo_db: float = -10.0
@export_range(0.001, 0.1, 0.001) var ataque_solo_segundos: float = 0.008
@export_range(0.001, 0.2, 0.001) var saida_solo_segundos: float = 0.03

@export_category("Ambientes das salas")
@export_range(1.0, 180.0, 1.0) var intervalo_ambiente_min: float = 30.0
@export_range(1.0, 180.0, 1.0) var intervalo_ambiente_max: float = 60.0
@export_range(0.0, 1.0, 0.05) var chance_ossos_com_esqueleto: float = 0.4
@export_range(-40.0, 6.0, 0.5) var volume_ambiente_db: float = -6.0
@export_category("Plateia do Touro")
@export_range(0.0, 30.0, 0.5) var intervalo_aplausos_touro: float = 8.0
@export_range(-40.0, 6.0, 0.5) var volume_aplausos_db: float = 0.0
# Podem ser atribuidos no Inspector; vazio procura .wav, .mp3 e .ogg pelo nome.
@export var aplausos_touro: Array[AudioStream] = []

@onready var ui_player: AudioStreamPlayer = $UIPlayer
@onready var enemy_player: AudioStreamPlayer = $EnemyPlayer
@onready var weapons_player: AudioStreamPlayer = $WeaponsPlayer

# Estes dois nodes sao encontrados ou criados automaticamente no _ready.
var player_sfx: AudioStreamPlayer
var world_sfx: AudioStreamPlayer

# MUSICA: dupla sincronizada padrao e faixas completas dos chefes.
var combatBaseTheme_music: AudioStream = preload("res://Assets/Audio/Music/CombatBaseTheme.mp3")
var inBattleTheme_music: AudioStream = preload("res://Assets/Audio/Music/InBattleTheme.mp3")
var carcereiroTheme_music: AudioStream = preload("res://Assets/Audio/Music/Carcereiro Fight/InBattleCarcereiro.mp3")
var bossFightTheme_music: AudioStream = preload("res://Assets/Audio/Music/Boss Fight Theme/BossFightTheme.mp3")

var normalMetronome_music: AudioStream = preload("res://Assets/Audio/Music/SoloTrack/Metronome.wav")
var normalTambourine_music: AudioStream = preload("res://Assets/Audio/Music/SoloTrack/TambourineSoloTrack.wav")
var normalTrumpet_music: AudioStream = preload("res://Assets/Audio/Music/SoloTrack/TrumpetSoloTrack.wav")
var normalViolin_music: AudioStream = preload("res://Assets/Audio/Music/SoloTrack/ViolinSoloTrack.wav")
var carcereiroMetronome_music: AudioStream = preload("res://Assets/Audio/Music/Carcereiro Fight/SFX - MetronomoCarcereiro.wav")
var carcereiroTambourine_music: AudioStream = preload("res://Assets/Audio/Music/Carcereiro Fight/TambourineSoloTrackCarcereiro.wav")
var carcereiroTrumpet_music: AudioStream = preload("res://Assets/Audio/Music/Carcereiro Fight/TrumpetSoloTrackCarcereiro.wav")
var carcereiroViolin_music: AudioStream = preload("res://Assets/Audio/Music/Carcereiro Fight/ViolinSoloTrackCarcereiro.wav")
var bossMetronome_music: AudioStream = preload("res://Assets/Audio/Music/Boss Fight Theme/Boss fight-Metronome.wav")
var bossTambourine_music: AudioStream = preload("res://Assets/Audio/Music/Boss Fight Theme/Boss fight-Tambourine.wav")
var bossTrumpet_music: AudioStream = preload("res://Assets/Audio/Music/Boss Fight Theme/Boss fight-Trumpet.wav")
var bossViolin_music: AudioStream = preload("res://Assets/Audio/Music/Boss Fight Theme/Boss fight-Violin.wav")

var button_sound: AudioStream = preload("res://Assets/Audio/SFX/SFX - Button.wav")
var hover_sound: AudioStream = preload("res://Assets/Audio/SFX/SFX - Hover.wav")
var option_sound: AudioStream = preload("res://Assets/Audio/SFX/SFX - OptionButton.wav")
var slider_sound: AudioStream = preload("res://Assets/Audio/SFX/SFX - Slider.wav")
# Compatibilidade com chamadas antigas: estes botoes usam o clique comum.
var newGame_sound: AudioStream = button_sound
var switch_sound: AudioStream = button_sound

# PLAYER: uma variacao aleatoria por avanco ou dano recebido.
var dash_sound: Array[AudioStream] = [
	preload("res://Assets/Audio/SFX/Player/SFX-2 - Dash1.wav"),
	preload("res://Assets/Audio/SFX/Player/SFX-2 - Dash2.wav"),
	preload("res://Assets/Audio/SFX/Player/SFX-2 - Dash3.wav"),
]
var damage_sound: Array[AudioStream] = [
	preload("res://Assets/Audio/SFX/Player/SFX-2 - Hit1.wav"),
	preload("res://Assets/Audio/SFX/Player/SFX-2 - Hit2.wav"),
	preload("res://Assets/Audio/SFX/Player/SFX-2 - Hit3.wav"),
]
var death_sound: AudioStream = preload("res://Assets/Audio/SFX/Player/SFX - DeathSound.wav")
var emptyInspiration_sound: AudioStream = preload("res://Assets/Audio/SFX/Player/SFX-2 - EmptyInspiration.wav")

# INSTRUMENTOS: troca especifica e uma variacao aleatoria por MISS.
var tambourineSwitch_sound: AudioStream = preload("res://Assets/Audio/SFX/Player/SFX - WeaponSwitchTambourine.wav")
var trumpetSwitch_sound: AudioStream = preload("res://Assets/Audio/SFX/Player/SFX - WeaponSwitchTrumpet.wav")
var violinSwitch_sound: AudioStream = preload("res://Assets/Audio/SFX/Player/SFX - WeaponSwitchViolin.wav")
var tambourineMiss_sound: Array[AudioStream] = [
	preload("res://Assets/Audio/SFX/Player/SFX - TambourineMiss1.wav"),
	preload("res://Assets/Audio/SFX/Player/SFX - TambourineMiss2.wav"),
	preload("res://Assets/Audio/SFX/Player/SFX - TambourineMiss3.wav"),
]
var trumpetMiss_sound: Array[AudioStream] = [
	preload("res://Assets/Audio/SFX/Player/SFX - TrumpetMiss1.wav"),
	preload("res://Assets/Audio/SFX/Player/SFX - TrumpetMiss2.wav"),
	preload("res://Assets/Audio/SFX/Player/SFX - TrumpetMiss3.wav"),
]
var violinMiss_sound: Array[AudioStream] = [
	preload("res://Assets/Audio/SFX/Player/SFX - ViolinMiss1.wav"),
	preload("res://Assets/Audio/SFX/Player/SFX - ViolinMiss2.wav"),
	preload("res://Assets/Audio/SFX/Player/SFX - ViolinMiss3.wav"),
]

# PORTAS / SAVE
var doorOpen_sound: AudioStream = preload("res://Assets/Audio/SFX/SFX - GateOpen.wav")
var doorClose_sound: AudioStream = preload("res://Assets/Audio/SFX/SFX - GateClose.wav")
var deleteSave_sound: AudioStream = preload("res://Assets/Audio/SFX/SFX - DeleteSave.wav")

var attacking_carcere: Array[AudioStream] = [
	preload("res://Assets/Audio/SFX/Enemies/Carcere/SFX-2 - CarcereAttack1.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Carcere/SFX-2 - CarcereAttack2.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Carcere/SFX-2 - CarcereAttack3.wav"),
]
var idle_carcere: Array[AudioStream] = [
	preload("res://Assets/Audio/SFX/Enemies/Carcere/SFX-2 - CarcereIdle1.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Carcere/SFX-2 - CarcereIdle2.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Carcere/SFX-2 - CarcereIdle3.wav"),
]

var idle_fantasma: Array[AudioStream] = [
	preload("res://Assets/Audio/SFX/Enemies/Fantasma/SFX-2 - FantasmaIdle1.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Fantasma/SFX-2 - FantasmaIdle2.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Fantasma/SFX-2 - FantasmaIdle3.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Fantasma/SFX-2 - FantasmaIdle4.wav"),
]
var windup_fantasma: AudioStream = preload("res://Assets/Audio/SFX/Enemies/Fantasma/SFX-2 - FantasmaWindUp1.wav")
var _fantasma_idle_player: AudioStreamPlayer
var _fantasma_windup_players: Dictionary = {}
var _fantasma_audio_time: float = 0.0
var _fantasma_idle_silence_remaining: float = 0.0
var _fantasma_idle_source_id: int = 0
var _fantasma_last_idle: AudioStream

var idle_toureiro: Array[AudioStream] = [
	preload("res://Assets/Audio/SFX/Enemies/Toureiro/SFX-2 - ToureiroIdle1.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Toureiro/SFX-2 - ToureiroIdle2.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Toureiro/SFX-2 - ToureiroIdle3.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Toureiro/SFX-2 - ToureiroIdle4.wav"),
]
var attacking_toureiro: Array[AudioStream] = [
	preload("res://Assets/Audio/SFX/Enemies/Toureiro/SFX-2 ToureiroAttack1.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Toureiro/SFX-2 ToureiroAttack2.wav"),
]
var _toureiro_idle_player: AudioStreamPlayer
var _toureiro_attack_players: Dictionary = {}
var _toureiro_audio_time: float = 0.0
var _toureiro_idle_silence_remaining: float = 0.0
var _toureiro_idle_source_id: int = 0
var _toureiro_last_idle: AudioStream

var idle_mosqueteiro: Array[AudioStream] = [
	preload("res://Assets/Audio/SFX/Enemies/Mosqueteiro/SFX-2 - MosqueteiroIdle1.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Mosqueteiro/SFX-2 - MosqueteiroIdle2.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Mosqueteiro/SFX-2 - MosqueteiroIdle3.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Mosqueteiro/SFX-2 - MosqueteiroIdle4.wav"),
	preload("res://Assets/Audio/SFX/Enemies/Mosqueteiro/SFX-2 - MosqueteiroIdle5.wav"),
]
var attacking_mosqueteiro: AudioStream = preload("res://Assets/Audio/SFX/Enemies/Mosqueteiro/SFX-2 - MosqueteiroAttack.wav")
var warning_mosqueteiro: AudioStream = preload("res://Assets/Audio/SFX/Enemies/Mosqueteiro/SFX-2 - MosqueteiroWarning.wav")
var _mosqueteiro_idle_player: AudioStreamPlayer
var _mosqueteiro_warning_player: AudioStreamPlayer
var _mosqueteiro_shot_player: AudioStreamPlayer
var _mosqueteiro_audio_time: float = 0.0
var _mosqueteiro_idle_silence_remaining: float = 0.0
var _mosqueteiro_idle_source_id: int = 0
var _mosqueteiro_last_idle: AudioStream
var _mosqueteiro_warning_source_id: int = 0
var _mosqueteiro_warning_phase: float = 0.0
var _mosqueteiro_ultimo_disparo_time: float = -INF
var _mosqueteiro_ultima_sala_disparo: int = -1

const CARCEREIRO_AUDIO_DIR: String = "res://Assets/Audio/SFX/Enemies/Carcereiro/"
var _carcereiro_sounds: Dictionary = {}
var _carcereiro_run_sound: AudioStream
var _carcereiro_idle_player: AudioStreamPlayer
var _carcereiro_action_players: Dictionary = {}
var _carcereiro_run_players: Dictionary = {}
var _carcereiro_audio_time: float = 0.0
var _carcereiro_idle_silence_remaining: float = 0.0
var _carcereiro_idle_source_id: int = 0
var _carcereiro_last_idle: AudioStream

const TOURO_AUDIO_SCRIPT = preload("res://Assets/Scripts/Systems/Audio/TouroAudio.gd")
var _touro_audio: Node

var sad_ambient_sounds: Array[AudioStream] = [
	preload("res://Assets/Audio/Ambient/SFX-2 - SadAmbient1.wav"),
	preload("res://Assets/Audio/Ambient/SFX-2 - SadAmbient2.wav"),
	preload("res://Assets/Audio/Ambient/SFX-2 - SadAmbient3.wav"),
	preload("res://Assets/Audio/Ambient/SFX-2 - SadAmbient4.wav"),
	preload("res://Assets/Audio/Ambient/SFX-2 - SadAmbient5.wav"),
]
var skeleton_ambient_sounds: Array[AudioStream] = [
	preload("res://Assets/Audio/Ambient/SFX-2 - SkeletonAmbient1.wav"),
	preload("res://Assets/Audio/Ambient/SFX-2 - SkeletonAmbient2.wav"),
]
var _ambient_player: AudioStreamPlayer
var _applause_player: AudioStreamPlayer
var _ambient_remaining: float = 0.0
var _applause_remaining: float = 0.0
var _ambient_is_skeleton: bool = false
var _ambient_room_id: int = 0

var _carcere_voice_player: AudioStreamPlayer
var _carcere_audio_time: float = 0.0
var _carcere_silence_remaining: float = 0.0
var _carcere_manual_next_time: float = 0.0
var _carcere_voice_source_id: int = 0
var _carcere_last_variation: Dictionary = {}

var _menu_music_player: AudioStreamPlayer
var _game_music_player: AudioStreamPlayer
var _carcereiro_music_player: AudioStreamPlayer
var _boss_music_player: AudioStreamPlayer
var _game_music_stream: AudioStreamSynchronized
var _battle_music_tween: Tween
var _profile_music_tween: Tween
var _battle_music_level: float = 0.0
var _battle_music_target: float = -1.0
var _music_mode: StringName = &""
var _combat_music_rooms: Dictionary = {}
var _active_music_room_id: int = 0
var _music_profile: StringName = &""
# Ganhos da dupla padrao, Carcereiro e boss, respectivamente.
var _music_mix: Vector3 = Vector3(1.0, 0.0, 0.0)
const SOLO_INDEX: Dictionary = {&"pandeiro": 2, &"trompete": 3, &"violino": 4}
const METRONOME_INDEX: int = 5
var _music_streams: Dictionary = {}
var _music_players: Dictionary = {}
var _music_lengths: Dictionary = {}
var _music_clocks: Dictionary = {}
var _solo_until: Dictionary = {&"pandeiro": -1.0, &"trompete": -1.0, &"violino": -1.0}
var _solo_levels: Dictionary = {&"pandeiro": 0.0, &"trompete": 0.0, &"violino": 0.0}
var _rhythm_generation: int = 0
var _audio_output_latency: float = 0.0
var _music_bus_gain: float = 1.0
var _weapons_bus_gain: float = 1.0
var _music_was_paused: bool = false
var _general_volume_ready: bool = false


func _ready() -> void:
	_prepare_general_volume_bus()
	# A interface continua ativa; o conjunto musical de jogo pausa sincronizado.
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -100
	_audio_output_latency = AudioServer.get_output_latency()
	# UI e player continuam na pausa: o som de morte pode terminar na tela de morte.
	ui_player.process_mode = Node.PROCESS_MODE_ALWAYS
	player_sfx = _get_or_create_effect_player(&"PlayerSFX")
	world_sfx = _get_or_create_effect_player(&"WorldSFX")
	player_sfx.process_mode = Node.PROCESS_MODE_ALWAYS
	_prepare_effect_player(ui_player, BUS_SFX, 16)
	_prepare_effect_player(enemy_player, BUS_ENEMIES, 32)
	_prepare_effect_player(weapons_player, BUS_WEAPONS, 32)
	_prepare_effect_player(player_sfx, BUS_SFX, 16)
	_prepare_effect_player(world_sfx, BUS_SFX, 16)
	# Conserva a pausa dos efeitos de mundo mesmo com o relogio sempre ativo.
	for effect_player in [enemy_player, weapons_player, world_sfx]:
		effect_player.process_mode = Node.PROCESS_MODE_PAUSABLE

	_load_extra_audio_settings()
	_prepare_extra_audio_settings_timer()
	_prepare_music_system()
	_prepare_ambient_audio()
	_prepare_carcere_audio()
	_prepare_fantasma_audio()
	_prepare_toureiro_audio()
	_prepare_mosqueteiro_audio()
	_prepare_carcereiro_audio()
	_prepare_touro_audio()

	for bus_name in [BUS_MASTER, BUS_MUSIC, BUS_ENEMIES, BUS_WEAPONS, BUS_SFX]:
		if AudioServer.get_bus_index(bus_name) == -1:
			push_warning("AudioManager: bus '%s' nao encontrado." % bus_name)

	# Registra cenas futuras e tambem os controles que ja existem.
	get_tree().node_added.connect(_on_node_added)
	get_tree().scene_changed.connect(_refresh_music_scene)
	_scan_tree.call_deferred(get_tree().root)
	_refresh_music_scene.call_deferred()


func _process(delta: float) -> void:
	if _music_mode != &"game":
		return
	_update_ambient_audio(delta)
	_update_carcere_audio(delta)
	_update_fantasma_audio(delta)
	_update_toureiro_audio(delta)
	_update_mosqueteiro_audio(delta)
	_update_carcereiro_audio(delta)
	_update_touro_audio(delta)
	var paused: bool = get_tree().paused
	if paused != _music_was_paused:
		_music_was_paused = paused
		_reset_instrument_solos()
		_rhythm_generation += 1
		relogio_ritmo_alterado.emit()
	_music_bus_gain = _get_music_bus_gain(BUS_MUSIC)
	_weapons_bus_gain = _get_music_bus_gain(BUS_WEAPONS)
	var music_time: float = _read_music_time(_music_profile)
	for instrument in SOLO_INDEX:
		var target: float = 0.0
		if not paused and music_time < float(_solo_until[instrument]):
			target = 1.0
		var level: float = float(_solo_levels[instrument])
		var fade: float = ataque_solo_segundos if target > level else saida_solo_segundos
		_solo_levels[instrument] = move_toward(level, target, delta / maxf(0.001, fade))
	_apply_deck_volumes()


func _on_node_added(node: Node) -> void:
	_route_general_audio_player(node)
	# Os emissores de jogo entram nos grupos no _enter_tree, antes do _ready.
	# Conecta seus eventos imediatamente para nao perder a primeira acao.
	_register_game_audio_events(node)
	# Adiar a UI evita conectar durante a inicializacao dos controles.
	# O ID permite ignorar um node que foi destruido antes desta chamada.
	_register_node_by_id.call_deferred(node.get_instance_id())


func _register_node_by_id(instance_id: int) -> void:
	var node := instance_from_id(instance_id) as Node
	if is_instance_valid(node):
		_register_node(node)


func _scan_tree(node: Node) -> void:
	if not is_instance_valid(node) or not node.is_inside_tree():
		return
	_register_node(node)
	for child in node.get_children():
		_scan_tree(child)


func _register_node(node: Node) -> void:
	if not is_instance_valid(node) or not node.is_inside_tree():
		return
	if node == self or is_ancestor_of(node):
		return
	_route_general_audio_player(node)

	if node is BaseButton:
		var button := node as BaseButton
		_connect_once(button, &"mouse_entered", _on_button_hover.bind(button))
		if button is OptionButton:
			var option_button := button as OptionButton
			var popup: PopupMenu = option_button.get_popup()
			# O som pertence a abertura da lista, inclusive por teclado/controle.
			_connect_once(popup, &"about_to_popup", _on_option_opened.bind(option_button))
		else:
			_connect_once(button, &"pressed", _on_button_pressed.bind(button))
	elif node is Slider:
		var slider := node as Slider
		_connect_once(slider, &"drag_ended", _on_slider_drag_ended.bind(slider))

	_register_game_audio_events(node)


func _register_game_audio_events(node: Node) -> void:
	if not is_instance_valid(node) or not node.is_inside_tree():
		return
	if node == self or is_ancestor_of(node):
		return

	if node.is_in_group(GROUP_CARCERE):
		_register_carcere_events(node)
	if node.is_in_group(GROUP_FANTASMA):
		_register_fantasma_events(node)
	if node.is_in_group(GROUP_TOUREIRO):
		_register_toureiro_events(node)
	if node.is_in_group(GROUP_MOSQUETEIRO):
		_register_mosqueteiro_events(node)
	if node.is_in_group(GROUP_CARCEREIRO):
		_register_carcereiro_events(node)
	if node.is_in_group(GROUP_TOURO_AUDIO):
		_register_touro_events(node)

	# Player3d ja e utilizado pelo projeto; audio_player tambem e aceito.
	var player_audio_source: bool = (
		node.is_in_group(GROUP_PLAYER_AUDIO) or node.is_in_group(&"Player3d")
	)
	if player_audio_source:
		_register_event_map(node, PLAYER_EVENTS)
		_register_instrument_switch_event(node)
		_connect_once(node, &"tree_exiting", _on_music_player_exiting)
		_refresh_music_scene.call_deferred()
	if player_audio_source or node.is_in_group(GROUP_RHYTHM_AUDIO):
		_register_rhythm_event(node)
	if node.is_in_group(GROUP_DOOR_AUDIO):
		_register_door_audio_events(node)
		_register_room_music(node)
	if node.is_in_group(GROUP_SAVE_AUDIO):
		_register_event_map(node, SAVE_EVENTS)


func _connect_once(node: Node, signal_name: StringName, callback: Callable) -> void:
	if not node.is_connected(signal_name, callback):
		node.connect(signal_name, callback)


func _is_silent(node: Node) -> bool:
	# O grupo pode estar no controle ou em um painel ancestral.
	var current: Node = node
	while current != null:
		if current.is_in_group(GROUP_SILENT):
			return true
		current = current.get_parent()
	return false


func _button_is_audible(button: BaseButton) -> bool:
	return (
		is_instance_valid(button) and button.is_visible_in_tree()
		and not button.disabled and not _is_silent(button)
	)


func _on_button_hover(button: BaseButton) -> void:
	if _button_is_audible(button):
		play_hover_sound()


func _on_button_pressed(button: BaseButton) -> void:
	# pressed ja confirma a ativacao. Outro callback pode ter removido a
	# cena ou desabilitado o botao antes deste callback de audio.
	if not is_instance_valid(button) or _is_silent(button):
		return
	play_button_sound()


func _on_option_opened(button: OptionButton) -> void:
	if _button_is_audible(button):
		play_option_sound()


func _on_slider_drag_ended(_value_changed: bool, slider: Slider) -> void:
	if not is_instance_valid(slider):
		return
	if not slider.editable or not slider.is_visible_in_tree() or _is_silent(slider):
		return
	# Um som por fim de arraste, sem repetir durante value_changed.
	play_slider_sound()


func _register_carcere_events(node: Node) -> void:
	for signal_info in node.get_signal_list():
		var signal_name: StringName = signal_info["name"]
		if not CARCERE_EVENTS.has(signal_name):
			continue
		var method_name: StringName = CARCERE_EVENTS[signal_name]
		# Ataque e idle compartilham o intervalo individual do mesmo emissor.
		var callback := Callable(self, method_name).bind(node.get_instance_id())
		# Os metodos de som nao precisam de eventuais argumentos do sinal.
		var argument_count: int = signal_info["args"].size()
		if argument_count > 0:
			callback = callback.unbind(argument_count)
		_connect_once(node, signal_name, callback)


func _register_event_map(node: Node, events: Dictionary) -> void:
	for signal_info in node.get_signal_list():
		var signal_name: StringName = signal_info["name"]
		if not events.has(signal_name):
			continue
		var method_name: StringName = events[signal_name]
		var callback := Callable(self, method_name)
		var argument_count: int = signal_info["args"].size()
		if argument_count > 0:
			callback = callback.unbind(argument_count)
		_connect_once(node, signal_name, callback)


func _register_instrument_switch_event(node: Node) -> void:
	# Preserva o instrumento informado pelo Player, ao contrario do mapa de SFX.
	for signal_info in node.get_signal_list():
		if StringName(signal_info["name"]) != &"instrumento_trocado":
			continue
		var callback := Callable(self, &"play_change_instrument_sound")
		var argument_count: int = signal_info["args"].size()
		if argument_count > 1:
			callback = callback.unbind(argument_count - 1)
		_connect_once(node, &"instrumento_trocado", callback)
		return


func _register_rhythm_event(node: Node) -> void:
	# Contrato: signal ritmo_avaliado(instrumento: StringName, acertou: bool).
	# Os dois primeiros argumentos sao preservados; eventuais extras sao ignorados.
	for signal_info in node.get_signal_list():
		if StringName(signal_info["name"]) != &"ritmo_avaliado":
			continue
		var argument_count: int = signal_info["args"].size()
		if argument_count < 2:
			push_warning("AudioManager: ritmo_avaliado precisa de instrumento e acertou.")
			return
		var callback := Callable(self, &"play_instrument_rhythm_sound")
		if argument_count > 2:
			callback = callback.unbind(argument_count - 2)
		_connect_once(node, &"ritmo_avaliado", callback)
		return


# ============================================================
# MUSICA: MENU, CAMADA DE BATALHA E TEMAS DOS CHEFES
# ============================================================

func _prepare_music_system() -> void:
	_music_bus_gain = _get_music_bus_gain(BUS_MUSIC)
	_weapons_bus_gain = _get_music_bus_gain(BUS_WEAPONS)
	_menu_music_player = _get_or_create_effect_player(&"MusicPlayer")
	_menu_music_player.bus = BUS_MUSIC
	_menu_music_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_connect_once(_menu_music_player, &"finished", _on_menu_music_finished)

	_game_music_player = _get_or_create_effect_player(&"GameMusic")
	_carcereiro_music_player = _get_or_create_effect_player(&"CarcereiroMusic")
	_boss_music_player = _get_or_create_effect_player(&"BossMusic")
	_prepare_music_deck(&"standard", _game_music_player, [
		combatBaseTheme_music, inBattleTheme_music,
		normalTambourine_music, normalTrumpet_music, normalViolin_music, normalMetronome_music,
	])
	_prepare_music_deck(&"carcereiro", _carcereiro_music_player, [
		carcereiroTheme_music, null,
		carcereiroTambourine_music, carcereiroTrumpet_music, carcereiroViolin_music, carcereiroMetronome_music,
	])
	_prepare_music_deck(&"boss", _boss_music_player, [
		bossFightTheme_music, null,
		bossTambourine_music, bossTrumpet_music, bossViolin_music, bossMetronome_music,
	])
	_game_music_stream = _music_streams[&"standard"] as AudioStreamSynchronized
	_set_music_mix(Vector3(1.0, 0.0, 0.0))
	_apply_deck_volumes()

	for old_name in ["BattleMusic", "NonBattleMusic"]:
		var old_player := get_node_or_null(NodePath(old_name)) as AudioStreamPlayer
		if old_player != null:
			old_player.autoplay = false
			old_player.stop()


func _prepare_music_deck(profile: StringName, audio_player: AudioStreamPlayer, tracks: Array[AudioStream]) -> void:
	var synchronized := AudioStreamSynchronized.new()
	synchronized.stream_count = 6
	var longest: float = 0.0
	var shortest: float = INF
	for index in range(tracks.size()):
		var source: AudioStream = tracks[index]
		if source == null:
			continue
		var copy := source.duplicate() as AudioStream
		# A playlist repete o conjunto inteiro, nunca cada arquivo separadamente.
		if copy is AudioStreamMP3:
			copy.loop = false
		elif copy is AudioStreamOggVorbis:
			copy.loop = false
		elif copy is AudioStreamWAV:
			copy.loop_mode = AudioStreamWAV.LOOP_DISABLED
		synchronized.set_sync_stream(index, copy)
		synchronized.set_sync_stream_volume(index, linear_to_db(0.0))
		longest = maxf(longest, copy.get_length())
		shortest = minf(shortest, copy.get_length())

	var playlist := AudioStreamPlaylist.new()
	playlist.stream_count = 1
	playlist.set_list_stream(0, synchronized)
	playlist.fade_time = 0.0
	playlist.shuffle = false
	playlist.loop = true
	# Os ganhos de Music/Weapons sao aplicados por subfaixa para que os
	# sliders continuem independentes, mesmo dentro do mesmo player sincronizado.
	audio_player.bus = BUS_MASTER
	audio_player.process_mode = Node.PROCESS_MODE_PAUSABLE
	audio_player.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	audio_player.autoplay = false
	audio_player.max_polyphony = 1
	audio_player.stop()
	audio_player.stream = playlist
	_music_streams[profile] = synchronized
	_music_players[profile] = audio_player
	_music_lengths[profile] = longest
	if longest - shortest > 0.05:
		push_warning("AudioManager: faixas de '%s' com duracoes diferentes (%.3f a %.3f s). Exporte o mesmo intervalo para todas." % [profile, shortest, longest])


func _play_music_deck(profile: StringName) -> void:
	var audio_player := _music_players.get(profile) as AudioStreamPlayer
	if audio_player == null or audio_player.playing:
		return
	_music_clocks[profile] = {"offset": 0.0, "last_raw": 0.0, "last_time": -_audio_output_latency}
	audio_player.play()


func _read_music_time(profile: StringName) -> float:
	var audio_player := _music_players.get(profile) as AudioStreamPlayer
	if audio_player == null or not audio_player.playing or not _music_clocks.has(profile):
		return 0.0
	var clock: Dictionary = _music_clocks[profile]
	var position: float = audio_player.get_playback_position()
	var length: float = float(_music_lengths.get(profile, 0.0))
	var last_raw: float = float(clock["last_raw"])
	if length > 0.0 and position < last_raw - 0.05:
		clock["offset"] = float(clock["offset"]) + length
	clock["last_raw"] = position
	var candidate: float = float(clock["offset"]) + position + AudioServer.get_time_since_last_mix() - _audio_output_latency
	# O relogio do hardware evita acumular o erro dos frames e do Timer.
	clock["last_time"] = maxf(float(clock["last_time"]), candidate)
	return float(clock["last_time"])


func get_rhythm_snapshot() -> Dictionary:
	var audio_player := _music_players.get(_music_profile) as AudioStreamPlayer
	if _music_mode != &"game" or audio_player == null or not audio_player.playing:
		return {"active": false}
	return {
		"active": true,
		"generation": _rhythm_generation,
		"profile": _music_profile,
		"time": _read_music_time(_music_profile),
		"length": float(_music_lengths.get(_music_profile, 0.0)),
		"bpm": _get_profile_bpm(),
		"first_beat": _get_profile_first_beat(),
	}


func obter_audio_vitrola(instrumento: StringName) -> Dictionary:
	var nome: StringName = _normalize_instrument(instrumento)
	if not SOLO_INDEX.has(nome):
		return {}
	var perfil: StringName = _music_profile if _music_streams.has(_music_profile) else &"standard"
	var sincronizado: AudioStreamSynchronized = _music_streams.get(perfil) as AudioStreamSynchronized
	if sincronizado == null:
		return {}
	var faixa: AudioStream = sincronizado.get_sync_stream(int(SOLO_INDEX[nome]))
	if faixa == null:
		return {}
	var instante: float = float(get_rhythm_snapshot().get("time", 0.0))
	return {"stream": faixa, "posicao": fposmod(instante, maxf(0.001, faixa.get_length())), "perfil": perfil, "instrumento": nome}


func _get_profile_bpm() -> float:
	if _music_profile == &"carcereiro":
		return maxf(1.0, bpm_carcereiro)
	if _music_profile == &"boss":
		return maxf(1.0, bpm_boss)
	return maxf(1.0, bpm_normal)


func _get_profile_first_beat() -> float:
	if _music_profile == &"carcereiro":
		return maxf(0.0, primeira_batida_carcereiro)
	if _music_profile == &"boss":
		return maxf(0.0, primeira_batida_boss)
	return maxf(0.0, primeira_batida_normal)


func _get_music_bus_gain(bus_name: StringName) -> float:
	var index: int = AudioServer.get_bus_index(bus_name)
	if index < 0:
		return 1.0
	if AudioServer.is_bus_mute(index):
		return 0.0
	return db_to_linear(AudioServer.get_bus_volume_db(index))


func _apply_deck_volumes() -> void:
	var general_gain: float = _get_music_bus_gain(BUS_GENERAL)
	for profile in _music_streams:
		var synchronized := _music_streams[profile] as AudioStreamSynchronized
		var profile_gain: float = _music_mix.x
		if profile == &"carcereiro":
			profile_gain = _music_mix.y
		elif profile == &"boss":
			profile_gain = _music_mix.z
		# O fader do deck fica neutro: so as faixas 0..4 recebem o volume geral.
		var deck_gain: float = general_gain * db_to_linear(volume_musica_jogo_db) * profile_gain
		var theme_gain: float = _music_bus_gain * deck_gain
		if profile == &"carcereiro":
			theme_gain *= db_to_linear(ajuste_volume_musica_carcereiro_db)
		synchronized.set_sync_stream_volume(0, linear_to_db(theme_gain))
		var battle_gain: float = _music_bus_gain * _battle_music_level * deck_gain if profile == &"standard" else 0.0
		synchronized.set_sync_stream_volume(1, linear_to_db(battle_gain))
		var active: bool = profile == _music_profile and _music_mode == &"game" and not get_tree().paused
		for instrument in SOLO_INDEX:
			var gain: float = float(_solo_levels[instrument]) * _weapons_bus_gain * db_to_linear(volume_solos_db) * deck_gain if active else 0.0
			synchronized.set_sync_stream_volume(int(SOLO_INDEX[instrument]), linear_to_db(gain))
		var metronome_gain: float = _metronome_volume * db_to_linear(volume_metronomo_db) if active and metronomo_ativo else 0.0
		synchronized.set_sync_stream_volume(METRONOME_INDEX, linear_to_db(metronome_gain))


func _reset_instrument_solos() -> void:
	for instrument in SOLO_INDEX:
		_solo_until[instrument] = -1.0
		_solo_levels[instrument] = 0.0
	_apply_deck_volumes()


func _normalize_instrument(instrumento: StringName) -> StringName:
	match String(instrumento).strip_edges().to_lower():
		"pandeiro", "tambourine":
			return &"pandeiro"
		"trompete", "trumpet":
			return &"trompete"
		"violino", "violin":
			return &"violino"
	return &""


func _open_instrument_solo(instrumento: StringName) -> void:
	var instrument: StringName = _normalize_instrument(instrumento)
	if instrument == &"" or _music_mode != &"game" or get_tree().paused:
		return
	var music_time: float = _read_music_time(_music_profile)
	var duration: float = 60.0 / _get_profile_bpm() * maxf(0.1, duracao_solo_em_batidas)
	_solo_until[instrument] = maxf(float(_solo_until[instrument]), music_time + duration)
	# Somente o ganho muda: o audio ja esta tocando desde o inicio da musica.
	_apply_deck_volumes()


func _refresh_music_scene() -> void:
	# Durante change_scene a cena antiga e removida antes de adicionar a nova.
	# scene_changed fara uma nova consulta quando a proxima cena estiver pronta.
	if get_tree().current_scene == null:
		return
	for group_name in [GROUP_PLAYER_AUDIO, &"Player3d"]:
		for player_node in get_tree().get_nodes_in_group(group_name):
			if not player_node.is_queued_for_deletion():
				_start_game_music()
				return
	_start_menu_music()


func _on_music_player_exiting() -> void:
	_refresh_music_scene.call_deferred()


func _start_game_music() -> void:
	_music_bus_gain = _get_music_bus_gain(BUS_MUSIC)
	_weapons_bus_gain = _get_music_bus_gain(BUS_WEAPONS)
	if _music_mode == &"game" and _game_music_player.playing:
		_refresh_battle_music()
		_refresh_room_music()
		return

	_music_mode = &"game"
	_reset_ambient_audio()
	_menu_music_player.stop()
	_cancel_battle_music_tween()
	_cancel_profile_music_tween()
	_battle_music_target = -1.0
	_set_battle_music_level(0.0)
	_music_profile = &""
	_stop_inactive_special_music()
	_reset_instrument_solos()
	_set_music_mix(Vector3(1.0, 0.0, 0.0))

	# Recupera salas ja fechadas caso a musica seja iniciada apos a cena.
	_combat_music_rooms.clear()
	for room in get_tree().get_nodes_in_group(GROUP_DOOR_AUDIO):
		if room.get(&"_doors_locked") == true and not room.is_queued_for_deletion():
			_combat_music_rooms[room.get_instance_id()] = true

	_play_music_deck(&"standard")
	_refresh_battle_music()
	_refresh_room_music()


func _start_menu_music() -> void:
	_stop_touro_audio()
	_stop_carcereiro_audio()
	if _music_mode != &"menu":
		_music_mode = &"menu"
		_stop_room_ambient()
		_stop_carcere_voice()
		_stop_fantasma_audio()
		_stop_toureiro_audio()
		_stop_mosqueteiro_audio()
		_cancel_battle_music_tween()
		_cancel_profile_music_tween()
		_game_music_player.stop()
		_carcereiro_music_player.stop()
		_boss_music_player.stop()
		_set_battle_music_level(0.0)
		_battle_music_target = -1.0
		_combat_music_rooms.clear()
		_active_music_room_id = 0
		_music_profile = &""
		_music_clocks.clear()
		_reset_instrument_solos()
		_rhythm_generation += 1
		relogio_ritmo_alterado.emit()
		_set_music_mix(Vector3(1.0, 0.0, 0.0))
	if _menu_music_player.stream != null and not _menu_music_player.playing:
		_menu_music_player.play()


func _on_menu_music_finished() -> void:
	if _music_mode == &"menu" and _menu_music_player.stream != null:
		_menu_music_player.play()


func _register_room_music(room: Node) -> void:
	var room_id := room.get_instance_id()
	if room.has_signal(&"fechamento_iniciado"):
		_connect_once(room, &"fechamento_iniciado", _on_music_room_closed.bind(room_id))
	if room.has_signal(&"abertura_iniciada"):
		_connect_once(room, &"abertura_iniciada", _on_music_room_opened.bind(room_id))
	if room.has_signal(&"jogador_entrou_sala"):
		_connect_once(room, &"jogador_entrou_sala", _on_music_room_entered.bind(room_id))
	if room.has_signal(&"combate_encerrado"):
		_connect_once(room, &"combate_encerrado", _on_music_room_opened.bind(room_id))
	_connect_once(room, &"tree_exiting", _on_music_room_exiting.bind(room_id))
	if room.get(&"_door_state_initialized") == true:
		if room.get(&"_doors_locked") == true:
			_combat_music_rooms[room_id] = true
		else:
			_combat_music_rooms.erase(room_id)
		_refresh_battle_music()
	# Recupera a sala atual se o AudioManager for registrado depois da camera.
	var room_camera := room.get("room_camera") as Camera3D
	if is_instance_valid(room_camera) and room_camera.current:
		_on_music_room_entered(room_id)


func _on_music_room_entered(room_id: int) -> void:
	_active_music_room_id = room_id
	_refresh_room_music()


func _on_music_room_closed(room_id: int) -> void:
	_combat_music_rooms[room_id] = true
	_refresh_battle_music()
	if _active_music_room_id == room_id:
		_refresh_room_music()


func _on_music_room_opened(room_id: int) -> void:
	_combat_music_rooms.erase(room_id)
	_refresh_battle_music()
	if _active_music_room_id == room_id:
		_refresh_room_music()


func _on_music_room_exiting(room_id: int) -> void:
	_combat_music_rooms.erase(room_id)
	_refresh_battle_music()
	if _active_music_room_id == room_id:
		_active_music_room_id = 0
		_refresh_room_music()


func _refresh_room_music() -> void:
	if _music_mode != &"game":
		return
	var profile: StringName = &"standard"
	if _active_music_room_id != 0:
		var room := instance_from_id(_active_music_room_id) as Node
		if is_instance_valid(room) and not room.is_queued_for_deletion():
			if room.has_method(&"get_music_profile"):
				profile = StringName(room.call(&"get_music_profile"))
	_change_music_profile(profile)


func _change_music_profile(profile: StringName) -> void:
	# Entrada repetida, camera ou fechamento de portas nao reiniciam a faixa.
	if profile == _music_profile:
		return
	_music_profile = profile
	_cancel_profile_music_tween()
	_reset_instrument_solos()
	_rhythm_generation += 1
	relogio_ritmo_alterado.emit()

	var target := Vector3(1.0, 0.0, 0.0)
	if profile == &"carcereiro":
		target = Vector3(0.0, 1.0, 0.0)
		if not _carcereiro_music_player.playing:
			# Aplica silencio antes de play(), sem esperar o primeiro passo do Tween.
			_set_music_mix(Vector3(_music_mix.x, 0.0, _music_mix.z))
			_play_music_deck(&"carcereiro")
	elif profile == &"boss":
		target = Vector3(0.0, 0.0, 1.0)
		if not _boss_music_player.playing:
			_play_music_deck(&"boss")

	# A dupla continua avancando em silencio para nunca perder a sincronia.
	var difference: Vector3 = (target - _music_mix).abs()
	var distance: float = maxf(difference.x, maxf(difference.y, difference.z))
	var full_duration: float = tempo_saida_batalha if profile == &"standard" else tempo_entrada_batalha
	if profile == &"carcereiro":
		full_duration = tempo_entrada_musica_carcereiro
	var duration: float = full_duration * distance
	if duration <= 0.0 or _music_mix.is_equal_approx(target):
		_set_music_mix(target)
		_stop_inactive_special_music()
		return

	_profile_music_tween = create_tween()
	_profile_music_tween.set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	_profile_music_tween.set_trans(Tween.TRANS_SINE)
	_profile_music_tween.set_ease(Tween.EASE_IN_OUT)
	_profile_music_tween.tween_method(_set_music_mix, _music_mix, target, duration)
	_profile_music_tween.tween_callback(_stop_inactive_special_music)


func _set_music_mix(value: Vector3) -> void:
	_music_mix = Vector3(clampf(value.x, 0.0, 1.0), clampf(value.y, 0.0, 1.0), clampf(value.z, 0.0, 1.0))
	for audio_player in _music_players.values():
		audio_player.volume_db = 0.0
	_apply_deck_volumes()


func _stop_inactive_special_music() -> void:
	if _music_profile != &"carcereiro":
		_carcereiro_music_player.stop()
	if _music_profile != &"boss":
		_boss_music_player.stop()


func _cancel_profile_music_tween() -> void:
	if _profile_music_tween != null and _profile_music_tween.is_valid():
		_profile_music_tween.kill()
	_profile_music_tween = null


func _refresh_battle_music() -> void:
	if _music_mode != &"game":
		return
	var target: float = 0.0 if _combat_music_rooms.is_empty() else 1.0
	# Repetir o mesmo evento nao reinicia o fade que ja esta em andamento.
	if is_equal_approx(target, _battle_music_target):
		return
	_battle_music_target = target
	_cancel_battle_music_tween()
	if is_equal_approx(_battle_music_level, target):
		_set_battle_music_level(target)
		return
	var full_duration: float = tempo_entrada_batalha if target > 0.0 else tempo_saida_batalha
	var duration: float = full_duration * absf(target - _battle_music_level)
	if duration <= 0.0:
		_set_battle_music_level(target)
		return
	_battle_music_tween = create_tween()
	_battle_music_tween.set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	_battle_music_tween.set_trans(Tween.TRANS_SINE)
	_battle_music_tween.set_ease(Tween.EASE_IN_OUT)
	_battle_music_tween.tween_method(_set_battle_music_level, _battle_music_level, target, duration)


func _set_battle_music_level(value: float) -> void:
	_battle_music_level = clampf(value, 0.0, 1.0)
	_apply_deck_volumes()


func _cancel_battle_music_tween() -> void:
	if _battle_music_tween != null and _battle_music_tween.is_valid():
		_battle_music_tween.kill()
	_battle_music_tween = null


# ============================================================
# AMBIENTES DE SALA E PLATEIA DO TOURO
# ============================================================

func _prepare_ambient_audio() -> void:
	_ambient_player = _get_or_create_effect_player(&"RoomAmbient")
	_applause_player = _get_or_create_effect_player(&"TouroApplause")
	for audio_player in [_ambient_player, _applause_player]:
		audio_player.bus = BUS_SFX
		audio_player.process_mode = Node.PROCESS_MODE_PAUSABLE
		audio_player.autoplay = false
		audio_player.max_polyphony = 1
		audio_player.stop()
	for sounds in [sad_ambient_sounds, skeleton_ambient_sounds]:
		for index in range(sounds.size()):
			sounds[index] = _make_one_shot_audio(sounds[index])
	if aplausos_touro.is_empty():
		for index in [1, 2]:
			var base_path: String = "res://Assets/Audio/SFX/Enemies/Touro/ambient/SFX - ApplauseAmbient%d" % index
			var sound: AudioStream = _find_audio_extension(base_path)
			if sound != null:
				aplausos_touro.append(sound)
	for index in range(aplausos_touro.size()):
		aplausos_touro[index] = _make_one_shot_audio(aplausos_touro[index])
	_reset_ambient_audio()


func _find_audio_extension(base_path: String) -> AudioStream:
	for extension in [".wav", ".mp3", ".ogg"]:
		var path: String = base_path + extension
		if ResourceLoader.exists(path, "AudioStream"):
			return load(path) as AudioStream
	push_warning("AudioManager: aplauso nao encontrado: %s (.wav, .mp3 ou .ogg). Tambem pode ser atribuido no Inspector." % base_path)
	return null


func _make_one_shot_audio(source: AudioStream) -> AudioStream:
	var sound := source.duplicate() as AudioStream
	if sound is AudioStreamMP3:
		sound.loop = false
	elif sound is AudioStreamOggVorbis:
		sound.loop = false
	elif sound is AudioStreamWAV:
		sound.loop_mode = AudioStreamWAV.LOOP_DISABLED
	return sound


func _next_room_ambient_delay() -> float:
	var minimum: float = maxf(1.0, intervalo_ambiente_min)
	var maximum: float = maxf(minimum, intervalo_ambiente_max)
	return randf_range(minimum, maximum)


func _reset_ambient_audio() -> void:
	_stop_room_ambient()
	if is_instance_valid(_applause_player):
		_applause_player.stop()
	_applause_remaining = 0.0
	_ambient_remaining = _next_room_ambient_delay()


func _stop_room_ambient() -> void:
	if is_instance_valid(_ambient_player):
		_ambient_player.stop()
	_ambient_is_skeleton = false
	_ambient_room_id = 0


func _get_current_audio_room() -> Node:
	if _active_music_room_id == 0:
		return null
	var room := instance_from_id(_active_music_room_id) as Node
	if not is_instance_valid(room) or not room.is_inside_tree() or room.is_queued_for_deletion():
		return null
	return room


func _get_room_audio_kind(room: Node) -> StringName:
	if not is_instance_valid(room):
		return &""
	if room.has_method(&"get_room_audio_kind"):
		return StringName(room.call(&"get_room_audio_kind"))
	# A exclusao continua valendo depois de limpar uma sala especial.
	var scene_name: String = room.scene_file_path.get_file().get_basename().to_upper()
	if scene_name == "BOSS-ROOM":
		return &"boss"
	if scene_name in ["PBR-EW", "PBR-NS"]:
		return &"carcereiro"
	return &"standard"


func _room_has_living_skeleton(room: Node) -> bool:
	var room_id: int = room.get_instance_id()
	for enemy in get_tree().get_nodes_in_group(GROUP_SKELETON_AUDIO):
		if not is_instance_valid(enemy) or not enemy.is_inside_tree() or enemy.is_queued_for_deletion():
			continue
		if int(enemy.get_meta(&"audio_room_id", 0)) != room_id:
			continue
		if enemy.get("morto") != true:
			return true
	return false


func _update_ambient_audio(delta: float) -> void:
	if get_tree().paused:
		return
	_applause_remaining = maxf(0.0, _applause_remaining - delta)
	var room: Node = _get_current_audio_room()
	if room == null or _get_room_audio_kind(room) != &"standard":
		_stop_room_ambient()
		return
	var room_id: int = room.get_instance_id()
	# Ossos pertencem aos esqueletos vivos desta sala, nunca aos de outra sala.
	if _ambient_is_skeleton and (
		_ambient_room_id != room_id or not _room_has_living_skeleton(room)
	):
		_stop_room_ambient()
	if _ambient_player.playing:
		return
	_ambient_remaining = maxf(0.0, _ambient_remaining - delta)
	if _ambient_remaining > 0.0:
		return

	var use_skeleton: bool = (
		not skeleton_ambient_sounds.is_empty()
		and _room_has_living_skeleton(room)
		and randf() < clampf(chance_ossos_com_esqueleto, 0.0, 1.0)
	)
	var sounds: Array[AudioStream] = skeleton_ambient_sounds if use_skeleton else sad_ambient_sounds
	_ambient_remaining = _next_room_ambient_delay()
	if sounds.is_empty():
		return
	_ambient_player.stream = sounds.pick_random()
	_ambient_player.volume_db = volume_ambiente_db
	_ambient_player.play()
	_ambient_is_skeleton = use_skeleton
	_ambient_room_id = room_id


func _on_touro_hit_player(source_id: int) -> void:
	if _music_mode != &"game" or get_tree().paused or _applause_remaining > 0.0:
		return
	if aplausos_touro.is_empty():
		return
	var source := instance_from_id(source_id) as Node
	var room: Node = _get_current_audio_room()
	if not is_instance_valid(source) or room == null or _get_room_audio_kind(room) != &"boss":
		return
	if int(source.get_meta(&"audio_room_id", room.get_instance_id())) != room.get_instance_id():
		return
	_applause_player.stream = aplausos_touro.pick_random()
	_applause_player.volume_db = volume_aplausos_db
	_applause_player.play()
	_applause_remaining = maxf(0.0, intervalo_aplausos_touro)
	aplausos_touro_iniciados.emit(room.get_instance_id())


func _register_door_audio_events(room: Node) -> void:
	for signal_info in room.get_signal_list():
		var signal_name: StringName = signal_info["name"]
		if not DOOR_EVENTS.has(signal_name):
			continue
		var method_name: StringName = DOOR_EVENTS[signal_name]
		var callback := _on_room_door_event.bind(room.get_instance_id(), method_name)
		var argument_count: int = signal_info["args"].size()
		if argument_count > 0:
			callback = callback.unbind(argument_count)
		_connect_once(room, signal_name, callback)


func _on_room_door_event(room_id: int, method_name: StringName) -> void:
	var room := instance_from_id(room_id) as Node
	if not is_instance_valid(room) or _get_room_audio_kind(room) == &"boss":
		return
	call(method_name)


# Opcoes extras de audio: alteram ganhos e feedback, sem reiniciar os decks.
func set_metronome_volume(value: float) -> void:
	var level: float = clampf(value, 0.0, 1.0)
	if is_equal_approx(level, _metronome_volume):
		return
	_metronome_volume = level
	_apply_deck_volumes()
	metronome_volume_changed.emit(level)
	_queue_extra_audio_settings_save()


func get_metronome_volume() -> float:
	return _metronome_volume


func set_rhythm_feedback_mode(mode: int) -> void:
	var selected: int = clampi(mode, RhythmFeedbackMode.NORMAL, RhythmFeedbackMode.NO_WRONG_NOTES)
	if selected == _rhythm_feedback_mode:
		return
	_rhythm_feedback_mode = selected
	_reset_instrument_solos()
	rhythm_feedback_mode_changed.emit(selected)
	_queue_extra_audio_settings_save()


func get_rhythm_feedback_mode() -> int:
	return _rhythm_feedback_mode


func _load_extra_audio_settings() -> void:
	var config := ConfigFile.new()
	if config.load(EXTRA_AUDIO_SETTINGS_PATH) != OK:
		return
	var saved_volume: Variant = config.get_value("audio", "metronome_volume", 1.0)
	if saved_volume is float or saved_volume is int:
		_metronome_volume = clampf(float(saved_volume), 0.0, 1.0)
	var saved_mode: Variant = config.get_value("audio", "rhythm_feedback_mode", RhythmFeedbackMode.NORMAL)
	if saved_mode is int:
		_rhythm_feedback_mode = clampi(int(saved_mode), RhythmFeedbackMode.NORMAL, RhythmFeedbackMode.NO_WRONG_NOTES)


func _prepare_extra_audio_settings_timer() -> void:
	_extra_audio_save_timer = Timer.new()
	_extra_audio_save_timer.name = "ExtraAudioSettingsSaveTimer"
	_extra_audio_save_timer.wait_time = 0.4
	_extra_audio_save_timer.one_shot = true
	_extra_audio_save_timer.process_mode = Node.PROCESS_MODE_ALWAYS
	_extra_audio_save_timer.timeout.connect(save_extra_audio_settings)
	add_child(_extra_audio_save_timer)


func _queue_extra_audio_settings_save() -> void:
	_extra_audio_settings_dirty = true
	if is_instance_valid(_extra_audio_save_timer):
		# Aguarda o ajuste parar para evitar gravacoes a cada movimento do slider.
		_extra_audio_save_timer.start()
	else:
		save_extra_audio_settings()


func save_extra_audio_settings() -> void:
	if not _extra_audio_settings_dirty:
		return
	var config := ConfigFile.new()
	config.load(EXTRA_AUDIO_SETTINGS_PATH)
	config.set_value("audio", "metronome_volume", _metronome_volume)
	config.set_value("audio", "rhythm_feedback_mode", _rhythm_feedback_mode)
	var error: Error = config.save(EXTRA_AUDIO_SETTINGS_PATH)
	if error == OK:
		_extra_audio_settings_dirty = false
	else:
		push_warning("AudioManager: nao foi possivel salvar as opcoes extras. Erro: %s" % error)


func _exit_tree() -> void:
	save_extra_audio_settings()


# Volumes: os mesmos metodos publicos do script original.
func _prepare_general_volume_bus() -> void:
	if _general_volume_ready:
		return
	var general_index: int = AudioServer.get_bus_index(BUS_GENERAL)
	if general_index < 0:
		# Preserva o valor antigo antes de liberar a saida fisica para o metronomo.
		var previous_volume: float = AudioServer.get_bus_volume_db(0)
		var previous_mute: bool = AudioServer.is_bus_mute(0)
		AudioServer.add_bus(1)
		AudioServer.set_bus_name(1, BUS_GENERAL)
		general_index = 1
		AudioServer.set_bus_volume_db(general_index, previous_volume)
		AudioServer.set_bus_mute(general_index, previous_mute)
	elif general_index != 1:
		AudioServer.move_bus(general_index, 1)
		general_index = 1
	AudioServer.set_bus_send(general_index, BUS_MASTER)
	for index in range(2, AudioServer.bus_count):
		if AudioServer.get_bus_send(index) == BUS_MASTER:
			AudioServer.set_bus_send(index, BUS_GENERAL)
	AudioServer.set_bus_volume_db(0, 0.0)
	AudioServer.set_bus_mute(0, false)
	_general_volume_ready = true


func _route_general_audio_player(node: Node) -> void:
	if node is AudioStreamPlayer or node is AudioStreamPlayer2D or node is AudioStreamPlayer3D:
		# Os decks aplicam esse ganho por faixa para manter o metronomo independente.
		if node.bus == BUS_MASTER and not _music_players.values().has(node):
			node.bus = BUS_GENERAL


func _set_bus_volume(bus_name: StringName, value: float) -> void:
	var bus_index := AudioServer.get_bus_index(bus_name)
	if bus_index == -1:
		push_warning("AudioManager: bus '%s' nao encontrado." % bus_name)
		return
	var level := clampf(value, 0.0, 1.0)
	AudioServer.set_bus_volume_db(bus_index, linear_to_db(maxf(level, 0.0001)))
	AudioServer.set_bus_mute(bus_index, level <= 0.001)


func _get_bus_volume(bus_name: StringName) -> float:
	var bus_index := AudioServer.get_bus_index(bus_name)
	if bus_index == -1:
		push_warning("AudioManager: bus '%s' nao encontrado." % bus_name)
		return 0.0
	if AudioServer.is_bus_mute(bus_index):
		return 0.0
	return db_to_linear(AudioServer.get_bus_volume_db(bus_index))


func set_master_volume(value: float) -> void:
	_prepare_general_volume_bus()
	_set_bus_volume(BUS_GENERAL, value)
	_apply_deck_volumes()


func get_master_volume() -> float:
	_prepare_general_volume_bus()
	return _get_bus_volume(BUS_GENERAL)


func set_music_volume(value: float) -> void:
	_set_bus_volume(BUS_MUSIC, value)


func get_music_volume() -> float:
	return _get_bus_volume(BUS_MUSIC)


func set_enemies_volume(value: float) -> void:
	_set_bus_volume(BUS_ENEMIES, value)


func get_enemies_volume() -> float:
	return _get_bus_volume(BUS_ENEMIES)


func set_weapons_volume(value: float) -> void:
	_set_bus_volume(BUS_WEAPONS, value)


func get_weapons_volume() -> float:
	return _get_bus_volume(BUS_WEAPONS)


func set_sfx_volume(value: float) -> void:
	_set_bus_volume(BUS_SFX, value)


func get_sfx_volume() -> float:
	return _get_bus_volume(BUS_SFX)


# Cada player recebe um stream polifonico uma unica vez. Trocar .stream
# a cada som interromperia os sons que ainda estao tocando naquele player.
func _get_or_create_effect_player(node_name: StringName) -> AudioStreamPlayer:
	var existing := get_node_or_null(NodePath(String(node_name))) as AudioStreamPlayer
	if existing != null:
		return existing
	var new_player := AudioStreamPlayer.new()
	new_player.name = node_name
	add_child(new_player)
	return new_player


func _prepare_effect_player(player: AudioStreamPlayer, bus_name: StringName, voices: int) -> void:
	player.bus = bus_name
	var polyphonic := AudioStreamPolyphonic.new()
	polyphonic.polyphony = voices
	player.stream = polyphonic
	player.play()


func _play_effect(player: AudioStreamPlayer, sound: AudioStream) -> int:
	if sound == null or not is_instance_valid(player) or not player.can_process():
		return AudioStreamPlaybackPolyphonic.INVALID_ID
	if not player.playing:
		player.play()
	var playback := player.get_stream_playback() as AudioStreamPlaybackPolyphonic
	if playback != null:
		return playback.play_stream(sound, 0.0, 0.0, 1.0, AudioServer.PLAYBACK_TYPE_DEFAULT, player.bus)
	return AudioStreamPlaybackPolyphonic.INVALID_ID


func _prepare_carcere_audio() -> void:
	_carcere_voice_player = _get_or_create_effect_player(&"CarcereVoice")
	_carcere_voice_player.bus = BUS_ENEMIES
	_carcere_voice_player.process_mode = Node.PROCESS_MODE_PAUSABLE
	_carcere_voice_player.autoplay = false
	_carcere_voice_player.max_polyphony = 1
	_carcere_voice_player.stop()
	for sounds in [attacking_carcere, idle_carcere]:
		for index in range(sounds.size()):
			sounds[index] = _make_one_shot_audio(sounds[index])


func _carcere_source_is_audible(source: Node) -> bool:
	if not is_instance_valid(source) or not source.is_inside_tree() or source.is_queued_for_deletion():
		return false
	if source.get("morto") == true:
		return false
	# Inimigos criados pelo Room recebem a identificacao da sala ao nascer.
	var source_room_id: int = int(source.get_meta(&"audio_room_id", 0))
	if source_room_id != 0 and source_room_id != _active_music_room_id:
		return false
	return true


func _stop_carcere_voice() -> void:
	if is_instance_valid(_carcere_voice_player):
		_carcere_voice_player.stop()
	_carcere_voice_source_id = 0


func _update_carcere_audio(delta: float) -> void:
	if get_tree().paused:
		return
	_carcere_audio_time += maxf(0.0, delta)
	if _carcere_voice_player.playing:
		if _carcere_voice_source_id != 0:
			var source := instance_from_id(_carcere_voice_source_id) as Node
			if not _carcere_source_is_audible(source):
				_stop_carcere_voice()
		return
	_carcere_voice_source_id = 0
	# O intervalo global comeca depois do fim do arquivo, nunca durante a fala.
	_carcere_silence_remaining = maxf(0.0, _carcere_silence_remaining - delta)


func _play_carcere_vocalization(sounds: Array[AudioStream], kind: StringName, chance: float, source_id: int = 0) -> void:
	if _music_mode != &"game" or get_tree().paused or sounds.is_empty():
		return
	if not is_instance_valid(_carcere_voice_player) or not _carcere_voice_player.can_process():
		return
	if _carcere_voice_player.playing or _carcere_silence_remaining > 0.0:
		return

	var source: Node = null
	var next_allowed: float = _carcere_manual_next_time
	if source_id != 0:
		source = instance_from_id(source_id) as Node
		if not _carcere_source_is_audible(source):
			return
		next_allowed = float(source.get_meta(&"_audio_carcere_next_voice_time", 0.0))
	if _carcere_audio_time < next_allowed:
		return

	var probability: float = clampf(chance, 0.0, 1.0)
	if probability <= 0.0:
		return
	var minimum: float = maxf(0.0, intervalo_carcere_min)
	var maximum: float = maxf(minimum, intervalo_carcere_max)
	var next_attempt: float = _carcere_audio_time + randf_range(minimum, maximum)
	if source != null:
		source.set_meta(&"_audio_carcere_next_voice_time", next_attempt)
	else:
		_carcere_manual_next_time = next_attempt
	# Uma tentativa tambem aguarda o intervalo ao falhar no sorteio.
	# Trocas rapidas de estado nao aumentam a chance de falar naquele momento.
	if probability < 1.0 and randf() >= probability:
		return

	var candidates: Array[AudioStream] = sounds.duplicate()
	var last_sound: AudioStream = _carcere_last_variation.get(kind) as AudioStream
	if candidates.size() > 1 and last_sound != null:
		candidates.erase(last_sound)
	var sound: AudioStream = candidates.pick_random()
	_carcere_voice_player.stream = sound
	_carcere_voice_player.play()
	_carcere_last_variation[kind] = sound
	_carcere_voice_source_id = source_id
	_carcere_silence_remaining = maxf(0.0, intervalo_ambiente_global)


# ============================================================
# FANTASMA: IDLE ESPACADO E AVISO DE PREPARACAO DO AVANCO
# ============================================================

func _prepare_fantasma_audio() -> void:
	_fantasma_idle_player = _get_or_create_effect_player(&"FantasmaIdle")
	_fantasma_idle_player.bus = BUS_ENEMIES
	_fantasma_idle_player.process_mode = Node.PROCESS_MODE_PAUSABLE
	_fantasma_idle_player.autoplay = false
	_fantasma_idle_player.max_polyphony = 1
	_fantasma_idle_player.stop()
	for index in range(idle_fantasma.size()):
		idle_fantasma[index] = _make_one_shot_audio(idle_fantasma[index])
	windup_fantasma = _make_one_shot_audio(windup_fantasma)


func _register_fantasma_events(node: Node) -> void:
	for signal_info in node.get_signal_list():
		var signal_name: StringName = signal_info["name"]
		if not FANTASMA_EVENTS.has(signal_name):
			continue
		var method_name: StringName = FANTASMA_EVENTS[signal_name]
		var callback := Callable(self, method_name).bind(node.get_instance_id())
		var argument_count: int = signal_info["args"].size()
		if argument_count > 0:
			callback = callback.unbind(argument_count)
		_connect_once(node, signal_name, callback)
	_connect_once(node, &"tree_exiting", _on_fantasma_exiting.bind(node.get_instance_id()))


func _fantasma_source_is_audible(source: Node) -> bool:
	if not is_instance_valid(source) or not source.is_inside_tree() or source.is_queued_for_deletion():
		return false
	if source.get("morto") == true:
		return false
	var source_room_id: int = int(source.get_meta(&"audio_room_id", 0))
	return source_room_id == 0 or source_room_id == _active_music_room_id


func _fantasma_is_idle(source: Node) -> bool:
	if not _fantasma_source_is_audible(source) or source.get("atacando") == true:
		return false
	var animator := source.get("animation_player") as AnimationPlayer
	return is_instance_valid(animator) and animator.current_animation == &"idle"


func _has_fantasma_windup_playing() -> bool:
	for audio_player in _fantasma_windup_players.values():
		if is_instance_valid(audio_player) and audio_player.playing:
			return true
	return false


func _stop_fantasma_idle() -> void:
	if is_instance_valid(_fantasma_idle_player):
		_fantasma_idle_player.stop()
	_fantasma_idle_source_id = 0


func _stop_fantasma_audio() -> void:
	_stop_fantasma_idle()
	for audio_player in _fantasma_windup_players.values():
		if is_instance_valid(audio_player):
			audio_player.stop()


func _on_fantasma_exiting(source_id: int) -> void:
	if _fantasma_idle_source_id == source_id:
		_stop_fantasma_idle()
	var audio_player := _fantasma_windup_players.get(source_id) as AudioStreamPlayer
	if is_instance_valid(audio_player):
		audio_player.stop()
		audio_player.queue_free()
	_fantasma_windup_players.erase(source_id)


func _update_fantasma_audio(delta: float) -> void:
	if get_tree().paused:
		return
	_fantasma_audio_time += maxf(0.0, delta)
	if _fantasma_idle_player.playing:
		var source := instance_from_id(_fantasma_idle_source_id) as Node
		if not _fantasma_is_idle(source):
			_stop_fantasma_idle()
	else:
		_fantasma_idle_source_id = 0
		_fantasma_idle_silence_remaining = maxf(0.0, _fantasma_idle_silence_remaining - delta)
	for source_id in _fantasma_windup_players.keys():
		var source := instance_from_id(int(source_id)) as Node
		if not _fantasma_source_is_audible(source):
			_on_fantasma_exiting(int(source_id))
		elif source.get("atacando") != true or source.get("avanco_iniciado") == true:
			stop_fantasma_windup_sound(int(source_id))


func play_idle_fantasma_sound(source_id: int) -> void:
	if _music_mode != &"game" or get_tree().paused or idle_fantasma.is_empty():
		return
	if not is_instance_valid(_fantasma_idle_player) or not _fantasma_idle_player.can_process():
		return
	if _fantasma_idle_player.playing or _fantasma_idle_silence_remaining > 0.0 or _has_fantasma_windup_playing():
		return
	var source := instance_from_id(source_id) as Node
	if not _fantasma_is_idle(source):
		return
	var next_allowed: float = float(source.get_meta(&"_audio_fantasma_next_idle_time", 0.0))
	if _fantasma_audio_time < next_allowed:
		return
	var probability: float = clampf(chance_idle_fantasma, 0.0, 1.0)
	if probability <= 0.0:
		return
	var minimum: float = maxf(0.0, intervalo_idle_fantasma_min)
	var maximum: float = maxf(minimum, intervalo_idle_fantasma_max)
	source.set_meta(&"_audio_fantasma_next_idle_time", _fantasma_audio_time + randf_range(minimum, maximum))
	# A tentativa que nao produz som tambem respeita o intervalo individual.
	if probability < 1.0 and randf() >= probability:
		return
	var candidates: Array[AudioStream] = idle_fantasma.duplicate()
	if candidates.size() > 1 and _fantasma_last_idle != null:
		candidates.erase(_fantasma_last_idle)
	var sound: AudioStream = candidates.pick_random()
	_fantasma_idle_player.stream = sound
	_fantasma_idle_player.volume_db = volume_idle_fantasma_db
	_fantasma_idle_player.play()
	_fantasma_last_idle = sound
	_fantasma_idle_source_id = source_id
	_fantasma_idle_silence_remaining = maxf(0.0, silencio_idle_fantasma)


func play_fantasma_windup_sound(source_id: int) -> void:
	if _music_mode != &"game" or get_tree().paused:
		return
	var source := instance_from_id(source_id) as Node
	if not _fantasma_source_is_audible(source):
		return
	if source.get("atacando") != true or source.get("avanco_iniciado") == true:
		return
	# O aviso de ataque tem prioridade sobre as vozes ocasionais de idle.
	_stop_fantasma_idle()
	var audio_player := _fantasma_windup_players.get(source_id) as AudioStreamPlayer
	if not is_instance_valid(audio_player):
		audio_player = AudioStreamPlayer.new()
		audio_player.name = "FantasmaWindUp_%d" % source_id
		audio_player.bus = BUS_ENEMIES
		audio_player.process_mode = Node.PROCESS_MODE_PAUSABLE
		audio_player.autoplay = false
		audio_player.max_polyphony = 1
		audio_player.stream = windup_fantasma
		add_child(audio_player)
		_fantasma_windup_players[source_id] = audio_player
	if audio_player.playing:
		return
	audio_player.volume_db = volume_windup_fantasma_db
	audio_player.play()


func stop_fantasma_windup_sound(source_id: int) -> void:
	var audio_player := _fantasma_windup_players.get(source_id) as AudioStreamPlayer
	if is_instance_valid(audio_player):
		audio_player.stop()


# ============================================================
# ESQUELETO TOUREIRO: IDLE E ATAQUE COMPLETO ATE O FIM DO RECUO
# ============================================================

func _prepare_toureiro_audio() -> void:
	_toureiro_idle_player = _get_or_create_effect_player(&"ToureiroIdle")
	_toureiro_idle_player.bus = BUS_ENEMIES
	_toureiro_idle_player.process_mode = Node.PROCESS_MODE_PAUSABLE
	_toureiro_idle_player.autoplay = false
	_toureiro_idle_player.max_polyphony = 1
	_toureiro_idle_player.stop()
	for sounds in [idle_toureiro, attacking_toureiro]:
		for index in range(sounds.size()):
			sounds[index] = _make_one_shot_audio(sounds[index])


func _register_toureiro_events(node: Node) -> void:
	for signal_info in node.get_signal_list():
		var signal_name: StringName = signal_info["name"]
		if not TOUREIRO_EVENTS.has(signal_name):
			continue
		var method_name: StringName = TOUREIRO_EVENTS[signal_name]
		var callback := Callable(self, method_name).bind(node.get_instance_id())
		var argument_count: int = signal_info["args"].size()
		if argument_count > 0:
			callback = callback.unbind(argument_count)
		_connect_once(node, signal_name, callback)
	_connect_once(node, &"tree_exiting", _on_toureiro_exiting.bind(node.get_instance_id()))


func _toureiro_source_is_audible(source: Node) -> bool:
	if not is_instance_valid(source) or not source.is_inside_tree() or source.is_queued_for_deletion():
		return false
	if source.get("morto") == true:
		return false
	var source_room_id: int = int(source.get_meta(&"audio_room_id", 0))
	return source_room_id == 0 or source_room_id == _active_music_room_id


func _toureiro_is_idle(source: Node) -> bool:
	if not _toureiro_source_is_audible(source) or source.get("atacando") == true or source.get("recuando") == true:
		return false
	var animator := source.get("animation_player") as AnimationPlayer
	var idle_name: StringName = StringName(source.get("anim_idle"))
	return is_instance_valid(animator) and idle_name != &"" and animator.current_animation == idle_name


func _has_toureiro_attack_playing() -> bool:
	for audio_player in _toureiro_attack_players.values():
		if is_instance_valid(audio_player) and audio_player.playing:
			return true
	return false


func _stop_toureiro_idle() -> void:
	if is_instance_valid(_toureiro_idle_player):
		_toureiro_idle_player.stop()
	_toureiro_idle_source_id = 0


func _stop_toureiro_audio() -> void:
	_stop_toureiro_idle()
	for audio_player in _toureiro_attack_players.values():
		if is_instance_valid(audio_player):
			audio_player.stop()


func _on_toureiro_exiting(source_id: int) -> void:
	if _toureiro_idle_source_id == source_id:
		_stop_toureiro_idle()
	var audio_player := _toureiro_attack_players.get(source_id) as AudioStreamPlayer
	if is_instance_valid(audio_player):
		audio_player.stop()
		audio_player.queue_free()
	_toureiro_attack_players.erase(source_id)


func _update_toureiro_audio(delta: float) -> void:
	if get_tree().paused:
		return
	_toureiro_audio_time += maxf(0.0, delta)
	if _toureiro_idle_player.playing:
		var source := instance_from_id(_toureiro_idle_source_id) as Node
		if not _toureiro_is_idle(source):
			_stop_toureiro_idle()
	else:
		_toureiro_idle_source_id = 0
		_toureiro_idle_silence_remaining = maxf(0.0, _toureiro_idle_silence_remaining - delta)
	for source_id in _toureiro_attack_players.keys():
		var source := instance_from_id(int(source_id)) as Node
		if not _toureiro_source_is_audible(source):
			_on_toureiro_exiting(int(source_id))
		elif source.get("atacando") != true or source.get("recuo_terminado") == true:
			stop_toureiro_attack_sound(int(source_id))


func play_idle_toureiro_sound(source_id: int) -> void:
	if _music_mode != &"game" or get_tree().paused or idle_toureiro.is_empty():
		return
	if not is_instance_valid(_toureiro_idle_player) or not _toureiro_idle_player.can_process():
		return
	if _toureiro_idle_player.playing or _toureiro_idle_silence_remaining > 0.0 or _has_toureiro_attack_playing():
		return
	var source := instance_from_id(source_id) as Node
	if not _toureiro_is_idle(source):
		return
	var next_allowed: float = float(source.get_meta(&"_audio_toureiro_next_idle_time", 0.0))
	if _toureiro_audio_time < next_allowed:
		return
	var probability: float = clampf(chance_idle_toureiro, 0.0, 1.0)
	if probability <= 0.0:
		return
	var minimum: float = maxf(0.0, intervalo_idle_toureiro_min)
	var maximum: float = maxf(minimum, intervalo_idle_toureiro_max)
	source.set_meta(&"_audio_toureiro_next_idle_time", _toureiro_audio_time + randf_range(minimum, maximum))
	if probability < 1.0 and randf() >= probability:
		return
	var candidates: Array[AudioStream] = idle_toureiro.duplicate()
	if candidates.size() > 1 and _toureiro_last_idle != null:
		candidates.erase(_toureiro_last_idle)
	var sound: AudioStream = candidates.pick_random()
	_toureiro_idle_player.stream = sound
	_toureiro_idle_player.volume_db = volume_idle_toureiro_db
	_toureiro_idle_player.play()
	_toureiro_last_idle = sound
	_toureiro_idle_source_id = source_id
	_toureiro_idle_silence_remaining = maxf(0.0, silencio_idle_toureiro)


func play_toureiro_attack_sound(source_id: int) -> void:
	if _music_mode != &"game" or get_tree().paused or attacking_toureiro.is_empty():
		return
	var source := instance_from_id(source_id) as Node
	if not _toureiro_source_is_audible(source):
		return
	if source.get("atacando") != true or source.get("recuo_terminado") == true:
		return
	_stop_toureiro_idle()
	var audio_player := _toureiro_attack_players.get(source_id) as AudioStreamPlayer
	if not is_instance_valid(audio_player):
		audio_player = AudioStreamPlayer.new()
		audio_player.name = "ToureiroAttack_%d" % source_id
		audio_player.bus = BUS_ENEMIES
		audio_player.process_mode = Node.PROCESS_MODE_PAUSABLE
		audio_player.autoplay = false
		audio_player.max_polyphony = 1
		add_child(audio_player)
		_toureiro_attack_players[source_id] = audio_player
	if audio_player.playing:
		return
	var candidates: Array[AudioStream] = attacking_toureiro.duplicate()
	var last_sound := source.get_meta(&"_audio_toureiro_last_attack", null) as AudioStream
	if candidates.size() > 1 and last_sound != null:
		candidates.erase(last_sound)
	var sound: AudioStream = candidates.pick_random()
	audio_player.stream = sound
	audio_player.volume_db = volume_ataque_toureiro_db
	audio_player.play()
	source.set_meta(&"_audio_toureiro_last_attack", sound)


func stop_toureiro_attack_sound(source_id: int) -> void:
	var audio_player := _toureiro_attack_players.get(source_id) as AudioStreamPlayer
	if is_instance_valid(audio_player):
		audio_player.stop()


# ============================================================
# MOSQUETEIRO: IDLE, DISPARO E BIP PROGRESSIVO DO TIRO MAIS PROXIMO
# ============================================================

func _prepare_mosqueteiro_audio() -> void:
	_mosqueteiro_idle_player = _get_or_create_effect_player(&"MosqueteiroIdle")
	_mosqueteiro_warning_player = _get_or_create_effect_player(&"MosqueteiroWarning")
	_mosqueteiro_shot_player = _get_or_create_effect_player(&"MosqueteiroShots")
	for audio_player in [_mosqueteiro_idle_player, _mosqueteiro_warning_player, _mosqueteiro_shot_player]:
		audio_player.bus = BUS_ENEMIES
		audio_player.process_mode = Node.PROCESS_MODE_PAUSABLE
		audio_player.autoplay = false
		audio_player.max_polyphony = 1
		audio_player.stop()
	for index in range(idle_mosqueteiro.size()):
		idle_mosqueteiro[index] = _make_one_shot_audio(idle_mosqueteiro[index])
	attacking_mosqueteiro = _make_one_shot_audio(attacking_mosqueteiro)
	warning_mosqueteiro = _make_one_shot_audio(warning_mosqueteiro)
	# Um canal monofonico impede que estampidos identicos somem seus volumes,
	# inclusive quando dois disparos separados ainda teriam caudas sobrepostas.
	_mosqueteiro_shot_player.stream = attacking_mosqueteiro
	_mosqueteiro_warning_player.stream = warning_mosqueteiro


func _register_mosqueteiro_events(node: Node) -> void:
	for signal_info in node.get_signal_list():
		var signal_name: StringName = signal_info["name"]
		if not MOSQUETEIRO_EVENTS.has(signal_name):
			continue
		var method_name: StringName = MOSQUETEIRO_EVENTS[signal_name]
		var callback := Callable(self, method_name).bind(node.get_instance_id())
		var argument_count: int = signal_info["args"].size()
		if argument_count > 0:
			callback = callback.unbind(argument_count)
		_connect_once(node, signal_name, callback)
	_connect_once(node, &"tree_exiting", _on_mosqueteiro_exiting.bind(node.get_instance_id()))


func _mosqueteiro_source_is_audible(source: Node) -> bool:
	if not is_instance_valid(source) or not source.is_inside_tree() or source.is_queued_for_deletion():
		return false
	if source.get("morto") == true:
		return false
	var source_room_id: int = int(source.get_meta(&"audio_room_id", 0))
	return source_room_id == 0 or source_room_id == _active_music_room_id


func _mosqueteiro_is_idle(source: Node) -> bool:
	if not _mosqueteiro_source_is_audible(source) or source.get("atacando") == true:
		return false
	var animator := source.get("animation_player") as AnimationPlayer
	var idle_name: StringName = StringName(source.get("_anim_idle"))
	return is_instance_valid(animator) and idle_name != &"" and animator.current_animation == idle_name


func _stop_mosqueteiro_idle() -> void:
	if is_instance_valid(_mosqueteiro_idle_player):
		_mosqueteiro_idle_player.stop()
	_mosqueteiro_idle_source_id = 0


func _stop_mosqueteiro_warning() -> void:
	if is_instance_valid(_mosqueteiro_warning_player):
		_mosqueteiro_warning_player.stop()
	_mosqueteiro_warning_source_id = 0
	_mosqueteiro_warning_phase = 0.0


func _stop_mosqueteiro_audio() -> void:
	_stop_mosqueteiro_idle()
	_stop_mosqueteiro_warning()
	_mosqueteiro_ultimo_disparo_time = -INF
	_mosqueteiro_ultima_sala_disparo = -1
	# O estampido ja emitido pode terminar naturalmente apos a troca de cena.


func _on_mosqueteiro_exiting(source_id: int) -> void:
	if _mosqueteiro_idle_source_id == source_id:
		_stop_mosqueteiro_idle()
	if _mosqueteiro_warning_source_id == source_id:
		_stop_mosqueteiro_warning()


func _update_mosqueteiro_audio(delta: float) -> void:
	if get_tree().paused:
		return
	_mosqueteiro_audio_time += maxf(0.0, delta)
	if _mosqueteiro_idle_player.playing:
		var source := instance_from_id(_mosqueteiro_idle_source_id) as Node
		if not _mosqueteiro_is_idle(source):
			_stop_mosqueteiro_idle()
	else:
		_mosqueteiro_idle_source_id = 0
		_mosqueteiro_idle_silence_remaining = maxf(0.0, _mosqueteiro_idle_silence_remaining - delta)
	_update_mosqueteiro_warning(delta)


func _mosqueteiro_warning_interval(remaining: float, total: float) -> float:
	var initial: float = maxf(0.05, intervalo_aviso_mosqueteiro_inicial)
	var final_interval: float = clampf(intervalo_aviso_mosqueteiro_final, 0.05, initial)
	var fraction: float = clampf(remaining / maxf(0.001, total), 0.0, 1.0)
	return lerpf(final_interval, initial, fraction)


func _update_mosqueteiro_warning(delta: float) -> void:
	var selected_id: int = 0
	var remaining: float = INF
	var total: float = 1.0
	# Um unico aviso representa o tiro mais iminente da sala atual.
	for source in get_tree().get_nodes_in_group(GROUP_MOSQUETEIRO):
		if not _mosqueteiro_source_is_audible(source) or not source.has_method(&"get_audio_warning_snapshot"):
			continue
		var snapshot: Dictionary = source.call(&"get_audio_warning_snapshot")
		if snapshot.is_empty():
			continue
		var time_left: float = float(snapshot.get("restante", 0.0))
		if time_left <= 0.0 or time_left >= remaining:
			continue
		remaining = time_left
		total = float(snapshot.get("duracao", 1.0))
		selected_id = source.get_instance_id()
	if selected_id == 0:
		_stop_mosqueteiro_warning()
		return
	_stop_mosqueteiro_idle()
	var interval: float = _mosqueteiro_warning_interval(remaining, total)
	if selected_id != _mosqueteiro_warning_source_id:
		_mosqueteiro_warning_player.stop()
		_mosqueteiro_warning_source_id = selected_id
		_mosqueteiro_warning_phase = 1.0
	else:
		_mosqueteiro_warning_phase += maxf(0.0, delta) / interval
	if _mosqueteiro_warning_phase < 1.0:
		return
	# Um quadro lento produz no maximo um bip, sem rajada de sons atrasados.
	_mosqueteiro_warning_phase = fmod(_mosqueteiro_warning_phase, 1.0)
	_mosqueteiro_warning_player.volume_db = volume_aviso_mosqueteiro_db
	# Um canal unico evita sobreposicao se o arquivo for maior que o intervalo.
	_mosqueteiro_warning_player.stop()
	_mosqueteiro_warning_player.play()


func play_idle_mosqueteiro_sound(source_id: int) -> void:
	if _music_mode != &"game" or get_tree().paused or idle_mosqueteiro.is_empty():
		return
	if not is_instance_valid(_mosqueteiro_idle_player) or not _mosqueteiro_idle_player.can_process():
		return
	if _mosqueteiro_idle_player.playing or _mosqueteiro_idle_silence_remaining > 0.0 or _mosqueteiro_warning_source_id != 0:
		return
	var source := instance_from_id(source_id) as Node
	if not _mosqueteiro_is_idle(source):
		return
	var next_allowed: float = float(source.get_meta(&"_audio_mosqueteiro_next_idle_time", 0.0))
	if _mosqueteiro_audio_time < next_allowed:
		return
	var probability: float = clampf(chance_idle_mosqueteiro, 0.0, 1.0)
	if probability <= 0.0:
		return
	var minimum: float = maxf(0.0, intervalo_idle_mosqueteiro_min)
	var maximum: float = maxf(minimum, intervalo_idle_mosqueteiro_max)
	source.set_meta(&"_audio_mosqueteiro_next_idle_time", _mosqueteiro_audio_time + randf_range(minimum, maximum))
	if probability < 1.0 and randf() >= probability:
		return
	var candidates: Array[AudioStream] = idle_mosqueteiro.duplicate()
	if candidates.size() > 1 and _mosqueteiro_last_idle != null:
		candidates.erase(_mosqueteiro_last_idle)
	var sound: AudioStream = candidates.pick_random()
	_mosqueteiro_idle_player.stream = sound
	_mosqueteiro_idle_player.volume_db = volume_idle_mosqueteiro_db
	_mosqueteiro_idle_player.play()
	_mosqueteiro_last_idle = sound
	_mosqueteiro_idle_source_id = source_id
	_mosqueteiro_idle_silence_remaining = maxf(0.0, silencio_idle_mosqueteiro)


func play_mosqueteiro_attack_sound(source_id: int) -> void:
	if _music_mode != &"game" or get_tree().paused:
		return
	var source := instance_from_id(source_id) as Node
	if not _mosqueteiro_source_is_audible(source):
		return
	_stop_mosqueteiro_idle()
	if _mosqueteiro_warning_source_id == source_id:
		_stop_mosqueteiro_warning()
	if not is_instance_valid(_mosqueteiro_shot_player) or not _mosqueteiro_shot_player.can_process():
		return
	# A salva do esquadrao emite um sinal por inimigo no mesmo quadro.
	# Trata os sinais proximos como um unico som, sem atrasar o primeiro tiro.
	var janela: float = maxf(0.001, janela_salva_mosqueteiro)
	if (
		_mosqueteiro_ultima_sala_disparo == _active_music_room_id
		and _mosqueteiro_audio_time - _mosqueteiro_ultimo_disparo_time < janela
	):
		return
	_mosqueteiro_shot_player.volume_db = volume_disparo_mosqueteiro_db
	_mosqueteiro_shot_player.stop()
	_mosqueteiro_shot_player.play()
	_mosqueteiro_ultimo_disparo_time = _mosqueteiro_audio_time
	_mosqueteiro_ultima_sala_disparo = _active_music_room_id


# Metodos antigos continuam disponiveis durante a migracao para os sinais.
# Remova chamadas manuais de UI quando o controle usar os sons automaticos.
func play_button_sound() -> void:
	_play_effect(ui_player, button_sound)


func play_new_game_sound() -> void:
	_play_effect(ui_player, newGame_sound)


func play_hover_sound() -> void:
	_play_effect(ui_player, hover_sound)


func play_option_sound() -> void:
	_play_effect(ui_player, option_sound)


func play_switch_sound() -> void:
	_play_effect(ui_player, switch_sound)


func play_slider_sound() -> void:
	_play_effect(ui_player, slider_sound)


func play_dash_sound() -> void:
	_play_effect(player_sfx, dash_sound.pick_random())


func play_damage_sound() -> void:
	_play_effect(player_sfx, damage_sound.pick_random())


func play_death_sound() -> void:
	_play_effect(player_sfx, death_sound)


func play_empty_inspiration_sound() -> void:
	_play_effect(player_sfx, emptyInspiration_sound)


func play_change_instrument_sound(instrumento: StringName = &"") -> void:
	_reset_instrument_solos()
	# Mantem compatibilidade com chamadas antigas sem argumento.
	if instrumento == &"":
		instrumento = StringName(Global.save_data["weapons"]["ativa"])
	match String(instrumento).strip_edges().to_lower():
		"pandeiro", "tambourine":
			_play_effect(weapons_player, tambourineSwitch_sound)
		"trompete", "trumpet":
			_play_effect(weapons_player, trumpetSwitch_sound)
		"violino", "violin":
			_play_effect(weapons_player, violinSwitch_sound)


func play_trumpet_miss_sound() -> void:
	_play_instrument_miss(&"trompete", trumpetMiss_sound)


func play_tambourine_miss_sound() -> void:
	_play_instrument_miss(&"pandeiro", tambourineMiss_sound)


func play_violin_miss_sound() -> void:
	_play_instrument_miss(&"violino", violinMiss_sound)


func _play_instrument_miss(instrument: StringName, sounds: Array[AudioStream]) -> void:
	if _rhythm_feedback_mode == RhythmFeedbackMode.NO_WRONG_NOTES:
		# O solo ja esta sincronizado: abre sua audibilidade mesmo no MISS.
		_open_instrument_solo(instrument)
		return

	_solo_until[instrument] = -1.0
	if _rhythm_feedback_mode == RhythmFeedbackMode.NORMAL and not sounds.is_empty():
		_play_effect(weapons_player, sounds.pick_random())


func play_instrument_rhythm_sound(instrumento: StringName, acertou: bool) -> void:
	if acertou:
		_open_instrument_solo(instrumento)
		return
	match _normalize_instrument(instrumento):
		&"trompete":
			play_trumpet_miss_sound()
		&"pandeiro":
			play_tambourine_miss_sound()
		&"violino":
			play_violin_miss_sound()


func play_door_open_sound() -> void:
	if _get_room_audio_kind(_get_current_audio_room()) == &"boss":
		return
	_play_effect(world_sfx, doorOpen_sound)


func play_door_close_sound() -> void:
	if _get_room_audio_kind(_get_current_audio_room()) == &"boss":
		return
	_play_effect(world_sfx, doorClose_sound)


func play_delete_save_sound() -> void:
	_play_effect(ui_player, deleteSave_sound)


func play_carcere_attack_sound(source_id: int = 0) -> void:
	_play_carcere_vocalization(attacking_carcere, &"attack", chance_ataque_carcere, source_id)


func play_missing_carcere_sound() -> void:
	# Catalogo atual: a vocalizacao ja e oferecida no inicio do ataque.
	pass


func play_dying_carcere_sound() -> void:
	# Reservado para quando um arquivo de morte for cadastrado.
	pass


func play_idle_carcere_sound(source_id: int = 0) -> void:
	_play_carcere_vocalization(idle_carcere, &"idle", chance_vocalizacao_carcere, source_id)


func play_walking_carcere_sound(_source_id: int = 0) -> void:
	# Sem arquivo de caminhada no catalogo atual.
	pass


func play_chasing_carcere_sound(_source_id: int = 0) -> void:
	# Sem arquivo de perseguicao no catalogo atual.
	pass


# Ponto de reproducao para armas, quando seus sons forem cadastrados.
func play_weapon_sound(sound: AudioStream) -> void:
	_play_effect(weapons_player, sound)


# ============================================================
# CARCEREIRO: ACOES, IDLE OCASIONAL E MOVIMENTO CONTINUO
# ============================================================

func _load_carcereiro_sound(file_name: String) -> AudioStream:
	var paths: Array[String] = [CARCEREIRO_AUDIO_DIR + file_name]
	# O primeiro arquivo foi informado com dois espacos antes do hifen.
	var normalized: String = file_name.replace("  -", " -")
	if normalized != file_name:
		paths.append(CARCEREIRO_AUDIO_DIR + normalized)
	for path in paths:
		if ResourceLoader.exists(path):
			var sound := load(path) as AudioStream
			if sound != null:
				return sound
	push_warning("AudioManager: som do Carcereiro nao encontrado: " + file_name)
	return null


func _prepare_carcereiro_audio() -> void:
	var catalog: Dictionary = {
		&"quick": ["SFX-2  - CarcereiroAttack1.wav", "SFX-2 - CarcereiroAttack2.wav", "SFX-2 - CarcereiroAttack3.wav"],
		&"bump": ["SFX-2 - CarcereiroBump1.wav", "SFX-2 - CarcereiroBump2.wav"],
		&"idle": ["SFX-2 - CarcereiroIdle1.wav", "SFX-2 - CarcereiroIdle2.wav"],
		&"command": ["SFX-2 - CarcereiroRetreatScream1.wav", "SFX-2 - CarcereiroRetreatScream2.wav"],
		&"scream": ["SFX-2 - CarcereiroScream1.wav", "SFX-2 - CarcereiroScream2.wav"],
		&"windup": ["SFX-2 - CarcereiroWindUp1.wav", "SFX-2 - CarcereiroWindUp2.wav"],
	}
	for kind in catalog:
		var sounds: Array[AudioStream] = []
		for file_name in catalog[kind]:
			var sound: AudioStream = _load_carcereiro_sound(String(file_name))
			if sound != null:
				sounds.append(_make_one_shot_audio(sound))
		_carcereiro_sounds[kind] = sounds
	var run_source: AudioStream = _load_carcereiro_sound("SFX-2 - CarcereiroRun.wav")
	if run_source != null:
		_carcereiro_run_sound = _make_looping_audio(run_source)
	_carcereiro_idle_player = _get_or_create_effect_player(&"CarcereiroIdle")
	_carcereiro_idle_player.bus = BUS_ENEMIES
	_carcereiro_idle_player.process_mode = Node.PROCESS_MODE_PAUSABLE
	_carcereiro_idle_player.autoplay = false
	_carcereiro_idle_player.max_polyphony = 1
	_carcereiro_idle_player.stop()


func _make_looping_audio(source: AudioStream) -> AudioStream:
	var sound := source.duplicate() as AudioStream
	if sound is AudioStreamWAV:
		sound.loop_begin = 0
		sound.loop_end = maxi(1, int(round(sound.get_length() * float(sound.mix_rate))))
		sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
	elif sound is AudioStreamMP3:
		sound.loop_offset = 0.0
		sound.loop = true
	elif sound is AudioStreamOggVorbis:
		sound.loop_offset = 0.0
		sound.loop = true
	return sound


func _register_carcereiro_events(node: Node) -> void:
	for signal_info in node.get_signal_list():
		var signal_name: StringName = signal_info["name"]
		if not CARCEREIRO_EVENTS.has(signal_name):
			continue
		var callback := Callable(self, CARCEREIRO_EVENTS[signal_name]).bind(node.get_instance_id())
		var argument_count: int = signal_info["args"].size()
		if argument_count > 0:
			callback = callback.unbind(argument_count)
		_connect_once(node, signal_name, callback)
	_connect_once(node, &"tree_exiting", _on_carcereiro_exiting.bind(node.get_instance_id()))


func _carcereiro_source_is_audible(source: Node) -> bool:
	if not is_instance_valid(source) or not source.is_inside_tree() or source.is_queued_for_deletion():
		return false
	if source.get("morto") == true or not source.can_process():
		return false
	var room_id: int = int(source.get_meta(&"audio_room_id", 0))
	if room_id == 0 and source.has_method(&"_sala_do_inimigo"):
		var room := source.call(&"_sala_do_inimigo", source) as Node
		if is_instance_valid(room):
			room_id = room.get_instance_id()
	return room_id == 0 or room_id == _active_music_room_id


func _get_carcereiro_snapshot(source: Node) -> Dictionary:
	if not _carcereiro_source_is_audible(source) or not source.has_method(&"get_carcereiro_audio_snapshot"):
		return {}
	return source.call(&"get_carcereiro_audio_snapshot")


func _get_carcereiro_channel(channels: Dictionary, source_id: int, prefix: String) -> AudioStreamPlayer:
	var audio_player := channels.get(source_id) as AudioStreamPlayer
	if is_instance_valid(audio_player):
		return audio_player
	audio_player = AudioStreamPlayer.new()
	audio_player.name = prefix + "_%d" % source_id
	audio_player.bus = BUS_ENEMIES
	audio_player.process_mode = Node.PROCESS_MODE_PAUSABLE
	audio_player.autoplay = false
	audio_player.max_polyphony = 1
	add_child(audio_player)
	channels[source_id] = audio_player
	return audio_player


func _stop_carcereiro_idle() -> void:
	if is_instance_valid(_carcereiro_idle_player):
		_carcereiro_idle_player.stop()
	_carcereiro_idle_source_id = 0


func _stop_carcereiro_audio() -> void:
	_stop_carcereiro_idle()
	for channels in [_carcereiro_action_players, _carcereiro_run_players]:
		for audio_player in channels.values():
			if is_instance_valid(audio_player):
				audio_player.stop()


func _on_carcereiro_exiting(source_id: int) -> void:
	if _carcereiro_idle_source_id == source_id:
		_stop_carcereiro_idle()
	for channels in [_carcereiro_action_players, _carcereiro_run_players]:
		var audio_player := channels.get(source_id) as AudioStreamPlayer
		if is_instance_valid(audio_player):
			audio_player.stop()
			audio_player.queue_free()
		channels.erase(source_id)


func _update_carcereiro_audio(delta: float) -> void:
	if _music_mode != &"game":
		_stop_carcereiro_audio()
		return
	if get_tree().paused:
		return
	_carcereiro_audio_time += maxf(0.0, delta)
	if _carcereiro_idle_player.playing:
		var source := instance_from_id(_carcereiro_idle_source_id) as Node
		var snapshot: Dictionary = _get_carcereiro_snapshot(source)
		if not bool(snapshot.get("idle", false)):
			_stop_carcereiro_idle()
	else:
		_carcereiro_idle_source_id = 0
		_carcereiro_idle_silence_remaining = maxf(0.0, _carcereiro_idle_silence_remaining - delta)
	# Limpa tambem instancias que sairam da sala ou deixaram de processar.
	for channels in [_carcereiro_action_players, _carcereiro_run_players]:
		for source_id in channels.keys():
			var source := instance_from_id(int(source_id)) as Node
			if not _carcereiro_source_is_audible(source):
				_on_carcereiro_exiting(int(source_id))
	for source in get_tree().get_nodes_in_group(GROUP_CARCEREIRO):
		var snapshot: Dictionary = _get_carcereiro_snapshot(source)
		if snapshot.is_empty():
			continue
		var source_id: int = source.get_instance_id()
		var action_player := _carcereiro_action_players.get(source_id) as AudioStreamPlayer
		if is_instance_valid(action_player) and action_player.playing:
			if StringName(snapshot.get("acao", &"")) != StringName(action_player.get_meta(&"carcereiro_action", &"")):
				action_player.stop()
		var run_player := _carcereiro_run_players.get(source_id) as AudioStreamPlayer
		if not bool(snapshot.get("movendo", false)):
			if is_instance_valid(run_player):
				run_player.stop()
			continue
		if _carcereiro_run_sound == null:
			continue
		if not is_instance_valid(run_player):
			run_player = _get_carcereiro_channel(_carcereiro_run_players, source_id, "CarcereiroRun")
			run_player.stream = _carcereiro_run_sound
		run_player.volume_db = volume_corrida_carcereiro_db
		run_player.pitch_scale = maxf(0.1, velocidade_som_dash_carcereiro) if bool(snapshot.get("dash", false)) else 1.0
		if not run_player.playing:
			run_player.play()


func _play_carcereiro_action(kind: StringName, source_id: int) -> void:
	if _music_mode != &"game" or get_tree().paused:
		return
	var source := instance_from_id(source_id) as Node
	var snapshot: Dictionary = _get_carcereiro_snapshot(source)
	if StringName(snapshot.get("acao", &"")) != kind:
		return
	var sounds: Array = _carcereiro_sounds.get(kind, [])
	if sounds.is_empty():
		return
	_stop_carcereiro_idle()
	var run_player := _carcereiro_run_players.get(source_id) as AudioStreamPlayer
	if is_instance_valid(run_player):
		run_player.stop()
	var audio_player: AudioStreamPlayer = _get_carcereiro_channel(_carcereiro_action_players, source_id, "CarcereiroAction")
	if audio_player.playing and StringName(audio_player.get_meta(&"carcereiro_action", &"")) == kind:
		return
	var candidates: Array = sounds.duplicate()
	var history_key: StringName = StringName("_audio_carcereiro_last_" + String(kind))
	var previous: AudioStream = null
	if source.has_meta(history_key):
		previous = source.get_meta(history_key) as AudioStream
	if candidates.size() > 1 and previous != null:
		candidates.erase(previous)
	var sound: AudioStream = candidates.pick_random()
	audio_player.stop()
	audio_player.stream = sound
	audio_player.pitch_scale = 1.0
	audio_player.volume_db = volume_acoes_carcereiro_db
	audio_player.set_meta(&"carcereiro_action", kind)
	audio_player.play()
	source.set_meta(history_key, sound)


func play_idle_carcereiro_sound(source_id: int) -> void:
	if _music_mode != &"game" or get_tree().paused:
		return
	var source := instance_from_id(source_id) as Node
	var snapshot: Dictionary = _get_carcereiro_snapshot(source)
	if not bool(snapshot.get("idle", false)):
		return
	var sounds: Array = _carcereiro_sounds.get(&"idle", [])
	if sounds.is_empty() or _carcereiro_idle_player.playing or _carcereiro_idle_silence_remaining > 0.0:
		return
	var next_allowed: float = float(source.get_meta(&"_audio_carcereiro_next_idle_time", 0.0))
	if _carcereiro_audio_time < next_allowed:
		return
	var probability: float = clampf(chance_idle_carcereiro, 0.0, 1.0)
	if probability <= 0.0:
		return
	var minimum: float = maxf(0.0, intervalo_idle_carcereiro_min)
	var maximum: float = maxf(minimum, intervalo_idle_carcereiro_max)
	source.set_meta(&"_audio_carcereiro_next_idle_time", _carcereiro_audio_time + randf_range(minimum, maximum))
	if probability < 1.0 and randf() >= probability:
		return
	var candidates: Array = sounds.duplicate()
	if candidates.size() > 1 and _carcereiro_last_idle != null:
		candidates.erase(_carcereiro_last_idle)
	var sound: AudioStream = candidates.pick_random()
	_carcereiro_idle_player.stream = sound
	_carcereiro_idle_player.volume_db = volume_idle_carcereiro_db
	_carcereiro_idle_player.play()
	_carcereiro_idle_source_id = source_id
	_carcereiro_last_idle = sound
	_carcereiro_idle_silence_remaining = maxf(0.0, silencio_idle_carcereiro)


func play_carcereiro_quick_sound(source_id: int) -> void:
	_play_carcereiro_action(&"quick", source_id)


func play_carcereiro_windup_sound(source_id: int) -> void:
	_play_carcereiro_action(&"windup", source_id)


func play_carcereiro_bump_sound(source_id: int) -> void:
	_play_carcereiro_action(&"bump", source_id)


func play_carcereiro_scream_sound(source_id: int) -> void:
	_play_carcereiro_action(&"scream", source_id)


func play_carcereiro_command_sound(source_id: int) -> void:
	_play_carcereiro_action(&"command", source_id)


# ------------------------------------------------------------
# Touro: bancos novos, ligados aos eventos reais do moveset.
# ------------------------------------------------------------
func _prepare_touro_audio() -> void:
	_touro_audio = TOURO_AUDIO_SCRIPT.new()
	_touro_audio.name = "TouroAudio"
	add_child(_touro_audio)
	_touro_audio.configurar(self)


func _register_touro_events(node: Node) -> void:
	if is_instance_valid(_touro_audio):
		_touro_audio.registrar(node)
	_connect_once(node, &"golpe_acertou_player", _on_touro_hit_player.bind(node.get_instance_id()))


func _stop_touro_audio() -> void:
	if is_instance_valid(_touro_audio):
		_touro_audio.parar_todos()


func _update_touro_audio(delta: float) -> void:
	if is_instance_valid(_touro_audio):
		_touro_audio.atualizar(delta)
