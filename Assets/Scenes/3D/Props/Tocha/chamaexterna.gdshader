
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 cor_base : source_color = vec4(0.78, 0.12, 0.035, 1.0);
uniform vec4 cor_ponta : source_color = vec4(1.0, 0.30, 0.035, 1.0);
uniform float movimento = 0.09;
uniform float velocidade = 2.8;
uniform float emissao = 1.0;
uniform float altura = 0.9;

varying float altura_local;

void vertex() {
    altura_local = VERTEX.y;

    // A deformação aumenta perto da ponta.
    float influencia = smoothstep(0.0, 0.9, VERTEX.y);

    // Movimento irregular nos lados da chama.
    VERTEX.x += sin(TIME * velocidade + VERTEX.y * 8.0)
        * movimento * influencia;

    VERTEX.z += cos(TIME * (velocidade * 0.83)
        + VERTEX.y * 6.0)
        * movimento * 0.65 * influencia;
}

void fragment() {
    float gradiente = clamp(altura_local / 0.9, 0.0, 1.0);

    ALBEDO = mix(cor_base.rgb, cor_ponta.rgb, gradiente);
    EMISSION = ALBEDO * emissao;
}
