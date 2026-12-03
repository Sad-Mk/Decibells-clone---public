# Efeitos dos itens

Implementação por item, com commits na branch `itens`. A compra, as cópias no
inventário e o salvamento já estão disponíveis para todos os cadastros. Vela Dourada,
Manto de Adagas, Bocal de Ouro, Parche de Alta Qualidade, Resina de Breu, Baralho
de Cartas, Espelho Estranho e Vitrola estão implementados.

## Vela Dourada — implementada

- Cada compra restaura até **30 HP**, sem ultrapassar a vida máxima.
- Essa cura da compra é fixa. O bônus do item vale para curas posteriores.
- Cada cópia soma **5% à cura recebida**, incluindo a regeneração de vida:
  uma Vela dá 5%, duas dão 10%, três dão 15%.
- O bônus dura durante a partida e é reconstruído pelas cópias no inventário.
- Carregar o save mantém a vida salva, sem repetir a cura da compra.
- Se o save da compra falhar, a cura, a cópia, a marca de vendido e o dinheiro
  voltam ao estado anterior. A cura não ressuscita o player.

Os valores ficam em `Assets/Data/Itens/CatalogoItens.tres`, no cadastro da Vela,
em **Efeitos de cura**: `cura_ao_comprar` e `bonus_cura_recebida_percentual`.
A descrição exibida pela loja acompanha esses valores automaticamente.

`InventarioManager.curar_jogador()` aplica as curas e os bônus;
`Sonata.gain_life()` utiliza essa mesma entrada. A cura da compra entra na
transação do inventário antes de gravar o save.

## Baralho de Cartas — implementado

Ao entrar numa sala diferente da atual, sorteia uma carta por cópia do item.
Os bônus são somados entre as cartas e substituídos na próxima entrada; Copas
aplica sua cura imediatamente. Salas sem combate, de spawn e já concluídas também
ativam o Baralho. Comprar uma cópia dentro da loja passa a valer na próxima sala.

| Naipe | Carta comum | Figura |
| --- | --- | --- |
| Paus | -0,3 s na recarga do Dash | -0,5 s |
| Copas | Cura 15 HP | Cura 25 HP |
| Espadas | +5 de dano | +10 de dano |
| Ouros | +15 pontos percentuais na chance de receber dinheiro dos inimigos | +30 pontos percentuais |

São 52 resultados equiprováveis, com 13/52 para cada naipe e 3/13 de figura dentro
dele. As figuras usam os nomes definidos para o jogo: Dama, Coringa e Rei.
Cada cópia faz um sorteio independente, com reposição: cartas iguais podem ocorrer
e seus efeitos se somam, sem limite de cópias ou de 52 cartas. O RNG do Baralho é
independente do sorteio do mapa.

Paus se soma à redução de Finesse, com recarga mínima de zero, e afeta os próximos
Dashes; não reinicia uma esquiva em andamento. Espadas acrescenta dano fixo após
os multiplicadores de crítico, ritmo e melhoria, nas três armas. O dano fixo do
Manto permanece o próprio. Projéteis e a repetição do Parche guardam o dano do
ataque que os criou. Copas recebe o bônus de cura da Vela, respeita a vida máxima
e não ressuscita o player.

Ouros aumenta a chance, com limite de 100%, e preserva a quantidade de dinheiro e
o XP. `RecompensaInimigo.gd` mantém a chance implícita nos intervalos anteriores:
por exemplo, 0..1 continua com 50% sem Baralho; Ouros comum leva a 65%, e figura
a 80%. Um intervalo inteiramente positivo continua garantindo dinheiro. O novo
campo `chance_dinheiro_percentual`, no grupo **Dinheiro** do Inspector de cada
recompensa, multiplica essa chance implícita; seu padrão 100 mantém o comportamento
anterior. Depois entra o bônus aditivo de Ouros. Inimigos sem nenhuma quantia
configurada continuam sem entregar dinheiro.

`Assets/Scripts/Itens/BaralhoCartas.gd` mantém o estado em `run.baralho`, com chave
de seed/andar/sala, cartas e bônus. O `RoomTrigger` avisa a entrada antes de testar
as condições de combate. Avisos duplicados da mesma sala e oscilações de altura
na `CombatArea` não repetem o sorteio. Voltar a uma sala depois de visitar outra
faz uma nova ativação. O save existente guarda as cartas e a vida já curada:
carregar a mesma sala não sorteia novamente nem reaplica Copas. Saves antigos
sem esse estado continuam funcionando. Nova partida, mudança de andar/seed e
encerramento da run descartam os bônus anteriores.

Configure o cadastro do Baralho em `Assets/Data/Itens/CatalogoItens.tres`, no grupo
**Efeitos do Baralho**. `sortear_cartas_por_sala` habilita o item; os pares
`baralho_reducao_dash` / `baralho_reducao_dash_figura`, `baralho_cura` /
`baralho_cura_figura`, `baralho_dano` / `baralho_dano_figura` e
`baralho_chance_dinheiro_percentual` / `baralho_chance_dinheiro_figura_percentual`
definem os valores comuns e de figura. A descrição da loja acompanha o cadastro;
as mudanças valem para as próximas cartas.

`CartasHUD.tscn`, instanciada em `lifeAndBreath.tscn`, mostra as cartas da sala
abaixo das barras de HP e fôlego. Há oito texturas configuráveis: normal e figura
para cada naipe. Cartas da mesma variante compartilham um ícone com contador;
o tooltip informa as cartas e o efeito somado. Sem arte atribuída, aparece uma
carta provisória com o naipe e N/F. A interface lê o estado salvo sem sortear ou
curar novamente. `InventarioManager.baralho_ativado` continua disponível para
efeitos adicionais de ativação. Veja [visuais_itens.md](visuais_itens.md).

## Espelho Estranho — implementado

Cria um objeto flutuante que anda sozinho e rebate nas paredes, como o símbolo
de espera de DVD. Surge em cada nova sala, incluindo as sem combate, e permanece
limitado ao polígono da sala mesmo com as portas abertas. Também rebate em
obstáculos físicos internos, sem ser bloqueado por Sonata, inimigos ou outros
espelhos. A pausa congela movimento, animações e ataques. Morrer, remover Sonata
ou trocar de sala libera os espelhos, ondas e projéteis associados.

Repete o ataque permitido de Sonata no mesmo disparo, usando a arma e o resultado
rítmico originais. A direção inicial é oposta à mira de Sonata no plano X/Z.
O Pandeiro continua radial. Não avalia outra nota, não inicia outro solo e não
gasta fôlego extra. Cliques bloqueados pela recarga, morte ou falta de fôlego não
produzem reflexos.

| Cópias | Redução por espelho | Dano e medida linear do alcance/tamanho |
| --- | --- | --- |
| 1 | 70% | 30% do original |
| 2 | 60% | 40% |
| 3 | 50% | 50% |
| 4 | 40% | 60% |
| 5 | 30% | 70% |
| 6 | 20% | 80% |
| 7 | 20% e 70% | 80% e 30% |
| 12 | 20% e 20% | 80% e 80% |
| 13 | 20%, 20% e 70% | 80%, 80% e 30% |

A redução não fica abaixo de 20%. Cada grupo de seis cópias desenvolve um
espelho; os anteriores mantêm sua redução final. Cópias compradas dentro de uma
sala passam a valer na próxima entrada, pois o surgimento ocorre por sala.
O inventário salvo restaura essa progressão ao carregar, com novas posições
temporárias para os objetos.

O dano final já inclui crítico, ritmo, melhorias e Espadas do Baralho; a redução
do Espelho é aplicada uma única vez depois disso. Parche também repete a onda
espelhada com sua penalidade normal. Resina mantém o tempo e a força da perseguição
nos tiros menores do Violino. Bocal aplica recuo e lentidão, respeitando suas
regras de chefes e mini-chefes; o recuo parte do espelho. A autoria dos acertos e
o alvo de reação dos inimigos continuam sendo Sonata. Efeitos de compra, cura,
sorteio de cartas e contato do Dash não são novas ativações do ataque da arma.

Alcance, raios de colisão, deslocamentos da hitbox e visuais dos ataques recebem
o mesmo fator linear. A velocidade do projétil continua sendo a original, e o
sprite mantém o tamanho reduzido mesmo durante a perseguição. O projétil disparado
segue independente do movimento do espelho. Ondas consultam as formas atuais na
física para acertar imediatamente na nova posição/direção, sem esperar outro
quadro ou duplicar dano por várias hurtboxes.

Customize o corpo e o placeholder em `Assets/Scenes/Itens/EspelhoEstranho.tscn`.
O nó **Visual** aceita `SpriteFrames`; sem frames próprios, usa a animação do
item no catálogo. No script da cena, `altura_visual`, `amplitude_flutuacao` e
`animacao` ajustam a apresentação. O grupo **Efeitos do Espelho** do catálogo
define `criar_espelhos_por_sala`, `reducoes_espelho` e `velocidade_espelho`.
A descrição da loja acompanha a sequência.

`EspelhosSala.gd` controla o ciclo pelo `RoomTrigger`; `EspelhoEstranho.gd`
controla movimento e ataques. Os limites vêm de `get_room_footprint()` do gerador,
com fallback nas formas da `CombatArea` para salas isoladas. O sinal
`Sonata.ataque_espelhavel` só é emitido pelos ataques originais permitidos.

## Vitrola — implementada

Cria uma Vitrola parada em um ponto aleatório livre no chão da sala. O teste de
posição respeita o polígono global da sala, procura apoio no piso, evita sobrepor
paredes, props e Sonata e deixa margem nas bordas/passagens. Salas rotacionadas
também funcionam. Uma sala sem chão válido não recebe uma Vitrola flutuando.
Avisos repetidos de entrada não criam outra entidade. As cópias fortalecem uma
única Vitrola e passam a valer na próxima sala.

| Parâmetro | Primeira cópia | Cada cópia extra |
| --- | --- | --- |
| Dano por segundo | 6 | +2 |
| Resistência | 3 golpes inimigos | +1 golpe |
| Raio de dano | Mesmo raio real do Pandeiro | +30% do raio-base |
| Raio de atração | 2,2 vezes o raio de dano | Cresce junto com o raio de dano |

"120% maior" foi aplicado como 2,2 vezes o raio, e os aumentos de alcance por
cópia são aditivos: duas cópias dão 1,3 vezes o raio-base, três dão 1,6 vezes.
A referência usa a forma e a escala do ataque real do Pandeiro e acompanha as
melhorias de Ritmo durante a sala. O dano é periódico (a cada 1 s por padrão),
mantendo a taxa por segundo. Não recebe crítico ou o bônus de Espadas e não
aciona reflexos. Chefes e mini-chefes recebem dano se estiverem na área, mas
ignoram a atração. Um contorno dourado indica o raio de atração, e uma onda azul
expande no raio de dano a cada tick. A distorção segue o estilo da onda do Touro;
os planos são recortados pelos limites da sala e congelam durante a pausa.
Os dois efeitos acompanham as cópias e os aumentos de alcance de Ritmo.

A atração escolhe apenas inimigos ociosos/em `wander`, dentro do raio e da mesma
sala, sem alvo nem referência de foco em Sonata. Ela não interrompe perseguição,
contorno, preparação ou execução de um ataque contra ele. Ao receberem um acerto
de Sonata ou do Espelho, os inimigos focados na Vitrola passam imediatamente a
Sonata. O dano da própria Vitrola não faz essa provocação. Ao quebrar, somente
quem ainda estava focando nela perde esse alvo e volta a `wander`; os demais
continuam perseguindo Sonata.

Carcere, Fantasma e Esqueleto Toureiro usam seus golpes existentes para retirar
uma unidade de resistência por acerto. O Mosqueteiro usa seu hitscan, com uma
salva individual enquanto mira a Vitrola; isso preserva o esquadrão que já mira
Sonata. A Vitrola tem um cilindro sólido na camada de cenário: bloqueia o movimento
e os projéteis que colidem com essa camada. Ao quebrar, libera a passagem. Os ataques
de Sonata não a quebram.

O nó **Musica**, um `AudioStreamPlayer3D`, começa em -24 dB no bus **Music**.
`AudioManager.obter_audio_vitrola()` fornece o solo do instrumento equipado e
do perfil atual (normal, Carcereiro ou boss), com a posição correspondente na
faixa. Trocar instrumento/perfil atualiza a música; a faixa repete enquanto a
Vitrola existe. A pausa congela o item, o dano e a reprodução. Quebrar, trocar
de sala ou remover Sonata libera a entidade e seu áudio.

`run.vitrola` guarda a chave de seed/andar/sala, cópias da entrada, posição e
golpes restantes. O save existente preserva esses dados: carregar a mesma sala
não recupera resistência nem recria uma Vitrola já quebrada. Outra sala começa
com resistência completa; voltar depois de visitar outra é uma nova entrada.
Saves antigos sem esse estado continuam funcionando, e nova partida remove-o.

Customize a apresentação e o áudio em `Assets/Scenes/Itens/Vitrola.tscn`.
**Visual** aceita `SpriteFrames`; sem frames próprios, usa o placeholder da
Vitrola no catálogo. `altura_visual`, `distancia_das_bordas` e `intervalo_dano`
ficam no script da cena. **Colisao** também fornece o volume de acerto usado pelo
Mosqueteiro. Volume e atenuação ficam no nó **Musica**.

O grupo **Efeitos da Vitrola** em `Assets/Data/Itens/CatalogoItens.tres` controla
`criar_vitrola_por_sala`, `dano_vitrola_por_segundo`,
`dano_vitrola_por_copia_extra`, `golpes_vitrola`,
`golpes_vitrola_por_copia_extra`, `aumento_raio_vitrola_por_copia_percentual` e
`multiplicador_atracao_vitrola`. A descrição acompanha os valores.
`VitrolaSala.gd` controla o ciclo e as interfaces de foco/golpes; `Vitrola.gd`
controla posicionamento, dano, resistência e áudio. `EnemyAI.focar_vitrola()` e
`largar_vitrola()` mantêm as regras de prioridade e retorno ao `wander`.

## Manto de Adagas — implementado

Colidir com inimigos durante o Dash causa 25 de dano. Cada cópia adicional soma
5 ao dano: uma cópia causa 25, duas causam 30, três causam 35. Cada inimigo só pode
receber um acerto em cada Dash; outro Dash válido pode acertá-lo novamente.

O efeito vale durante o Dash, sem consumir Fôlego ou notas do ritmo. O dano do
item é fixo e não recebe os bônus de dano das categorias de armas. Um contato ao
andar, uma tentativa de Dash durante a recarga ou um player morto não o ativam.

A detecção usa as colisões reais do corpo e varreduras das hurtboxes ao longo dos
trechos percorridos, incluindo o deslizamento em paredes. Isso permite acertar
também inimigos que podem ser atravessados e evita perder contatos entre duas
atualizações da física. Corpo e hurtbox do mesmo inimigo contam como um só alvo.

Configure o cadastro do Manto em `Assets/Data/Itens/CatalogoItens.tres`, no grupo
**Efeitos do Dash**: `dano_dash` e `dano_dash_por_copia_extra`. A descrição da loja
acompanha esses valores. A lógica de contato está em
`Assets/Scripts/Itens/MantoAdagas.gd`, como componente do player. As cópias e o
bônus persistem no save e são removidos ao iniciar outra partida.

## Resina de Breu — implementada

Ao disparar, o projétil do Violino persegue levemente o inimigo mais próximo
por 0,5 s. Cada cópia adicional aumenta a duração da perseguição em 0,2 s.
Duas cópias dão 0,7 s e três dão 0,9 s. Depois desse período, o tiro segue reto
na direção em que estiver. O prazo conta desde o disparo, mesmo sem inimigos;
adquirir outro alvo não reinicia a duração. A pausa congela movimento e prazo.

A curva inicial é limitada a **90 graus por segundo**, valor de ajuste para
uma correção suave. Cópias aumentam somente o tempo, mantendo essa força. O alvo
mais próximo é reavaliado a cada passo físico, dentro das 30 unidades de
busca originais do projétil, no plano horizontal. Inimigos mortos, sem vida ou
sendo removidos são ignorados. Chefes e mini-chefes podem ser perseguidos.

Dano, crítico, multiplicador rítmico, velocidade e alcance continuam sendo os do
disparo original, com os bônus de Finesse. O alcance mede o caminho percorrido,
incluindo curvas; a Resina não aumenta o tempo de vida além desse alcance.
O tiro continua sendo destruído ao acertar ou colidir com uma parede, e múltiplas
hurtboxes não duplicam seu dano. Não há avaliação de notas nem custo de fôlego
adicionais. Finesse sozinha não concede perseguição.

Configure o cadastro da Resina em `Assets/Data/Itens/CatalogoItens.tres`, no grupo
**Efeitos do Violino**: `duracao_perseguicao_violino`,
`duracao_perseguicao_por_copia_extra` e `curva_violino_graus_por_segundo`.
A descrição da loja acompanha as durações. A busca máxima continua ajustável em
`distancia_busca_alvo`, no script da cena `Assets/Scenes/Player/Violin_Projectile.tscn`.

`Sonata.disparar_violino()` consulta o inventário e configura o tiro antes de
adicioná-lo à cena. `Assets/Scripts/Combat/violin_projectile.gd` controla a curva,
o prazo, a troca de alvo e a orientação do sprite. Alterar a arma equipada ou as
cópias do inventário não modifica um tiro já disparado; os próximos usam os novos
valores. As cópias persistem pelo save existente e uma nova partida limpa o efeito.

## Parche de Alta Qualidade — implementada

Cada ataque válido do Pandeiro produz uma segunda onda após **0,15 s**, intervalo
inicial ajustável no catálogo. Ela causa 30% menos dano com a primeira cópia.
Seu raio e tamanho visual são **30% menores**, inclusive nos Espelhos. Cópias
extras não alteram essa redução de raio.
Cada cópia adicional reduz a penalidade em seis pontos percentuais:

| Cópias | Dano da segunda onda |
| --- | --- |
| 1 | 70% do original |
| 2 | 76% |
| 3 | 82% |
| 4 | 88% |
| 5 | 94% |
| 6 ou mais | 100% |

As cópias aumentam somente o dano da repetição; há sempre uma segunda onda por
ataque. O dano guarda o crítico, o multiplicador rítmico e as melhorias do disparo
original, sem consultar outra nota, consumir mais fôlego, alterar a recarga ou
emitir um novo sinal de ataque/solo. Um miss também repete o ataque comum, conforme
as regras atuais do Pandeiro, sem aplicar outra penalidade de fôlego.

O alcance e a animação vêm de `TambourineAttack`, na cena
`Assets/Scenes/Player/Sonata-Player3d.tscn`. Cada repetição copia a forma de colisão
do disparo, aplica 70% da escala e toca a própria animação, sem reiniciar o visual
de outro ataque. A primeira onda mantém seu alcance original.
A segunda onda acompanha Sonata e acerta os inimigos dentro da área no momento
em que ocorre, incluindo alvos novos. Cada inimigo recebe no máximo um acerto
por onda, mesmo com várias hurtboxes. Continua respeitando as regras de dano e
invulnerabilidade de cada inimigo; o Parche não tem restrições a chefes.

`Assets/Scripts/Itens/ParcheAltaQualidade.gd` agenda a onda como filha do player.
A pausa congela tanto a espera quanto a animação. A morte cancela a repetição
pendente e remover o player libera seus efeitos. Trocar de arma mantém o eco
do Pandeiro já disparado. O eco não gera outra repetição.

Configure o cadastro do Parche em `Assets/Data/Itens/CatalogoItens.tres`, no grupo
**Efeitos do Pandeiro**: `repetir_onda_pandeiro`, `reducao_dano_onda_percentual`,
`reducao_raio_onda_percentual`, `reducao_penalidade_onda_por_copia` e
`intervalo_onda_pandeiro`. A descrição da loja
acompanha os valores. As cópias persistem pelo inventário existente.

## Bocal de Ouro — implementado

O Trompete empurra e aplica lentidão ao acertar. Chefes são imunes e mini-chefes
recebem metade do efeito. O recuo inicial confirmado é **0,5**, com **15%** de
lentidão. Cada cópia adicional soma **0,1** ao recuo e **cinco pontos percentuais**
à lentidão: duas cópias dão 0,6 e 20%; três dão 0,7 e 25%.

A lentidão dura **0,3 segundos por acerto**, independentemente das cópias e do tipo
de inimigo. Um novo acerto renova essa duração, sem multiplicar a intensidade.
O percentual é limitado a 100% para nunca produzir movimento invertido.

O recuo é um deslocamento em unidades do mundo, aplicado para longe de Sonata
e limitado pelas colisões do inimigo. Nos mini-chefes, uma cópia empurra 0,25
unidades e causa 7,5% de lentidão pelos mesmos 0,3 s. O Touro usa o grupo `chefes`,
e o Carcereiro usa `mini_chefes`.

O efeito só é aplicado quando o inimigo aceita o dano de um ataque do Trompete.
Ataques de Pandeiro, Violino ou Manto não o acionam. Várias hurtboxes do mesmo
inimigo não duplicam o acerto, o dano nem o recuo daquele ataque.

Os valores estão no cadastro do Bocal em `Assets/Data/Itens/CatalogoItens.tres`,
no grupo **Efeitos do Trompete**: `recuo_trompete`,
`recuo_trompete_por_copia_extra`, `lentidao_trompete_percentual`,
`lentidao_trompete_por_copia_extra_percentual` e `duracao_lentidao_trompete`.
A descrição da loja acompanha os parâmetros.

`Assets/Scripts/Itens/BocalOuro.gd` mantém a lentidão temporária e centraliza o
movimento dos quatro inimigos comuns e do Carcereiro. O efeito reduz o deslocamento
horizontal, sem sobrescrever a velocidade-base ou acumular outra multiplicação
a cada quadro. O tempo para durante a pausa e expira normalmente mesmo que a IA
de navegação do inimigo esteja desativada. As cópias persistem pelo inventário.

## Verificação

Com o projeto importado, execute:

```sh
godot --headless --path . res://tests/test_vela_dourada.tscn
godot --headless --path . res://tests/test_manto_adagas.tscn
godot --headless --path . res://tests/test_bocal_ouro.tscn
godot --headless --path . res://tests/test_parche_alta_qualidade.tscn
godot --headless --path . res://tests/test_resina_breu.tscn
godot --headless --path . res://tests/test_baralho_cartas.tscn
godot --headless --path . res://tests/test_espelho_estranho.tscn
godot --headless --path . res://tests/test_vitrola.tscn
```

O teste cobre a compra e o save, cura instantânea, cópias acumuladas, regeneração
no player real, limite de vida, load sem reaplicar a cura, nova partida, descrição
da loja e restauração em caso de falha de gravação. Essa simulação produz um erro
esperado de abertura do `SaveManager`; o resultado deve indicar zero falhas.

O teste do Manto usa a cena real do player e colisões 3D: inimigos bloqueantes,
hurtboxes atravessáveis, vários alvos em um passo físico, repetição de contatos,
deslizamento e bloqueio por paredes. Também confere cópias, save/load, parâmetros
do catálogo e a independência entre o dano do item, as armas e a Vela.

O teste do Bocal verifica acertos e recuo com colisões 3D, limite por ataque,
movimento sob lentidão, expiração e renovação, pausa, chefes e mini-chefes,
cópias, save/load e descrição da loja. Também confere a compilação dos cinco
controladores que utilizam a função de movimento compartilhada.

O teste do Parche usa a cena real do player e áreas 3D para verificar dano,
críticos, melhorias, cópias e limite de dano, intervalo, alvos que entram/saem,
animações independentes, pausa, morte, troca de arma e remoção do player. Também
confere a ausência de custos ou notas extras, a recarga original, save/load e os
parâmetros e a descrição apresentados pela loja.

O teste da Resina usa o player e o projétil reais para verificar cópias, dano,
crítico e melhorias, curva limitada, expiração, seleção/troca/perda de alvos,
ausência de alvo, pausa, paredes e dano único com várias hurtboxes. Também confere
velocidade, alcance percorrido, estabilidade em diferentes passos de física,
compra, save/load, parâmetros do catálogo e descrição da loja.

O teste do Baralho enumera os 52 resultados para verificar probabilidades exatas,
figuras e valores. Também verifica cópias, somas, Dash real, cura/Vela, as três
armas e Parche, chance/quantidade de dinheiro e XP, RoomTrigger com física real,
salas sem combate/já limpas, pausa, avisos duplicados, revisitas, save/load sem
repetir cura, saves antigos, compra, parâmetros e descrição da loja.

O teste do Espelho verifica a sequência de cópias, limites com portas abertas,
paredes físicas, salas rotacionadas, pausa, ciclo por sala, morte e save/load.
Usa Sonata e as três armas reais para conferir sincronização, direção, dano e
tamanho reduzidos, autoria e os efeitos de Parche, Resina, Bocal e Espadas,
incluindo a ausência de custos extras e o bloqueio de ataques em recarga.

O teste da Vitrola verifica chão/posicionamento, raios reais do Pandeiro,
melhorias e cópias, dano por segundo, prioridade de Sonata, chefes, limites de
sala, quebra e retorno ao wander, pausa e save/load da resistência. Também usa
os quatro controladores comuns reais para golpes, hitscan e troca de alvo,
confere a seleção de faixas/perfis, customização e a descrição na loja.
