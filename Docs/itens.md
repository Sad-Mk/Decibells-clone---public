# Compra e inventário

O catálogo compartilhado está em `Assets/Data/Itens/CatalogoItens.tres`.
Edite nele o nome, o preço, as descrições, os `SpriteFrames` e a animação de cada item.
A loja e o inventário usam esses mesmos recursos. Para substituir os placeholders,
troque os quadros da animação correspondente; o inventário mostra seu primeiro
quadro disponível. Mantenha `id_item` único e estável, mesmo ao mudar o nome ou a arte.

Passar o mouse ou focar uma oferta mostra sua descrição. Clicar ou confirmar compra
uma unidade. O saldo vem de `ProgressionManager`, o mesmo usado pela HUD e pelas
moedas coletadas. Uma oferta vendida fica marcada e indisponível. Faltando moedas,
a descrição informa quanto falta.

Os dados ficam no save existente:

- `inventory.itens`: lista de IDs, uma entrada por unidade comprada. Aceita IDs
  repetidos e não consulta o antigo campo `capacidadeMax`.
- `run.lojas["seed:andar"]`: IDs das ofertas (quatro na cena atual) e lista `comprados`.

A quantidade exibida acompanha os nós `AnimatedSprite2D` chamados `ItemSlot1`,
`ItemSlot2`, etc., filhos de `Control/Margem/Layout` em
`Assets/Scenes/Loja/TelaLoja.tscn`. É possível duplicar um slot e dar a ele o próximo
número para acrescentar uma oferta; descrição, destaque, compra e navegação são
ligados automaticamente. O catálogo limita a quantidade de ofertas distintas.
Ao abrir a loja, saves antigos com três ofertas recebem a quarta sem trocar as
anteriores nem liberar novamente os itens vendidos.

Fechar a loja ou carregar a partida preserva ofertas e compras. Outro andar tem
seu próprio estoque e permite obter novas cópias. Comprar salva o slot ativo; se a
gravação falhar, dinheiro, inventário e oferta voltam ao estado anterior. Em testes
isolados sem slot ativo (`current_slot < 0`), a compra funciona apenas em memória.
Uma nova partida limpa inventário e lojas junto com os demais dados da run.

`InventarioPausa.tscn` mostra uma grade com rolagem à direita do menu de pausa.
Ao abrir as configurações, o painel dá lugar a elas e reaparece quando são fechadas.
A Vela Dourada já aplica cura na compra e bônus de cura por cópia. Os parâmetros
ficam no catálogo e sua descrição é gerada a partir deles. O Manto de Adagas já
causa dano ao colidir com inimigos durante o Dash, uma vez por inimigo por Dash.
O Bocal de Ouro já acrescenta recuo e lentidão de 0,3 s aos acertos do Trompete,
com valores por cópia no catálogo e intensidade reduzida em mini-chefes.
O Parche de Alta Qualidade repete a onda do Pandeiro após 0,15 s, com penalidade
inicial de 30% no dano, reduzida em seis pontos percentuais por cópia extra.
A segunda onda tem raio e tamanho visual 30% menores, sem aumentar com cópias.
Intervalo e valores ficam no grupo **Efeitos do Pandeiro** do catálogo.
A Resina de Breu faz os tiros do Violino perseguirem suavemente o inimigo mais
próximo por 0,5 s, somando 0,2 s por cópia extra. Durações e força da curva ficam
no grupo **Efeitos do Violino** do catálogo; não alteram dano, velocidade ou alcance.
O Baralho de Cartas sorteia uma carta por cópia ao entrar em outra sala. Paus
reduz a recarga do Dash, Copas cura, Espadas soma dano às armas e Ouros aumenta a
chance de dinheiro. Os valores ficam em **Efeitos do Baralho** no catálogo.
`run.baralho` guarda as cartas atuais, impedindo novo sorteio ou cura ao carregar
a mesma sala. O sinal `InventarioManager.baralho_ativado` está disponível para os
efeitos visuais de uma próxima etapa.
O Espelho Estranho rebate pela sala e acompanha os ataques de Sonata, incluindo
Parche, Resina, Bocal e bônus de dano, com direção oposta e dano/alcance/tamanho
reduzidos. O grupo **Efeitos do Espelho** configura a progressão e a velocidade;
`Assets/Scenes/Itens/EspelhoEstranho.tscn` permite customizar o objeto flutuante.
A Vitrola cria uma entidade fixa por sala, com dano no raio do Pandeiro e
atração em 2,2 vezes esse raio, respeitando a prioridade de Sonata. Seus valores
ficam em **Efeitos da Vitrola** no catálogo; apresentação e áudio ficam em
`Assets/Scenes/Itens/Vitrola.tscn`. O estado `run.vitrola` preserva a resistência
restante e a quebra ao carregar a mesma sala.
O limite de atração é indicado por um contorno e o dano por uma onda a cada
segundo. As cartas atuais do Baralho aparecem abaixo de HP/fôlego, com oito
texturas de naipe/variante configuráveis. Veja [visuais_itens.md](visuais_itens.md).
Os efeitos implementados e planejados estão em [efeitos_itens.md](efeitos_itens.md).

Para testar combinações, **F2** abre o menu de debug durante a partida no editor
ou em builds de debug. Ele permite adicionar e remover cópias dos itens e ajustar
Fôlego, Ritmo e Finesse sem consumir recursos. Controles, reaplicação na sala e
customização estão em [debug_itens.md](debug_itens.md).

## Verificação

Com o projeto importado, execute:

```sh
godot --headless --path . res://tests/test_compra_inventario.tscn
godot --headless --path . res://tests/test_slots_loja.tscn
```

O teste usa slots temporários e verifica compras, saldo insuficiente, repetição de
cliques, persistência, saves antigos, cópias em outros andares, ícones, configurações
e rolagem com 1.000 itens. A simulação de falha de gravação produz um erro esperado
de abertura do `SaveManager`; o resultado final deve indicar zero falhas.

O teste de slots instancia a TelaLoja atual e verifica a quarta oferta, inspeção,
destaque, navegação, compra e save/load, incluindo migração de estoques antigos.
Também verifica slots adicionais, remoção de slots e catálogo menor que a cena.
