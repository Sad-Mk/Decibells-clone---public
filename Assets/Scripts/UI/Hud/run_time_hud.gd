extends CanvasLayer

@onready var time_label: Label = $Screen/TimeLabel

var _displayed_second: int = -1


func _ready() -> void:
	# Permite detectar a abertura e o fechamento do menu de pausa.
	process_mode = Node.PROCESS_MODE_ALWAYS
	SettingsManager.show_run_time_changed.connect(_on_setting_changed)
	_on_setting_changed(SettingsManager.show_run_time)


func _process(_delta: float) -> void:
	_refresh_visibility()
	if visible:
		_update_label()


func _on_setting_changed(enabled: bool) -> void:
	# Somente a atualização visual é desativada ao ocultar o relógio.
	set_process(enabled)
	_refresh_visibility()
	if enabled:
		_update_label(true)


func _refresh_visibility() -> void:
	var should_show: bool = (
		SettingsManager.show_run_time
		and not get_tree().paused
		and not get_tree().has_group(&"cutscene_touro_ativa")
	)
	if visible != should_show:
		visible = should_show


func _update_label(force: bool = false) -> void:
	# Global é a fonte da contagem, inclusive ao carregar uma partida.
	var total_seconds: int = maxi(int(Global.tempo_jogo), 0)
	if not force and total_seconds == _displayed_second:
		return

	_displayed_second = total_seconds
	var seconds: int = total_seconds % 60
	var minutes: int = int(total_seconds / 60.0) % 60
	var hours: int = int(total_seconds / 3600.0)

	if hours > 0:
		time_label.text = "%02d:%02d:%02d" % [hours, minutes, seconds]
	else:
		time_label.text = "%02d:%02d" % [minutes, seconds]
