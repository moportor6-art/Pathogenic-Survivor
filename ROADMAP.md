# Roadmap · Pathogenic Survivor

Reglas: no se quita nada del juego original (el modo Clásico queda intacto); todo funciona en Windows y Android
con táctil, mando y teclado/ratón; cada versión trae sus pruebas y se publica como capa del actualizador.

| Versión | Contenido | Estado |
|---|---|---|
| 0.1 | **Base.** Godot 4.7 compilado (editor sin ventana + plantillas Windows/Android). Proyecto reconstruido desde tu pck. Sustitutos sin Steam/Sentry/MCP (plataforma `local`: logros, nube y tablas en local). El Clásico arranca y se juega igual que el original en Windows. Pruebas de arranque y de una partida con bot. | Hecha |
| 0.2 | **Android.** APK arm64, LimboAI y SmartShape2D para Android, GoZen cambiado por video nativo. Controles táctiles twin-stick (2 joysticks, carga/disparo, botones de organelo) y editor de organelos táctil. Interfaz escalada a móvil. Ajustes gráficos (desenfoque, partículas, luces). Actualizador por capas (rama `builds`) y entrada en el Port Launcher. | Hecha (falta probar en teléfono) |
| 0.3 | **Supervivencia: núcleo.** Nuevo modo en el menú. Arena abierta de Piel hecha con sus fondos y paredes. Oleadas continuas con los enemigos del órgano, reloj de 20 min, minijefes a los 5/10/15 y jefe final. ADN como experiencia. | Hecha (falta probar en teléfono). El ADN usa la elección de mutación del original |
| 0.4 | **Supervivencia: progresión.** Al subir de nivel eliges organelo (se injerta en los slots como en el original), mutación o mejora de organelo. Evoluciones por nivel. Apuntado automático opcional para el táctil. Cofres de los jefes. | Pendiente |
| 0.5 | **Los 7 órganos.** Arenas de Intestino, Estómago, Hígado, Pulmones, Corazón y Cerebro con sus trampas (aire, corriente sanguínea, control mental…), élites y sus jefes. Campaña en cadena Piel → Cerebro. | Pendiente |
| 0.6 | **Metaprogresión compartida.** Plásmidos, desbloqueos de parásitos y de entorno, desafíos y logros también desde Supervivencia. Pantalla de resultados. | Pendiente |
| 0.7 | **Los 7 parásitos** (bacteria, ameba, recolector, nanobot, protozoo, estratega, gusano) equilibrados para Supervivencia, cada uno con su árbol. Antibióticos como modificadores de dificultad. | Pendiente |
| 0.8 | **Sin Fin y Diaria.** Supervivencia Sin Fin (ciclos más duros, como el Sin Fin del Clásico) y partida diaria con semilla local en ambos modos. | Pendiente |
| 0.9 | **Cooperativo local** (2–4 jugadores con mandos, `multiplayer_input`) en ambos modos. Español completo y revisión de textos. | Pendiente |
| 0.10 | **Revisión.** Rendimiento (60 FPS en gama media Android), equilibrio con bots, accesibilidad (tamaño de texto, vibración, daltonismo). | Pendiente |
| 1.0 | **Estable.** Suite completa de pruebas, bot que gana una campaña de Supervivencia y una del Clásico, APK y EXE finales. | Pendiente |
