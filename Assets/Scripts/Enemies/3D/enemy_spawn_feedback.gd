extends RefCounted
## Pulso visual curto no ponto de spawn, sem alterar o inimigo ou suas colisões.

const DURACAO: float = 0.42
const RAIO_MINIMO: float = 0.85
const RAIO_MAXIMO: float = 3.2
const COR: Color = Color(0.76, 0.94, 1.0, 0.88)
const DISTANCIA_DO_PISO: float = 0.045

static var _malha_anel: TorusMesh


static func tocar(sala: Node3D, inimigo: Node3D) -> void:
	var raio := _raio_do_inimigo(inimigo)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = COR
	material.render_priority = -1

	var anel := MeshInstance3D.new()
	anel.name = "EfeitoSpawnInimigo"
	anel.mesh = _obter_malha_anel()
	anel.material_override = material
	anel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	anel.process_mode = Node.PROCESS_MODE_PAUSABLE
	anel.top_level = true
	sala.add_child(anel)
	# Fica no ponto de surgimento mesmo quando o inimigo começa a andar.
	anel.global_transform = Transform3D(
		Basis.IDENTITY, _ponto_no_piso(sala, inimigo.global_position)
	)
	anel.scale = Vector3(raio * 0.20, 0.10, raio * 0.20)

	var animacao := anel.create_tween().set_parallel(true)
	var crescimento := animacao.tween_property(anel, "scale", Vector3(raio, 0.10, raio), DURACAO)
	crescimento.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var desvanecer := animacao.tween_property(material, "albedo_color:a", 0.0, DURACAO)
	desvanecer.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	animacao.chain().tween_callback(anel.queue_free)


static func _obter_malha_anel() -> TorusMesh:
	# Os spawns simultâneos compartilham apenas a geometria leve do anel.
	if _malha_anel == null:
		_malha_anel = TorusMesh.new()
		_malha_anel.inner_radius = 0.84
		_malha_anel.outer_radius = 1.0
		_malha_anel.rings = 32
		_malha_anel.ring_segments = 8
	return _malha_anel


static func _raio_do_inimigo(inimigo: Node3D) -> float:
	var colisao := inimigo.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var limites := _limites_colisao(colisao)
	var tamanho := maxf(limites.size.x, limites.size.z)
	# A mesma regra funciona nos inimigos comuns e no Touro.
	return clampf(tamanho * 0.60 + 0.25, RAIO_MINIMO, RAIO_MAXIMO)


static func _ponto_no_piso(sala: Node3D, origem: Vector3) -> Vector3:
	var ponto := origem
	var piso := sala.get_node_or_null("Collision/Floor")
	if piso != null:
		var altura: float = -INF
		for filho in piso.get_children():
			var colisao := filho as CollisionShape3D
			if colisao == null or colisao.disabled:
				continue
			var limites := _limites_colisao(colisao)
			# Os pisos atuais são horizontais; usa o topo da forma sob o spawn.
			if limites.size.x <= 0.0 or limites.size.z <= 0.0:
				continue
			if origem.x < limites.position.x or origem.x > limites.end.x:
				continue
			if origem.z < limites.position.z or origem.z > limites.end.z:
				continue
			altura = maxf(altura, limites.end.y)
		if altura != -INF:
			ponto.y = altura
	return ponto + Vector3.UP * DISTANCIA_DO_PISO


static func _limites_colisao(colisao: CollisionShape3D) -> AABB:
	if colisao == null or colisao.shape == null:
		return AABB()
	var forma: Shape3D = colisao.shape
	var caixa: AABB
	if forma is BoxShape3D:
		var tamanho: Vector3 = (forma as BoxShape3D).size
		caixa = AABB(-tamanho * 0.5, tamanho)
	elif forma is CylinderShape3D:
		var cilindro := forma as CylinderShape3D
		var diametro: float = cilindro.radius * 2.0
		var tamanho_cilindro := Vector3(diametro, cilindro.height, diametro)
		caixa = AABB(-tamanho_cilindro * 0.5, tamanho_cilindro)
	else:
		var visual: ArrayMesh = forma.get_debug_mesh()
		if visual == null:
			return AABB()
		caixa = visual.get_aabb()
	return colisao.global_transform * caixa
