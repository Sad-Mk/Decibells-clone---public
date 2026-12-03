shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float dissolucao : hint_range(0.0, 1.0) = 0.0;
varying vec3 posicao_modelo;

void vertex() {
	posicao_modelo = VERTEX;
}

void fragment() {
	vec3 celula = floor(posicao_modelo * 28.0);
	float ruido = fract(sin(dot(celula, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	if (dissolucao >= 1.0 || ruido < dissolucao) {
		discard;
	}
	ALBEDO = vec3(1.0);
	EMISSION = vec3(0.15);
}
