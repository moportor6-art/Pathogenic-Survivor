# Cambios

## 0.26.2
- **Organelos:** botón «Volver» para salir sin tener que subir de nivel, y en Survivor los enemigos se quedan quietos mientras la pantalla está abierta.

## 0.26.1
- **Más enemigos**: empieza con tope de 14 (antes 8), tope final mayor y la sala se rellena si queda medio vacía.
- **Botón Pausa** más grande y visible.
- **Atrás** de Android: pausa o vuelve; ya no cierra el juego a media partida.

## 0.26.0
- **Editor de controles completo** (Ajustes): mover, cambiar tamaño u ocultar cada botón, joystick fijo o flotante y su tamaño, opacidad y zurdo.
- **Arreglo importante:** el juego soltaba al instante los botones táctiles de Activar y Activar 2 (y el pulsado automático).
- **Botones Disparo 2 y Disparo 3**: aparecen si pones un organelo en esos disparos (antes no se podían usar en táctil).
- **Mapa y viaje rápido** en el modo clásico (antes no se podía abrir en táctil): botón Mapa, joystick para mover, Ir para viajar.
- El joystick ya no se «pega» a las cuatro direcciones.

## 0.25.0
- **7 arenas de órgano** (Piel a Cerebro) con sus salas, trampas, enemigos y 4 jefes. Las 5 arenas mixtas siguen igual.
- **Dureza por órgano** ajustada: empiezas de cero en cada arena, así que la vida sube suave (+12 % por órgano).
- **Diaria**: misma arena, parásito, oleadas y objetos para ese día, sin genes comprados.
- **Mando y teclado** en los menús de Survivor (B/Esc vuelve; Y/Tab abre el daño en la pausa).
- **Cooperativo local**: el parásito cooperativo funciona en Survivor.
- Arreglos: continuar volvía a la arena elegida en el menú y no a la guardada; error al usar la bomba con enemigos recién creados.

## 0.24.1
- Al continuar una partida ya no desaparecen los jefes vivos (con el jefe final no se podía ganar), los cofres sin recoger ni la carta pendiente.
- Importar un respaldo ya no lo pisa lo que estaba en memoria.

## 0.24.0
- **Partidas de 15, 20 o 30 minutos** (jefes repartidos). Se guardan solas: «Seguir Survivor» en el menú, y al salir de la app queda en pausa.
- **Arenas en cadena** (aguanta media partida para abrir la siguiente), estrellas por arena, misiones y 3 diarias. Quien ya jugaba conserva todas abiertas.
- **Mercader** (pagas con bajas), **cofre maldito** (3 mejoras a cambio de enemigos más duros) y, en sin fin, un **depurador** que persigue.
- **Mover botones**, modo **zurdo**, **daño por arma** en la pausa y **exportar/importar** el guardado.
- **Red de seguridad** (con la app o el .exe nuevos): si una actualización impide llegar al menú dos veces, se quita sola.
- Arreglo: el reloj de Survivor ya no corre en pausa.

## 0.19.0
- Mutaciones en táctil: tocar enseña el detalle; se aprenden con «Aprender».
- En Ajustes: activar habilidades solo y esquivar balas solo (encendidos); elegir cartas solo y moverse solo (apagados).
- En modo Clásico vuelve a haber botón de ajustes en el menú.

## 0.18.1
- Arreglada la ventana de «Actualizar»: salía más alta que la pantalla, sus botones quedaban fuera y tapaba el botón del menú.

## 0.18.0
- Menú coherente con Pathogenic: «Modo» y «Survivor» van dentro de la lista original; «Actualizar», en la esquina de enlaces.
- Paneles, avisos y HUD del port usan el tema, la fuente y los botones del juego.

## 0.17.2
- La búsqueda de actualización ya no se queda colgada si la red falla.

## 0.17.1 · El actualizador ya funciona en Android
- La APK no pedía permiso de internet, así que nunca encontraba versiones nuevas. Hay que instalar la APK nueva una vez.
- Botón «Buscar actualización» en el menú principal, con la versión a la vista.
- Al instalar una app más nueva se descarta la capa vieja.

## 0.17.0 · Supervivencia completa (etapas 0.4 a 0.17)
- 0.4 Cartas de mejora: 10 pasivas, eliges 1 de 3 cada tanto.
- 0.5 HUD: barra de 20 min, cuenta atrás al jefe, vida del jefe, mejoras y flechas a cofres y objetos.
- 0.6 Oleadas especiales: enjambre, cerco y estampida.
- 0.7 Élites. 0.8 Cofres de élites y jefes. 0.9 Bomba, frío, cura y furia.
- 0.10 Evoluciones: Necrosis, Frenesí y Biopelícula.
- 0.11 Resultados y récords. 0.12 Genes permanentes con tienda. 0.13 Normal, Difícil y Pesadilla.
- 0.14 Sin fin tras ganar. 0.15 Cinco arenas. 0.16 Ocho logros.
- 0.17 Ajustes: tamaño y opacidad de controles, auto apuntado a jefes primero.
- Menos enemigos si el aparato baja de 45 FPS; tope de 20 a la vez en Android.
- Las formaciones no juntan enemigos encima (podía reventar la física y hundir los FPS), con red de seguridad.

## 0.3.0 · Modo Survivor
- Botón "Modo: SURVIVOR / CLÁSICO" en el menú principal y en la selección de parásito.
- Arena cerrada, oleadas que crecen, reloj de 20 min, jefes en el 5, 10 y 15 y jefe final; si lo matas, ganas.
- El ADN llega solo y sube de nivel más seguido: eliges mutación sin salir de la partida. Una cura por minuto.
- La partida survivor no se guarda (y al empezarla se borra la partida clásica guardada).

## 0.2.5 · Apuntado automático y hueco para la cámara
- Táctil: sin dedo en el stick derecho, apunta y dispara al enemigo visible más cercano. Botón "Auto" para quitarlo.
- Android: los iconos de selección, el minimapa, las estadísticas y los botones se apartan de la cámara.

## 0.2.4 · Arreglo: se cerraba al cargar el juego en Android
- En Android los archivos de `pathogenic.pck` tapaban los del port (sin Sentry/Steam/video de reemplazo, los
  scripts del juego no compilaban). Ahora el port va como `port.pck` principal, igual que en PC.
- El emulador comprueba con un juego de mentira que mandan los archivos del port.

## 0.2.3 · El informe ya no cierra la app en Android
- La consulta del motivo de salida a Android hacía caer la pantalla de informe (0.2.2): se quita.
- El informe borra la marca al abrirse, así no puede quedarse en bucle.

## 0.2.2 · Informe de cierres inesperados
- Si la app muere con el juego abierto, al volver a abrirla sale una pantalla con el registro de esa sesión,
  la memoria del teléfono y el motivo que guarda Android, con un botón «Copiar informe».
- Es para encontrar la causa del cierre al cargar en Android (aún sin arreglar).

## 0.2.1 · Arreglo: se cerraba al abrir
- Sin `pathogenic.pck` (primera vez), la app se cerraba en vez de pedirlo: el ajuste `main_scene.template`
  del juego original mandaba sobre la pantalla de elegir el archivo. Afectaba a Android y a Windows.
- La prueba `sin_juego` imita ese ajuste; el diagnóstico en emulador comprueba que la app queda abierta.
- Hay que instalar la APK (o el exe) nuevo: el cambio está en el motor, no llega por parche.

## 0.2 · Android
- APK de Android (arm64) compilada en GitHub Actions con el motor del port; se publica en `builds/android/`.
- La primera vez la app pide elegir tu `pathogenic.pck` (selector del sistema), lo copia a sus datos y reinicia.
  En Windows la misma pantalla deja elegirlo si no está junto al exe ni en Steam.
- Controles táctiles twin-stick: mitad izquierda mueve, mitad derecha apunta y dispara (como el stick derecho
  del mando en modo disparar); botones de Esquivar, Activar, Activar 2, Usar, Organelos y Pausa. Solo en
  pantallas táctiles y durante la partida; en menús y en el editor de organelos los toques van como siempre.
- Intro del menú más ligera (360p): `PathogenicSurvivor.pck` baja a ~46 MB.
- Entrada en el Port Launcher (Android).
- Icono de la app con el del juego. Prueba nueva de los controles táctiles y de elegir el pck.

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
