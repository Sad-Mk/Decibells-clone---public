extends Node3D
## Efeito independente do inimigo: nao segura recompensas nem a limpeza da sala.

const DISSOLUCAO = preload("res://Assets/Shaders/Enemies/DeathImpact.gdshader")

var _tempo: float = 0.0
var _duracao: float = 0.32
var _forca: float = 0.11
var _raio: float = 0.8
var _visual: Node3D
var _transform_visual: Transform3D
var _material_visual: ShaderMaterial
var _material_particulas: StandardMaterial3D
var _onda: MeshInstance3D
var _fragmentos: Array[Dictionary] = []


func iniciar(
	modelo: Node3D, origem: Vector3, duracao: float,
	forca: float, tamanho: float, manter_animacao: bool = false
) -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	global_transform = Transform3D(Basis.IDENTITY, origem)
	_duracao = clampf(duracao, 0.1, 1.0)
	_forca = maxf(0.0, forca)
	var malhas: Array[Node] = modelo.find_children("*", "MeshInstance3D", true, false)
	if modelo is MeshInstance3D:
		malhas.append(modelo)
	var limites := AABB()
	var encontrou_limites := false
	for no in malhas:
		var malha := no as MeshInstance3D
		if malha.mesh == null or not malha.is_visible_in_tree():
			continue
		var caixa: AABB = malha.global_transform * malha.get_aabb()
		limites = limites.merge(caixa) if encontrou_limites else caixa
		encontrou_limites = true
	var centro := origem + Vector3.UP * 0.8
	if encontrou_limites:
		centro = limites.get_center()
		_raio = clampf(maxf(limites.size.x, limites.size.z) * 0.6, 0.55, 2.2)
	_raio *= maxf(0.25, tamanho)
	if not manter_animacao:
		_criar_silhueta(modelo)
	_criar_particulas(centro - origem)
	_atualizar(0.0)


func _criar_silhueta(modelo: Node3D) -> void:
	# Sem scripts, grupos nem sinais do inimigo original.
	_visual = modelo.duplicate(0) as Node3D
	_limpar_copia(_visual)
	_visual.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(_visual)
	_visual.global_transform = modelo.global_transform
	_copiar_pose(modelo, _visual)
	_transform_visual = _visual.transform
	_material_visual = ShaderMaterial.new()
	_material_visual.shader = DISSOLUCAO
	var malhas: Array[Node] = _visual.find_children("*", "MeshInstance3D", true, false)
	if _visual is MeshInstance3D:
		malhas.append(_visual)
	for no in malhas:
		var malha := no as MeshInstance3D
		malha.material_overlay = null
		malha.material_override = _material_visual
		malha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _limpar_copia(no: Node) -> void:
	for filho in no.get_children():
		# A silhueta conserva somente a hierarquia visual e os ossos.
		if (
			not filho is Node3D or filho is CollisionObject3D
			or filho is CollisionShape3D or filho is CollisionPolygon3D
			or filho is NavigationRegion3D or filho is SkeletonModifier3D
			or filho is AudioStreamPlayer3D or filho is Light3D or filho is Camera3D
			or filho is GPUParticles3D or filho is CPUParticles3D
		):
			no.remove_child(filho)
			filho.free()
		else:
			_limpar_copia(filho)


func _copiar_pose(original: Node, copia: Node) -> void:
	if original is Skeleton3D and copia is Skeleton3D:
		var esqueleto := original as Skeleton3D
		var congelado := copia as Skeleton3D
		for indice in range(esqueleto.get_bone_count()):
			congelado.set_bone_pose_position(indice, esqueleto.get_bone_pose_position(indice))
			congelado.set_bone_pose_rotation(indice, esqueleto.get_bone_pose_rotation(indice))
			congelado.set_bone_pose_scale(indice, esqueleto.get_bone_pose_scale(indice))
		congelado.force_update_all_bone_transforms()
	for filho in copia.get_children():
		var origem := original.get_node_or_null(NodePath(String(filho.name)))
		if origem != null:
			_copiar_pose(origem, filho)


func _criar_particulas(centro: Vector3) -> void:
	_material_particulas = StandardMaterial3D.new()
	_material_particulas.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material_particulas.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material_particulas.albedo_color = Color(1.0, 0.96, 0.85, 1.0)
	_onda = MeshInstance3D.new()
	var anel := TorusMesh.new()
	anel.inner_radius = 0.88
	anel.outer_radius = 1.0
	anel.rings = 32
	anel.ring_segments = 8
	_onda.mesh = anel
	_onda.material_override = _material_particulas
	_onda.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_onda)
	_onda.position.y = 0.06
	var forma := BoxMesh.new()
	forma.size = Vector3(0.035, 0.035, 0.22) * _raio
	for indice in range(10):
		var angulo := TAU * float(indice) / 10.0 + randf_range(-0.12, 0.12)
		var direcao := Vector3(cos(angulo), randf_range(0.15, 0.8), sin(angulo)).normalized()
		var fragmento := MeshInstance3D.new()
		fragmento.mesh = forma
		fragmento.material_override = _material_particulas
		fragmento.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(fragmento)
		fragmento.position = centro
		fragmento.basis = Basis.looking_at(direcao)
		_fragmentos.append({
			"no": fragmento, "origem": centro,
			"velocidade": direcao * _raio * randf_range(2.5, 4.0)
		})


func _process(delta: float) -> void:
	_tempo += delta
	if _tempo >= _duracao:
		queue_free()
		return
	_atualizar(_tempo / _duracao)


func _atualizar(progresso: float) -> void:
	var restante := 1.0 - progresso
	_material_particulas.albedo_color.a = restante * restante
	var raio_onda := _raio * lerpf(0.2, 1.3, 1.0 - restante * restante)
	_onda.scale = Vector3(raio_onda, 0.08, raio_onda)
	for dados in _fragmentos:
		var fragmento := dados["no"] as MeshInstance3D
		var velocidade: Vector3 = dados["velocidade"]
		fragmento.position = dados["origem"] + velocidade * _tempo + Vector3.DOWN * 2.0 * _tempo * _tempo
		fragmento.scale = Vector3.ONE * lerpf(1.0, 0.25, progresso)
	if is_instance_valid(_visual):
		var dissolucao := clampf((_tempo - 0.055) / maxf(0.01, _duracao - 0.055), 0.0, 1.0)
		_material_visual.set_shader_parameter("dissolucao", dissolucao)
		var pulso := sin(minf(_tempo / 0.08, 1.0) * PI) * 0.09
		_visual.transform = _transform_visual
		_visual.scale *= (1.0 + pulso) * lerpf(1.0, 0.75, dissolucao)
		var fase := _tempo * 28.0 * TAU
		_visual.position += Vector3(cos(fase), 0.0, sin(fase) * 0.4) * _forca * restante
