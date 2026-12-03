extends Node
##declaração de variaveis
var fullscreen := false

var slot := 0
var current_slot := slot

#===============================================
#VARIAVEL PARA RETORNO DE DADOS NA TELA DE MORTE
#===============================================
var tempo_jogo: float = 0.0
var contando_tempo := false
var inimigos_mortos : float = 0



## Area de declaração de variavel
#--variavel de save dos dados da Run
var save_data: Dictionary = {
	# ============================================================
	# JOGADOR
	# ============================================================
	"player": {
		"vida": {
			"maxBase": 100.0,
			"max": 100.0,
			"atual": 100.0
		},

		"regeneracaoBase": {
			"vidaPorSegundo": 0.0,
			"municaoPorSegundo": 0.0
		},

		"invulnerabilidadeDuracao": 0.0,
		"velocidadeMovimento": 0.0,
		"velocidadeAtaque": 0.0,

		"esquiva": {
			"cooldown": 0.0,
			"tamanho": 0.0
		},

		"combo": {
			"atual": 0,
			"multiplicadorPontuacao": 1.0
		},

		"estado": "vivo",

		"municao": {
			"maxBase": 100.0,
			"max": 100.0,
			"atual": 100.0
		},

		"dinheiro": 0,
		"efeitosAtivos": [],

		"pocaoCura": {
			"quantidade": 0,
			"cooldown": 0.0,
			"cura": 0.0
		}
	},


	# ============================================================
	# ATRIBUTOS DAS CATEGORIAS DE ARMAS
	# ============================================================
	"stats": {
		"folego": {
			"nivel": 1,
			"multiplicadorDano": 1.0,
			"reducaoGastoMunicao": 0.0,
			"margemErro": 0.0,
			"multiplicadorVida": 1.0
		},

		"ritmo": {
			"nivel": 1,
			"multiplicadorDano": 1.0,
			"reducaoGastoMunicao": 0.0,
			"margemErro": 0.0,
			"multiplicadorVida": 1.0
		},

		"finesse": {
			"nivel": 1,
			"multiplicadorDano": 1.0,
			"reducaoGastoMunicao": 0.0,
			"margemErro": 0.0,
			"multiplicadorVida": 1.0
		}
	},


	# ============================================================
	# MELHORIAS PERMANENTES DA PARTIDA
	# ============================================================
	"melhorias": {
		"pontos_disponiveis": 0,

		"folego": 0,
		"ritmo": 0,
		"finesse": 0
	},


	# ============================================================
	# ARMAS
	# ============================================================
	"weapons": {
		"ativa": "trompete",

		"trompete": {
			"tipo": "folego",

			"dano": {
				"unico": 15.0,
				"critico": 30.0
			},

			"municao": {
				"custoUnico": 0.0
			},

			"projetil": {
				"velocidade": 0.0,
				"alcance": 0.0,
				"dispersao": 0.0
			},

			"ataque": {
				"knockback_base": 0.0,
				"raio_efeito_base": 0.0
			},

			"efeito": " "
		},

		"pandeiro": {
			"tipo": "ritmo",

			"dano": {
				"unico": 8.0,
				"critico": 20.0
			},

			"municao": {
				"custoUnico": 0.0
			},

			"projetil": {
				"velocidade": 0.0,
				"alcance": 0.0,
				"dispersao": 0.0
			},

			"ataque": {
				"knockback_base": 0.0,
				"raio_efeito_base": 0.0
			},

			"efeito": " "
		},

		"violino": {
			"tipo": "finesse",

			"dano": {
				"unico": 10.0,
				"critico": 50.0
			},

			"municao": {
				"custoUnico": 0.0
			},

			"projetil": {
				"velocidade": 20.0,
				"alcance": 15.0,
				"dispersao": 1.0
			},

			"ataque": {
				"knockback_base": 0.0,
				"raio_efeito_base": 0.0
			},

			"efeito": " "
		}
	},


	# ============================================================
	# INVENTÁRIO
	# ============================================================
	"inventory": {
		"capacidadeMax": 0,
		"itens": [],
		"equipados": [],
		"armas": ["trompete", "pandeiro", "violino"]
	},


	# ============================================================
	# DADOS DA PARTIDA
	# ============================================================
	"run": {
		"tutorial_inicio_pendente": true,
		"cutscene_inicio_pendente": true,
		"seed": 0,
		"dinheiro": 0,
		"xp": 0,
		"nivel": 1,
		"tempo_jogo": 0.0,
		"concluida": false,
		"inimigos_mortos": 0,
		"room_progress": {},
		"lojas": {},
		"baralho": {},
		"mortes": 0,
		"pontuacao": 0,
		"comboMax": 0,

		"andar": {
			"numero": 1,

			"partitura": {
				"musicaAtual": null,
				"notas": []
			},

			"musicasDisponiveis": [],

			"posicao": {
				"x": 0,
				"y": 0
			},

			"mapa": [],
			"abates": 0,

			"precisao": {
				"ritmo": 0.0,
				"nota": 0.0,
				"geral": 0.0
			}
		},

		"sonataMorto": false
	},


	# ============================================================
	# INIMIGOS
	# ============================================================
	"enemies": {
		"carcere": {
			"vida": {
				"max": 100.0,
				"atual": 100.0
			},

			"dano": 10.0,
			"velocidadeAtaque": 1.0,
			"distanciaAtaque": 1.0,
			"velocidadeMovimento": 1.0
		},

		"fantasma": {
			"vida": {
				"max": 100.0,
				"atual": 100.0
			},

			"dano": 10.0,
			"velocidadeAtaque": 1.0,
			"distanciaAtaque": 1.0,
			"velocidadeMovimento": 4.0
		}
	}
}

# Cópia dos dados originais para iniciar novas partidas.
var save_data_padrao: Dictionary = {}

#--variavel responsavel por armazenar as configuraçoes
var settings_data = {
   "settingsVolume": {
	"volumeMusica": 0.0,
	"volumeEfeitos": 0.0,
	"volumeGeral": 0.0
  },
  "settingsKeybinds": {
	"up_key": "",
	"down_key": "",
	"left_key": "",
	"right_key": "",
	"interact_key": "",
	"pause_key": "",
	"attack1_key":"",
	"attack2_key": "",
	"dash_key": "",
	"trompete_key": "",
	"pandeiro_key": "",
	"violino_key": "",
  }
}

##função pra debug
func criar_save_teste(slot: int):
	var dados = {
		"run": {
			"mortes": 27
		}
	}

	var path = "user://save_%s.json" % slot

	var file = FileAccess.open(path, FileAccess.WRITE)

	file.store_string(JSON.stringify(dados))

	file.close()

func testar_save() -> void:
	Global.save_data["run"]["mortes"] = 27
	Global.save_data["player"]["vida"]["atual"] = 42.0

	var salvou: bool = SaveManager.salvar(1)
	print("Salvou: ", salvou)

	Global.save_data["run"]["mortes"] = 0
	Global.save_data["player"]["vida"]["atual"] = 100.0

	var carregou: bool = SaveManager.carregar(1)
	print("Carregou: ", carregou)

	print("Mortes: ", Global.save_data["run"]["mortes"])
	print("Vida: ", Global.save_data["player"]["vida"]["atual"])

func partida_concluida() -> bool:
	var run_data: Variant = save_data.get("run", {})
	if not run_data is Dictionary:
		return false
	var concluida: Variant = run_data.get("concluida", false)
	return concluida is bool and concluida

func _process(delta: float) -> void:
	if contando_tempo:
		if partida_concluida():
			contando_tempo = false
			return

		tempo_jogo += delta

		# Mantém o tempo atualizado nos dados da partida.
		var run_data: Variant = save_data.get("run", {})

		if run_data is Dictionary:
			run_data["tempo_jogo"] = tempo_jogo

func _ready() -> void:
	# Guarda a estrutura inicial antes de qualquer partida.
	if save_data_padrao.is_empty():
		save_data_padrao = save_data.duplicate(true)

	SaveManager.carregar_config()

	print("Global carregado")

func resetar_save_data() -> void:
	if save_data_padrao.is_empty():
		push_error("Global: os dados padrão ainda não foram inicializados.")
		return

	save_data = save_data_padrao.duplicate(true)

func _input(event):
	#--evento que faz o f11 minimizar a tela
	if event.is_action_pressed("f11"):
		if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)

#função que tras a quantidade de mortes para a tela se baseando no valor mortes do save
func pegar_mortes(slot: int) -> int:
	var path = "user://save_%s.json" % slot

	if !FileAccess.file_exists(path):
		return 0
	var file = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return 0
	var texto = file.get_as_text()
	file.close()
	var json = JSON.parse_string(texto)
	if json == null:
		return 0
	return json["run"]["mortes"]
