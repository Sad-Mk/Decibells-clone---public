Nesse arquivo eu vou dar uma breve explicada sobre a estrutura das pastas
Estrutura de Pastas:
/Assets {
   /Animations (Animações, clipes)
   /Audio (Sons, músicas, trilhas)
   /Materials (Materiais, shaders)
   /Models (Modelos 3D, personagens, props)
   /Textures (Texturas, UI, planos de fundo)
   /Scenes (Fases, cenas)
   /Scripts (Código, comportamentos)
   /Prefabs (Objetos reutilizáveis)
}
/Builds (Arquivos finais de exportação)
/Docs (Game Design Document, notas, cronogramas)
/Resources (Shaders, temas, etc.)

deixando tudo organizado fica mais facil de continuar essa jornada de desenvolvimento sem bagunça
=================================================================================================
aqui eu vou deixar um exemplo dq deixar e o formato ideal (segundo gptão) pra cada arquivo em cada pasta.

/assets/Animations
 Contém animações usadas no jogo.
 Exemplos:
 arquivos .anim

 recursos de animação do AnimationPlayer
 animações de personagens
 animações de UI
 animações de objetos (portas abrindo, alavancas)
 Exemplo:
 Animations/
   player_run.anim
   player_jump.anim
   door_open.anim
=============================================>
/assets/Audio
 Tudo relacionado a som.
 Tipos comuns:
  efeitos sonoros
  música de fundo
  vozes
  ambientação
 Formatos comuns no Godot:
  .wav
  .ogg
  .mp3
 Exemplo:
  Audio/
   SFX/
	  jump.wav
	  explosion.wav
   Music/
	  menu_theme.ogg
	  level1_theme.ogg
   Ambient/
	   chuva_theme.wav
=============================================>
/assets/Materials
 Materiais usados em objetos 3D ou 2D.
 Pode conter:
 arquivos .tres
 arquivos .material
 shaders aplicados a objetos
 Exemplo:
 Materials/
   metal.material
   wood.material
   player_material.tres
=============================================>
/assets/Models
 Modelos 3D do jogo.
 Formatos comuns:
  .glb
  .gltf
  .fbx
  .obj
 Exemplo:
  Models/
   Characters/
	  player.glb
	  enemy.glb
   Props/
	  tree.glb
	  barrel.glb
=============================================>
/assets/Prefabs
 prefabs (cenas reutilizáveis) usam vários assets juntos:
 Exemplo:
  enemy_basic.tscn
   ├ sprite.png (Textures)
   ├ enemy.gd (Scripts)
   ├ hit_sound.wav (Audio)
   └ enemy_material.tres (Materials)
=============================================>
/assets/Textures
 Imagens usadas no jogo.
 Tipos:
  texturas 3D
  sprites 2D
  UI
  backgrounds
 Formatos:
  .png
  .jpg
  .webp
 Exemplo:
 Textures/
   UI/
	  button.png
	  health_bar.png
   Characters/
	  player_diffuse.png
=============================================>
/assets/Scenes
 Contém todas as cenas do jogo.
 No Godot Engine, praticamente tudo é uma scene.
 Exemplos de cenas:
  fases
  menus
  HUD
  personagens
 Tipos de Arquivos:
  .tscn
  .scn
 Exemplo:
  Scenes/
   Levels/
	  level1.tscn
	  level2.tscn
   UI/
	  main_menu.tscn
	  pause_menu.tscn
=============================================>
/assets/Scripts
 Todo o código do jogo.
 Arquivos comuns:
  .gd (GDScript)
  .cs (C#)
 Exemplo:
  Scripts/
   Player/
	  player_controller.gd
	  player_attack.gd
   Enemies/
	  enemy_ai.gd
=============================================>
/assets/UI
 Contém todos os recursos da interface do usuário.
 Pode incluir:
  elementos do HUD
  menus do jogo
  botões
  ícones
  barras de vida
  layouts de interface
 Tipos de arquivos comuns:
  .tscn (cenas de interface)
  .png (ícones e elementos visuais)
  .tres (temas e estilos)
 Exemplo:
  UI/
   HUD/
	  health_bar.png
	  stamina_bar.png
	  hud.tscn
   Menus/
	  main_menu.tscn
	  pause_menu.tscn
	  settings_menu.tscn
   Icons/
	  sword_icon.png
	  potion_icon.png
=============================================>
/assets/VFX
 Contém efeitos visuais usados no jogo.
 Exemplos de efeitos:
  explosões
  partículas
  magia
  fumaça
  faíscas
  efeitos de impacto
 Tipos de arquivos comuns:
  .tscn (cenas de partículas)
  .tres (recursos de partículas)
  .shader (efeitos visuais)
 Exemplo:
  VFX/
   Explosions/
	  explosion_particles.tscn
	  explosion_effect.tres
   Magic/
	  magic_cast.tscn
	  magic_glow.shader
   Environment/
	  smoke_particles.tscn
	  fire_particles.tscn
=============================================>
/assets/Prefabs
 No Godot isso geralmente significa cenas reutilizáveis.
 Equivalente a prefabs de outros motores.
 Exemplos:
  inimigos
  armas
  objetos interativos
 Exemplo De estrutura da pasta:
  Prefabs/
   player.tscn
   enemy_basic.tscn
   coin.tscn
   door.tscn
=============================================>
/assets/VFX/Shaders
 Shaders reutilizáveis usados para efeitos visuais.
 Shaders são programas que controlam como objetos são renderizados.
 Tipos de arquivos comuns:
  .shader
 Exemplo:
  Shaders/
   water.shader
   glow.shader
   outline.shader
=============================================>
/assets/fonts
 Fontes usadas na UI.
 Exemplo:
  fonts/
   pixel_font.tres
   main_font.ttf
=============================================>	
/builds
 Arquivos exportados do jogo.
 Quando você faz build no Godot Engine, o jogo final vai aqui.
 Exemplo:
  Builds/
   Windows/
	  game.exe
   Linux/
	  game.x86_64
   Android/
	  game.apk
=============================================>
/docs
 Documentação do projeto.
 Pode conter:
  GDD (Game Design Document)
  roadmap
  planejamento
  anotações
 Exemplo:
  Docs/
   GDD.md
   roadmap.md
   art_style_guide.md
=============================================>
/addons
 Plugins ou extensões instaladas no projeto.
 No Godot Engine, addons são sistemas extras que expandem funcionalidades do motor.
 Exemplos:
  sistemas de diálogo
  ferramentas de save
  plugins de editor
  sistemas de inventário
 Tipos de arquivos comuns:
  .gd
  .cfg
  .tscn
 Exemplo:
  addons/
   dialogue_manager/
	  dialogue_manager.gd
	  dialogue_editor.tscn

   save_system/
	  save_manager.gd
	  save_resource.tres
=============================================>
/resources
 Recursos técnicos reutilizáveis.
 Exemplos:
  shaders
  temas de UI
  scripts base
  configurações
 Exemplo:
  Resources/
   Shaders/
	  water.shader
	  glow.shader
   UI/
	  main_theme.tres
=============================================>
/config
 Arquivos de configuração do jogo.
 Pode conter:
  configurações de input
  configurações de gameplay
  configurações gráficas
  configurações do jogador
 Tipos de arquivos comuns:
  .tres
  .cfg
  .json
 Exemplo:
  Config/
   input_map.tres
   game_settings.cfg
   graphics_settings.cfg
=============================================>
/saves
 Arquivos de salvamento do jogo.
 Essa pasta armazena os dados de progresso do jogador.
 Pode conter:
  slots de save
  checkpoints
  progresso da campanha
 Tipos de arquivos comuns:
  .save
  .json
  .dat
 Exemplo:
  Saves/
   save_slot1.save
   save_slot2.save
   autosave.save
=============================================>
