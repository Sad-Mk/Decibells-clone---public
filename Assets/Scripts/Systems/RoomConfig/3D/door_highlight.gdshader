shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

void fragment() {
	// Núcleo branco e halo suave, mesmo quando o bloom global está desativado.
	float distance_from_core = abs(UV.x * 2.0 - 1.0);
	float core = 1.0 - smoothstep(0.16, 0.29, distance_from_core);
	float halo = 1.0 - smoothstep(0.0, 1.0, distance_from_core);
	ALBEDO = vec3(1.0);
	ALPHA = max(core * 0.85, halo * halo * 0.50);
}
