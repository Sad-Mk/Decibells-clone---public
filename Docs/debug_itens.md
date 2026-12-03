# Debug de itens e melhorias

Durante uma partida, pressione **F2** para abrir ou fechar o menu. Ele está
disponível ao executar pelo editor ou em uma exportação de debug. Exportações
de release não criam a interface nem habilitam seus ajustes.

Na aba **Itens**, cada linha mostra um item do catálogo e sua quantidade atual.
Use **−10**, **−**, **+** e **+10**, ou digite uma quantidade e confirme com Enter.
Na aba **Melhorias**, os mesmos controles ajustam os níveis de **Fôlego**,
**Ritmo** e **Finesse**. O mínimo é zero; não há teto definido para as quantidades
ou níveis. Os limites normais de cada efeito continuam valendo, como a recarga
do Dash nunca ficar negativa.

Os ajustes atualizam os efeitos e o inventário do Menu de Pausa imediatamente,
sem gastar moedas ou pontos de melhoria. Adicionar Vela Dourada também aplica
sua cura inicial de 30 por cópia; remover cópias reduz o bônus de cura, mas não
desfaz a vida já recuperada. Ajustar Baralho, Espelho ou Vitrola reaplica apenas
esse item na sala atual, permitindo testar sem sair dela. Fora de uma sala,
esses três itens aguardam a próxima entrada para ativar.

Os botões inferiores permitem:

- **Limpar inventário:** remover todos os itens e seus bônus ativos.
- **Zerar melhorias:** voltar as três categorias ao nível zero, sem alterar os
  pontos disponíveis.
- **Recriar itens da sala:** recriar Espelhos, restaurar a Vitrola e sortear
  novamente as cartas do Baralho. Copas pode curar novamente nesse sorteio.

A partida fica pausada enquanto o menu estiver aberto, com cursor de menu.
Fechá-lo restaura a pausa anterior ou mantém a pausa de outra interface aberta.
Os ajustes não gravam um save por conta própria, mas entram nas próximas
gravações normais da partida, inclusive no salvamento ao comprar na loja.

## Customização

| Caminho | O que editar |
| --- | --- |
| `Assets/Scenes/UI/Debug/MenuDebug.tscn` | Layout, cores, textos, abas e botões; propriedade `tecla_atalho` para trocar F2. |
| `Assets/Scenes/UI/Debug/LinhaDebug.tscn` | Aparência de cada linha, ícone e campo numérico. Mantenha `allow_greater` habilitado para quantidades acima do `max_value` visual. |
| `Assets/Scripts/UI/Debug/MenuDebug.gd` | Abertura, pausa, montagem das listas e comandos dos botões. |
| `Assets/Scripts/UI/Debug/LinhaDebug.gd` | Incrementos e sinais de cada linha. |
| `Assets/Scripts/Systems/Debug/AjustesDebug.gd` | Alterações da partida, cura, níveis e reaplicação dos itens da sala. |
| `Assets/Scripts/Player/sonata3d-geral.gd` | Criação automática da interface em builds de debug. |

As linhas de itens são instâncias de `LinhaDebug.tscn`, preenchidas a partir do
catálogo compartilhado. Adicionar um item ao catálogo também o disponibiliza
nesse menu.

## Verificação

Depois de importar o projeto:

```sh
godot --headless --path . res://tests/test_menu_debug.tscn
```

O teste usa Player e interface reais, uma sala com piso de teste e um slot
temporário. Verifica atalho, controles, quantidades altas, efeitos imediatos,
níveis, pausa, mouse, reaplicação na sala e persistência pelo SaveManager.
