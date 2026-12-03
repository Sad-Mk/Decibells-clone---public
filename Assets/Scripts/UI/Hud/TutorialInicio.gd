extends CanvasLayer
## Exibe uma única vez no início de cada run, sem depender da sala sorteada.

## Opcional: ao atribuir uma imagem, ela substitui as duas colunas de texto.
@export var imagem_tutorial: Texture2D

@onready var texto_controles: RichTextLabel = $Tela/Painel/Margem/Coluna/Texto/Controles
@onready var texto_hud: RichTextLabel = $Tela/Painel/Margem/Coluna/Texto/HUD
@onready var texto: HBoxContainer = $Tela/Painel/Margem/Coluna/Texto
@onready var imagem: TextureRect = $Tela/Painel/Margem/Coluna/ImagemTutorial
@onready var continuar: Button = $Tela/Painel/Margem/Coluna/Rodape/Continuar

var _aberto := false
var _pausa_propria := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	continuar.pressed.connect(_fechar)
	imagem.texture = imagem_tutorial
	imagem.visible = imagem_tutorial != null
	texto.visible = imagem_tutorial == null
	SettingsManager.bindings_changed.connect(_atualizar_texto)
	SettingsManager.input_device_changed.connect(_atualizar_texto)
	SettingsManager.toggle_sprint_changed.connect(_atualizar_texto)
	_atualizar_texto()
	texto_hud.text = (
		"[b][color=#f2d5a6]HUD — INFORMAÇÕES DA PARTIDA[/color][/b]\n\n"
		+ "[b]Vida[/b] — saúde de Sonata. Ao zerar, a run termina.\n"
		+ "[b]Fôlego[/b] — necessário para atacar. Erros de ritmo o consomem; recupera com o tempo.\n"
		+ "[b]Faixa de ritmo[/b] — ataque quando a nota chegar ao marcador. PERFECT causa dano crítico; MISS quebra o combo.\n"
		+ "[b]Esquiva[/b] — ícone indica se está disponível e o tempo de recarga.\n"
		+ "[b]Minimapa[/b] — mostra a sala atual e o progresso da exploração.\n"
		+ "[b]Nível / XP / pontos[/b] — progresso para melhorias na mesa.\n"
		+ "[b]Moedas[/b] — use para comprar itens na loja.\n"
		+ "[b]Tempo[/b] — duração da partida, se ativado.\n"
	)
	if not bool(Global.save_data.get("run", {}).get("tutorial_inicio_pendente", false)):
		queue_free()


func _process(_delta: float) -> void:
	# O gerador cria o jogador após preparar o mapa e o spawn seguro.
	# Esperar por ele evita pausar durante a geração.
	if LoadingScreen.loading_ativo or get_tree().paused or not is_instance_valid(get_tree().get_first_node_in_group("Player3d")):
		return
	set_process(false)
	var run_data: Dictionary = Global.save_data.get("run", {})
	if not bool(run_data.get("tutorial_inicio_pendente", false)):
		queue_free()
		return
	# Consome a única oportunidade, mesmo com a opção desativada.
	run_data["tutorial_inicio_pendente"] = false
	Global.save_data["run"] = run_data
	if Global.current_slot >= 0:
		SaveManager.salvar(Global.current_slot)
	if not SettingsManager.show_start_tutorial:
		queue_free()
		return
	_abrir()


func _abrir() -> void:
	_aberto = true
	_pausa_propria = true
	get_tree().paused = true
	show()
	continuar.grab_focus()


func _input(event: InputEvent) -> void:
	if _aberto and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_fechar()


func _fechar() -> void:
	if not _aberto:
		return
	_aberto = false
	hide()
	_restaurar_pausa()
	queue_free()


func _restaurar_pausa() -> void:
	if _pausa_propria:
		_pausa_propria = false
		get_tree().paused = false


func _exit_tree() -> void:
	_restaurar_pausa()


func _atualizar_texto(_mudanca: bool = false) -> void:
	var device := SettingsManager.CONTROLLER if SettingsManager.using_controller else SettingsManager.KEYBOARD
	var nome := "CONTROLE" if device == SettingsManager.CONTROLLER else "TECLADO E MOUSE"
	var mira := "Analógico direito" if device == SettingsManager.CONTROLLER else "Mouse"
	var corrida := "alternar" if SettingsManager.toggle_sprint else "segurar"
	continuar.text = "Começar (A / Cruz)" if device == SettingsManager.CONTROLLER else "Começar (Enter)"
	texto_controles.text = (
		"[b][color=#f2d5a6]CONTROLES — %s[/color][/b]\n\n" % nome
		+ "[b]Movimento[/b] — " + _movimento(device) + "\n"
		+ "[b]Mira[/b] — " + mira + "\n"
		+ "[b]Ataque[/b] — " + _atalhos("attack_unico", device) + "\n"
		+ "[b]Corrida[/b] — " + _atalhos("run", device) + " (" + corrida + ")\n"
		+ "[b]Esquiva[/b] — " + _atalhos("dodge", device) + "\n"
		+ "[b]Interagir[/b] — " + _atalhos("interact", device) + "\n"
		+ "[b]Trocar instrumento[/b] — " + _atalhos("change_weapon", device) + "\n"
		+ "[b]Pausar[/b] — " + _atalhos("pause", device) + "\n\n"
		+ "Siga os indicadores brancos para encontrar novas salas (quando ativados).\n"
		+ "A mira automática é opcional em Acessibilidade."
	)


func _atalhos(action: String, device: int) -> String:
	var labels: PackedStringArray = []
	for binding in SettingsManager.get_bindings(action, device):
		# O texto da tecla pode conter colchetes; não os interpreta como BBCode.
		labels.append(SettingsManager.binding_label(binding).replace("[", "[lb]"))
	return " / ".join(labels) if not labels.is_empty() else "Nenhum"


func _movimento(device: int) -> String:
	var actions := ["move_top", "move_left", "move_down", "move_right"]
	var arrows := ["↑", "←", "↓", "→"]
	if device == SettingsManager.CONTROLLER:
		var axes := [JOY_AXIS_LEFT_Y, JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_LEFT_X]
		var signs := [-1.0, -1.0, 1.0, 1.0]
		var padrao := true
		for i in range(actions.size()):
			var binding := SettingsManager.get_binding(actions[i], device)
			if not binding is InputEventJoypadMotion or binding.axis != axes[i] or binding.axis_value != signs[i]:
				padrao = false
				break
		if padrao:
			return "Analógico esquerdo"
	var labels: PackedStringArray = []
	for i in range(actions.size()):
		labels.append(arrows[i] + " " + _atalhos(actions[i], device))
	return "  ".join(labels)
