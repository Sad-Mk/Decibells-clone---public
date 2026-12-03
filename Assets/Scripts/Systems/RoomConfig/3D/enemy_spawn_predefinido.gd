class_name EnemySpawnPredefinido
extends Marker3D

## A sala cria o inimigo quando o combate começa.
## Arraste a cena .tscn completa do inimigo para este campo.
@export var cena_inimigo: PackedScene

@export_group("Ondas")
## Usado quando a sala ativa Usar Ondas. Elemento 0 = onda 1, elemento 1 = onda 2...
## Deixe um elemento vazio para este ponto não criar nenhum inimigo naquela onda.
@export var cenas_por_onda: Array[PackedScene] = [null, null, null]


func obter_cena_onda(numero_onda: int) -> PackedScene:
	var indice: int = numero_onda - 1
	if indice < 0 or indice >= cenas_por_onda.size():
		return null
	return cenas_por_onda[indice]
