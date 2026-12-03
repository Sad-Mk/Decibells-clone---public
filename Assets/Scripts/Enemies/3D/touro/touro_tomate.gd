extends Node3D
## Aviso no chao, queda visual e um unico impacto. Criado pelo moveset.

signal impactou(ponto: Vector3, acertou: bool)
signal caindo(ponto: Vector3)

const CODIGO_MARCA: String = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform float progresso : hint_range(0.0, 1.0) = 0.0;
uniform float impacto : hint_range(0.0, 1.0) = 0.0;
uniform float opacidade : hint_range(0.0, 1.0) = 1.0;
void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float disco = 1.0 - smoothstep(0.98, 1.0, d);
	float borda = disco * smoothstep(0.90, 0.94, d);
	float preenchimento = 1.0 - smoothstep(max(0.0, progresso - 0.025), progresso + 0.001, d);
	vec3 aviso = mix(vec3(1.0, 0.62, 0.08), vec3(1.0, 0.18, 0.05), progresso);
	ALBEDO = mix(aviso, vec3(0.78, 0.035, 0.02), impacto);
	ALPHA = mix(disco * 0.08 + preenchimento * disco * 0.30 + borda * 0.85,
		disco * 0.7, impacto) * opacidade;
}
"""

static var _shader_marca: Shader
static var _malha_marca: PlaneMesh
static var _malha_tomate: ArrayMesh

var _chefe: WeakRef
var _tempo: float = 0.0
var _aviso: float = 1.0
var _altura: float = 8.0
var _raio: float = 0.85
var _dano: float = 15.0
var _impactou: bool = false
var _som_queda_emitido: bool = false
var _ponto: Vector3
var _material_marca: ShaderMaterial
var _modelo: Node3D


func iniciar(chefe: Node3D, dados: Dictionary) -> void:
	_chefe = weakref(chefe)
	_ponto = dados["posicao"]
	_raio = float(dados["raio"])
	_dano = float(dados["dano"])
	_aviso = maxf(0.2, float(dados["aviso"]))
	_altura = maxf(1.0, float(dados["altura"]))
	top_level = true
	global_transform = Transform3D(Basis.IDENTITY, _ponto)
	add_to_group("tomates_touro")
	if _shader_marca == null:
		_shader_marca = Shader.new()
		_shader_marca.code = CODIGO_MARCA
	_material_marca = ShaderMaterial.new()
	_material_marca.shader = _shader_marca
	if _malha_marca == null:
		_malha_marca = PlaneMesh.new()
		_malha_marca.size = Vector2(2.0, 2.0)
	var marca: MeshInstance3D = MeshInstance3D.new()
	marca.name = "MarcaImpacto"
	marca.mesh = _malha_marca
	marca.material_override = _material_marca
	marca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var normal: Vector3 = (dados.get("normal", Vector3.UP) as Vector3).normalized()
	marca.basis = Basis(Quaternion(Vector3.UP, normal))
	marca.scale = Vector3(_raio, 1.0, _raio)
	marca.position = normal * 0.035
	add_child(marca)
	_modelo = _criar_modelo()
	_modelo.name = "TomateVisual"
	add_child(_modelo)
	_atualizar_visual()


func _physics_process(delta: float) -> void:
	var chefe: Node = _chefe.get_ref() if _chefe != null else null
	if not is_instance_valid(chefe) or not chefe.is_inside_tree() or chefe.get("morto") == true:
		queue_free()
		return
	_tempo += delta
	if not _impactou:
		_atualizar_visual()
	if not _som_queda_emitido and _tempo >= maxf(0.0, _aviso - 0.25):
		_som_queda_emitido = true
		caindo.emit(_ponto)
	if not _impactou and _tempo >= _aviso:
		_impactou = true
		_modelo.visible = false
		_material_marca.set_shader_parameter("impacto", 1.0)
		var acertou: bool = bool(chefe.call("_receber_impacto_tomate", _ponto, _raio, _dano))
		impactou.emit(_ponto, acertou)
	if _impactou:
		_material_marca.set_shader_parameter(
			"opacidade", 1.0 - clampf((_tempo - _aviso) / 0.35, 0.0, 1.0)
		)
		if _tempo >= _aviso + 0.35:
			queue_free()


func _atualizar_visual() -> void:
	var progresso: float = clampf(_tempo / _aviso, 0.0, 1.0)
	_material_marca.set_shader_parameter("progresso", progresso)
	_modelo.position.y = 0.24 + _altura * (1.0 - progresso * progresso)
	_modelo.rotation = Vector3(_tempo * 1.2, _tempo * 2.1, _tempo * 0.4)


func _criar_modelo() -> Node3D:
	# A geometria e os materiais sao compartilhados por toda a chuva.
	# Cada tomate precisa apenas de uma MeshInstance3D com duas superficies.
	if _malha_tomate == null:
		_malha_tomate = _construir_malha_tomate()
	var modelo: MeshInstance3D = MeshInstance3D.new()
	modelo.mesh = _malha_tomate
	modelo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return modelo


static func _construir_malha_tomate() -> ArrayMesh:
	var vermelho: StandardMaterial3D = StandardMaterial3D.new()
	vermelho.albedo_color = Color(0.9, 0.055, 0.025)
	vermelho.roughness = 0.45
	var verde: StandardMaterial3D = StandardMaterial3D.new()
	verde.albedo_color = Color(0.13, 0.43, 0.035)
	verde.roughness = 0.85
	var esfera: SphereMesh = SphereMesh.new()
	esfera.radius = 0.24
	esfera.height = 0.40
	esfera.radial_segments = 16
	esfera.rings = 8
	var superficie: SurfaceTool = SurfaceTool.new()
	superficie.begin(Mesh.PRIMITIVE_TRIANGLES)
	superficie.append_from(esfera, 0, Transform3D.IDENTITY)
	superficie.set_material(vermelho)
	var malha: ArrayMesh = superficie.commit()

	var haste: CylinderMesh = CylinderMesh.new()
	haste.top_radius = 0.018
	haste.bottom_radius = 0.025
	haste.height = 0.12
	haste.radial_segments = 8
	haste.rings = 0
	superficie.begin(Mesh.PRIMITIVE_TRIANGLES)
	superficie.append_from(haste, 0, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.23, 0.0)))
	var folha: SphereMesh = SphereMesh.new()
	folha.radius = 0.09
	folha.height = 0.025
	folha.radial_segments = 8
	folha.rings = 4
	for indice in range(5):
		var angulo: float = TAU * indice / 5.0
		var posicao := Vector3(cos(angulo) * 0.085, 0.185, sin(angulo) * 0.085)
		var base := Basis(Vector3.UP, -angulo).scaled_local(Vector3(1.5, 1.0, 1.0))
		superficie.append_from(folha, 0, Transform3D(base, posicao))
	superficie.set_material(verde)
	superficie.commit(malha)
	return malha
