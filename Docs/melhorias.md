# Melhorias da partida

Cada nível da partida concede um ponto. Cada investimento custa um ponto e aumenta
um nível de Fôlego, Ritmo ou Finesse. Uma nova partida começa com zero pontos; os
níveis e pontos de saves existentes são preservados.

| Categoria | Dano por nível | Alcance por nível | Benefício secundário por nível |
| --- | --- | --- | --- |
| Fôlego | +30% no Trompete | +0,03 unidades no raio da hitbox do Trompete | -0,06 s de espera para recuperar Fôlego após um MISS |
| Ritmo | +30% no Pandeiro | +0,03 unidades no raio da hitbox do Pandeiro | +0,03 s de tolerância para acertar as notas |
| Finesse | +30% no Violino | +0,03 unidades na distância percorrida pelo projétil | -0,15 s na espera após o Dash |

O bônus de dano é aditivo sobre o valor-base: três níveis somam +90%, tanto no
dano normal quanto no crítico. Calcular um ataque não altera os valores-base do save.

A espera-base de Fôlego é 1,5 s; a do Dash é 2,5 s. Ambas podem chegar a zero.
O menu apresenta a redução realmente aplicada e o incremento do próximo nível,
inclusive quando só falta parte de um incremento para zerar a espera. Dano e
alcance continuam evoluindo depois desse limite. A duração do movimento do Dash,
0,25 s, é mantida; o contador da HUD inclui movimento e espera.

A tolerância do ritmo vale para as três armas e cresce em segundos, em ambos os
lados do instante da nota. Com uma janela-base de 60 ms, Ritmo nível 1 permite
acertos até 90 ms antes ou depois. Fôlego reduz a espera de recuperação após erro,
sem mudar a taxa de recuperação nem encurtar o bloqueio do Carcereiro.

As categorias não concedem os antigos aumentos de vida/Fôlego máximos, regeneração,
área de efeito de todas as armas ou projéteis teleguiados. Os itens são implementados
separadamente, começando pela Vela Dourada; veja [efeitos_itens.md](efeitos_itens.md).
O comportamento teleguiado continua disponível no script do projétil para a futura
implementação da Resina de Breu.

## Arquivos de configuração

- `Assets/Scripts/Systems/0-global/ProgressionManager.gd`: valores por nível,
  esperas-base, cálculos, pontos e gravação das melhorias.
- `Assets/Scripts/Systems/Upgrades/melhoria_definicao.gd`: textos e atualização do menu.
- `Assets/Scenes/UI/upgrades/UpgradePopup.tscn`: aparência dos três cartões.
- `Assets/Scripts/Player/sonata3d-geral.gd`: aplicação de alcance, Fôlego e Dash.
- `Assets/Scripts/UI/RhythmSystem/rhythm_system.gd`: aplicação da tolerância de tempo.

Os bônus consultam o `ProgressionManager` diretamente: o menu não precisa existir
para que um player restaurado receba suas melhorias. Cada compra grava o slot
ativo antes de emitir os sinais. Se a gravação falhar, o ponto e o nível anterior
são restaurados e o menu explica a falha. Sem slot ativo, testes isolados podem
investir pontos apenas em memória.

## Verificação

Com o projeto importado, execute:

```sh
godot --headless --path . res://tests/test_melhorias.tscn
```

O teste utiliza as cenas reais do player, projétil, ritmo e menu, incluindo uma
checagem de alcance com colisões 3D. Também verifica XP, pontos, dano normal/crítico,
unidades dos bônus, limites, save/load e falha de gravação. A falha simulada produz
um erro esperado de abertura no `SaveManager`; o resultado final deve ter zero falhas.
