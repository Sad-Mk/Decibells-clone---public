shader_type canvas_item;

// Captura a imagem atual da tela
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
// Intensidade do desfoque (0.0 = limpo, 5.0 = muito desfocado)
uniform float blur_amount : hint_range(0.0, 5.0) = 0.0;
// Escurecimento da tela
uniform float darken_amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
    vec4 color = textureLod(screen_texture, SCREEN_UV, blur_amount);
    color.rgb = mix(color.rgb, vec3(0.0), darken_amount);
    COLOR = color;
}