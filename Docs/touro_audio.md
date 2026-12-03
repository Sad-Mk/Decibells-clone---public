# Sons do Touro

Os áudios são instalados manualmente. Antes de abrir o projeto com estes scripts, extraia o ZIP novo e copie seu conteúdo para `Assets/Audio/SFX/Enemies/Touro/Novo/`, preservando os nomes e subpastas. Por exemplo: `Novo/geral/entrada/entrada.wav`, `Novo/corrida/aviso/aviso.wav` e `Novo/rochas/rochas.wav`. Não inclua a pasta externa `boi novo sons` entre `Novo` e essas subpastas. Esta alteração de código não adiciona nem substitui WAVs no repositório.

 `TouroAudio.gd` organiza os bancos e recebe eventos do moveset pelo `AudioManager`. Os arquivos antigos permanecem no projeto, mas a integração do Touro usa os novos bancos.

| Evento | Áudio e comportamento |
| --- | --- |
| Entrada | `geral/entrada` no começo da entrada |
| Rugido | Preparação ao iniciar; voz sorteada e pressão no instante em que o efeito é aplicado |
| Respiração | Duas variações sorteadas, parado ou stunnado, com pausas curtas entre arquivos completos |
| Ajuste de direção | Casco arrastando e bufadas espaçadas |
| Receber dano | Três variações, com intervalo mínimo de 0,4 s; golpe fatal usa a morte |
| Contato corporal | Som próprio, apenas com dano confirmado no Sonata |
| Corrida | Aviso no primeiro e no último avanço; arrancada e passos durante o deslocamento |
| Parede | Batida pequena nos avanços intermediários; grande no impacto final |
| Chifrada e Coice | Movimento ao executar; batida compartilhada apenas se o dano for confirmado |
| Pisão | Impacto no chão e um pulso para cada onda emitida |
| Pulo | Saída e pouso nos eventos reais do salto |
| Rochas | Assobios na passagem perto do Sonata; `rochas.wav` somente ao quebrar por colisão |
| Tomates | Queda nos 0,25 s anteriores ao impacto; impacto ao tocar o chão, mesmo sem acertar o Sonata |
| Morte | Grito ao iniciar a morte; queda no fim da animação; caudas podem terminar após remover o chefe |

Rugidos e respirações não são separados por fase. Bancos com várias opções sorteiam sem repetir imediatamente a opção anterior. As respirações são arquivos avulsos, sem exigir uma emenda perfeita de loop.

Em `AudioManager`, categoria **Sons do Touro**, podem ser ajustados os volumes de vozes, respiração, ações, corrida, impactos, ondas, rochas e tomates. `Intervalo Passos Touro` controla a cadência de referência a velocidade 8. O alcance, intervalo e número de vozes dos tomates limitam a sobreposição das chuvas grandes. A queda usa duas vozes, alcance menor e volume 6 dB mais baixo; rochas também têm limite de duas vozes por tipo. Sons respeitam pausa, sala ativa e troca de cena. Os volumes iniciais precisam ser avaliados ouvindo a batalha com música e efeitos do Sonata.

Para repetir a validação automática, com Python 3, Godot 4.7 e ffmpeg instalados:

```sh
python tests/touro_audio/run.py
```

`GODOT` pode indicar outro caminho para o executável. O runner cria um projeto temporário e executa 39 verificações de carregamento, eventos, variações, acertos confirmados, ondas, objetos, limites de vozes, pausa, sala e morte. Os WAVs novos são reais; dependências de áudio de outros sistemas são substituídas por silêncio somente nesse projeto temporário. Isso verifica integração e sincronização dos eventos, sem substituir a audição da mixagem nem um teste completo da Boss Room.
