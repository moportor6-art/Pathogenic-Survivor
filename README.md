# Pathogenic Survivor

Port fangame sin fines de lucro de **Pathogenic** (Aberrant Labs / Slug Disco) para **Android y Windows**, con dos modos:

- **Clásico:** el juego original completo, sin cambios: roguelike twin-stick por los 7 órganos (Piel → Cerebro),
  organelos, mutaciones, evoluciones, plásmidos, desafíos y Sin Fin.
- **Supervivencia:** el mismo parásito, organelos, enemigos y jefes, pero en arenas abiertas por órgano con oleadas
  continuas, subidas de nivel y jefes por minuto, al estilo survivor.

Necesitas tu copia del juego (Steam). Este repo **no** trae archivos del juego: solo el código del port, las
herramientas y las pruebas. `tools/` arma el proyecto a partir de tu `pathogenic.pck`.

Ver [ROADMAP.md](ROADMAP.md).

## Datos del original (pck de septiembre 2026)

| | |
|---|---|
| Motor | Godot 4.7 (build propio), GDScript en texto (~99 000 líneas) |
| Extensiones | LimboAI, GoZen (video), GodotSteam, Sentry, SmartShape2D, SoftBody2D, Mod Loader, MCP |
| Contenido | 7 órganos, 424 salas, 90 enemigos (~10 jefes), ~135 organelos, 62 mutaciones, 7 parásitos |
| Modos | Historia, Sin Fin, Diaria, desafíos, cooperativo en línea (hasta 8) |

## Herramientas

- `motor/compilar.sh`: compila el motor del port (Godot 4.7.2 + LimboAI + parche que monta tu pck y la capa).
- `tools/generar.py <pck>`: deriva de tu pck lo necesario (videos Theora, ajustes, listas) en `build/generado`.
- `tools/armar.py <salida>` / `tools/empaquetar.py`: arma `port.pck` y la versión de Windows.
- `tools/hacer_capa.py`: publica una versión como capa del actualizador (`manifest.json` en `builds`).
- `tools/probar.py <pck>`: pruebas sin ventana.

- `tools/pck.py <pathogenic.pck> [salida] [filtro]`: lista o extrae el pck (formato 4, sin cifrar).
