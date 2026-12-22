# Cambios

## 0.1 · Base
- Motor del port: Godot 4.7.2 con LimboAI como módulo y un parche que monta **tu** `pathogenic.pck` debajo
  del port al arrancar (busca junto al ejecutable, en la carpeta de Steam o con `--juego=<ruta>`). El port
  solo distribuye sus cambios (`PathogenicSurvivor.pck`, ~65 MB): nada del juego.
- Sin Steam ni Sentry: plataforma local (logros, nube y tablas en local), sustitutos sin red de Sentry y GodotSteam.
- Videos (intro, caída, muerte, control mental) con el reproductor de Godot (Theora) en vez de GoZen/FFmpeg.
- Si falta el juego, una pantalla explica qué hacer.
- Actualizador desde el primer día (como el de Hytale Survivor): en el menú lee `manifest.json` de la rama
  `builds`, ofrece la versión nueva con sus notas, baja la capa (solo lo que cambió), comprueba su md5 y
  reinicia; el motor monta la capa encima de todo. Si una versión necesita app nueva, lo avisa.
- Pruebas sin ventana: arranque al menú, partida de Piel con bot (3 salas, 16 enemigos) arranque sin juego y actualizador (baja la capa y, al reiniciar, se monta).
- Versión de Windows (exe + pck). El modo Clásico es el juego original sin cambios.
