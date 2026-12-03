# Ondas dos itens e cartas na HUD

## Parche de Alta Qualidade

A segunda onda usa 70% do raio e da escala visual da primeira. O centro da onda
é preservado e a colisão original não é modificada. Cópias extras continuam
melhorando apenas o dano. Em ataques do Espelho, os 70% são aplicados sobre o
alcance já reduzido do Espelho.

No catálogo, o campo `reducao_raio_onda_percentual`, em **Efeitos do Pandeiro**,
permite ajustar os 30%. A descrição da loja acompanha esse valor.

## Vitrola

- O contorno dourado mostra a área externa de atração.
- Uma onda azul expande pela área interna de dano a cada segundo.
- A onda começa no mesmo tick que aplica o dano, mantendo o dano por segundo
  anterior. `intervalo_dano`, em `Vitrola.tscn`, tem padrão de 1 s.
- Os raios acompanham o Pandeiro, as melhorias de Ritmo e as cópias da Vitrola.
- As ondas respeitam a pausa, são recortadas pelo polígono da sala e desaparecem
  ao quebrar a Vitrola. Os planos visuais não criam colisões nem alteram as regras
  de atração; o objeto possui seu próprio cilindro físico.

Em `Assets/Scenes/Itens/Vitrola.tscn`, o nó **Colisao** controla o cilindro sólido:
edite `Shape > Radius/Height` e a posição do nó para ajustar o volume à arte.
O corpo usa a camada 1, de cenário, bloqueando personagens e projéteis que
consultam essa camada. O nó **Visual** usa `Shaded`, assim como Sonata, e recebe
as luzes e o escurecimento das salas automaticamente.

Edite `Assets/Scenes/Itens/EfeitosVitrola.tscn` para customizar cores, espessura,
força da distorção e duração do pulso. A cena é instanciada em `Vitrola.tscn`.
O shader fica em `Assets/Shaders/Itens/OndaVitrola.gdshader`; usa distorção radial
e contorno no estilo da onda do Touro, sem suas aberturas ou regras de dano.

## Cartas ativas

Abra **`Assets/Scenes/UI/hud/CartasHUD.tscn`** e selecione o nó raiz. Arraste as
oito imagens para os campos do script no Inspetor:

| Naipe | Carta normal | Carta de figura |
| --- | --- | --- |
| Paus | `paus_normal` | `paus_figura` |
| Copas | `copas_normal` | `copas_figura` |
| Espadas | `espadas_normal` | `espadas_figura` |
| Ouros | `ouros_normal` | `ouros_figura` |

Enquanto uma textura não estiver definida, a carta usa o naipe e a letra N ou F
como placeholder. A interface mostra todas as variantes sorteadas na sala.
Repetições da mesma variante ficam agrupadas com **×quantidade**, sem limite de
cópias, e o tooltip mostra os valores somados e os nomes das cartas sorteadas.
Isso limita o espaço ocupado a oito ícones. A arte mantém sua proporção.

`Assets/Scenes/UI/hud/CartaAtiva.tscn` controla o tamanho de cada carta,
placeholder e contador. `Assets/Scenes/UI/information/player-ig-info/Vida-Folego/lifeAndBreath.tscn`
contém a instância `CartasHUD`, posicionada abaixo das barras. Ajuste sua posição
nessa cena se mudar o layout de HP/fôlego; a escala 2 compensa a escala 0,5 da
CanvasLayer atual.

O script `Assets/Scripts/UI/Hud/CartasHUD.gd` consulta as cartas salvas, inclusive
após carregar a partida, sem sortear de novo ou repetir curas. Mudanças pelo
debug atualizam a HUD. Entrar em outra sala substitui os ícones e remover o
Baralho limpa a exibição.

## Verificação

Depois de importar o projeto, execute os testes de Parche, Vitrola e visuais:

```sh
godot --headless --path . res://tests/test_parche_alta_qualidade.tscn
godot --headless --path . res://tests/test_vitrola.tscn
godot --headless --path . res://tests/test_visuais_itens.tscn
```

Os testes verificam colisão e escala da segunda onda, preservação da primeira,
oito variantes, placeholders, texturas customizadas, contagem de repetições,
posição na HUD, load, pausa, raios e sincronização entre dano e onda da Vitrola.
