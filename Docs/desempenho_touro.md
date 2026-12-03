# Otimização da arena do Touro

## O que mudou

- A arena mantém as seis chamas animadas. As luzes das tochas agora têm alcance local de 11 unidades, sem sombras, e a iluminação do centro vem de uma única luz de preenchimento. Antes, as seis luzes tinham alcance de 27 unidades e o script reescrevia sua energia em todo frame.
- O `WorldEnvironment` duplicado com bloom de tela inteira foi removido da arena. A iluminação usa o ambiente já existente no jogo, inclusive o ajuste de brilho.
- A câmera mantém o FOV de 25 graus e o acompanhamento do Sonata, com distância máxima de renderização de 90 unidades.
- O mapa procedural fica oculto e com o processamento suspenso enquanto o jogador está na arena final. O estado das salas é preservado e o mapa pode ser reativado ao retornar ou regenerar uma run.
- A `CombatArea` volta a ter o tamanho da arena: o raio global passa de aproximadamente 269,4 para 22,45 unidades. Ela continua detectando o jogador sem participar de colisões de outras áreas.
- O Touro não usa mais os sensores da IA antiga nem os diagnósticos constantes por padrão. As consultas de dano são reutilizadas e contatos impossíveis entre caixas são descartados antes de consultar a física.
- Os tomates reutilizam uma malha de duas superfícies e a geometria de seus avisos; não é mais necessário criar sete malhas de modelo por tomate. As ondas do pisão desenham somente a faixa circular que cresce, em vez de desenhar grandes planos e descartar quase todos os pixels.

O dano, a quantidade e o tempo dos ataques, a distorção das ondas, os avisos de impacto, a música e os efeitos sonoros não foram alterados.

## Verificação

Com o projeto importado no Godot 4.7, execute:

```sh
godot --headless --path . res://tests/test_desempenho_touro.tscn
godot --headless --path . --script res://tests/test_camera_arena_touro.gd
```

Os testes verificam a suspensão e reativação do mapa, a cobertura e iluminação da arena, a equivalência dos contatos físicos, o compartilhamento de geometria e os tempos de impacto dos efeitos.

O piso principal da arena (`Collision/Floor`) já contém uma escala não uniforme em um cilindro, que o Jolt corrige automaticamente e pode registrar como erro no carregamento. A geometria desse piso foi mantida para não alterar o alcance dos ataques. Esse aviso não demonstra um erro introduzido por esta otimização.

## Comparação nos computadores da escola

1. Use a mesma resolução, modo de tela e limite de FPS nas duas versões; para medir o ganho real, deixe o limite desativado.
2. Compare FPS e tempo de quadro em uma sala normal, na fase 1 do Touro e na fase 2. Observe também a corrida com tomates e o pisão com ondas.
3. No depurador do Godot, acompanhe os monitores de FPS, tempo de física, objetos renderizados e chamadas de desenho. O Visual Profiler ajuda a distinguir o custo de CPU do de GPU.
4. Confira a iluminação, os avisos dos tomates e as aberturas das ondas em movimento, além da vitória e do retorno via debug.

Não há uma meta de FPS garantida sem medir a versão nova no mesmo hardware.
