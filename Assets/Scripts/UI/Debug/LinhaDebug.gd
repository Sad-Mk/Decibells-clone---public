extends HBoxContainer

signal quantidade_alterada(id: StringName, quantidade: int)
var identificador: StringName
@onready var quantidade: SpinBox = $Quantidade


func _ready() -> void:
	quantidade.value_changed.connect(func(valor: float) -> void: quantidade_alterada.emit(identificador, int(valor)))
	$Menos10.pressed.connect(func() -> void: quantidade.value = maxf(0.0, quantidade.value - 10.0))
	$Menos1.pressed.connect(func() -> void: quantidade.value = maxf(0.0, quantidade.value - 1.0))
	$Mais1.pressed.connect(func() -> void: quantidade.value += 1.0)
	$Mais10.pressed.connect(func() -> void: quantidade.value += 10.0)


func configurar(id: StringName, nome: String, valor: int, icone: Texture2D = null) -> void:
	identificador = id
	$Nome.text = nome
	$Icone.texture = icone
	$Icone.visible = icone != null
	mostrar_quantidade(valor)


func mostrar_quantidade(valor: int) -> void:
	quantidade.set_value_no_signal(valor)
