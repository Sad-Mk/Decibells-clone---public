class_name CatalogoItens
extends Resource
## Catálogo compartilhado pela loja e pelos ícones do inventário.

@export var itens: Array[ItemLoja] = []


func obter_item(id_item: StringName) -> ItemLoja:
	for item in itens:
		if item != null and item.id_item == id_item:
			return item
	return null


func obter_ids() -> Array[String]:
	var ids: Array[String] = []
	for item in itens:
		if item == null or item.id_item.is_empty():
			continue
		var id: String = String(item.id_item)
		if not ids.has(id):
			ids.append(id)
	ids.sort()
	return ids
