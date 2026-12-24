# Roadmap · Pathogenic Survivor

Reglas: no se quita nada del juego original (el modo Clásico queda intacto); todo funciona en Windows y Android
con táctil, mando y teclado/ratón; cada versión trae sus pruebas y se publica como capa del actualizador.

| Versión | Contenido | Estado |
|---|---|---|
| 0.1 | **Base.** Godot 4.7 compilado (editor sin ventana + plantillas Windows/Android). Proyecto reconstruido desde tu pck. Sustitutos sin Steam/Sentry/MCP (plataforma `local`: logros, nube y tablas en local). El Clásico arranca y se juega igual que el original en Windows. Pruebas de arranque y de una partida con bot. | Hecha |
| 0.2 | **Android.** APK arm64, LimboAI y SmartShape2D para Android, GoZen cambiado por video nativo. Controles táctiles twin-stick (2 joysticks, carga/disparo, botones de organelo) y editor de organelos táctil. Interfaz escalada a móvil. Ajustes gráficos (desenfoque, partículas, luces). Actualizador por capas (rama `builds`) y entrada en el Port Launcher. | Hecha (falta probar en teléfono) |
| 0.3 | **Supervivencia: núcleo.** Nuevo modo en el menú. Arena abierta de Piel hecha con sus fondos y paredes. Oleadas continuas con los enemigos del órgano, reloj de 20 min, minijefes a los 5/10/15 y jefe final. ADN como experiencia. | Hecha (falta probar en teléfono). El ADN usa la elección de mutación del original |
| 0.4 | **Cartas de mejora.** Cada tanto, eliges 1 de 3 pasivas (daño, cadencia, velocidad, vida, escudo, imán, regeneración, esquiva, sangrado de enemigos, suerte), con niveles. | Hecha (falta probar en teléfono) |
| 0.5 | **HUD de partida.** Barra hasta los 20 min, cuenta atrás al siguiente jefe, vida del jefe, mejoras que llevas. | Hecha (falta probar en teléfono) |
| 0.6 | **Oleadas especiales.** Enjambre, cerco y estampida, anunciados. | Hecha (falta probar en teléfono) |
| 0.7 | **Élites.** Enemigos más duros y marcados que dejan cofre. | Hecha (falta probar en teléfono) |
| 0.8 | **Cofres.** De élites y jefes: 1 a 3 mejoras gratis. | Hecha (falta probar en teléfono) |
| 0.9 | **Objetos de suelo.** Bomba, congelar, botiquín y furia. | Hecha (falta probar en teléfono) |
| 0.10 | **Evoluciones.** Dos pasivas al máximo se funden en una mejor. | Hecha (falta probar en teléfono) |
| 0.11 | **Resultados y récords.** Pantalla al morir o ganar y mejores marcas. | Hecha (falta probar en teléfono) |
| 0.12 | **Genes permanentes.** Moneda por partida y tienda en el menú. | Hecha (falta probar en teléfono) |
| 0.13 | **Dificultades** Normal, Difícil y Pesadilla. | Hecha (falta probar en teléfono) |
| 0.14 | **Sin fin.** Seguir tras ganar, con jefes en bucle. | Hecha (falta probar en teléfono) |
| 0.15 | **Arenas.** Elegir entre varias salas grandes. | Hecha (falta probar en teléfono) |
| 0.16 | **Logros de supervivencia** con premio en genes. | Hecha (falta probar en teléfono) |
| 0.17 | **Ajustes táctiles.** Tamaño y opacidad de controles, modo de apuntado. | Hecha (falta probar en teléfono) |
| 0.19 | **Mutaciones con confirmación (táctil).** Al subir de nivel, tocar una mutación muestra su detalle y un botón «Aprender»; hasta pulsarlo no se aplica. Permite comparar antes de elegir. Automatizaciones con interruptor: activar, esquivar, elegir cartas y moverse. | Hecha (falta probar en teléfono) |
| 0.20 | **Duración y guardado.** Elegir partida de 15, 20 o 30 min (jefes repartidos). Guardado automático, «Guardar y salir», continuar y pausa al salir de la app. | Hecha (falta probar en teléfono) |
| 0.21 | **Actualizador a prueba de fallos.** Si una capa impide arrancar dos veces, se quita sola y vuelve la anterior. | Hecha (falta probar en teléfono) |
| 0.22 | **Progresión por mapas.** Los órganos se desbloquean en cadena, estrellas de dificultad, misiones por mapa y 3 diarias. | Hecha (falta probar en teléfono) |
| 0.23 | **Eventos en la partida.** Mercader en ciertos minutos, altar o cofre maldito y un perseguidor final. | Hecha (falta probar en teléfono) |
| 0.24 | **Comodidades.** Editor de HUD con preajuste zurdo, daño por arma en la pausa y exportar/importar el guardado. | Hecha (falta probar en teléfono) |
| 0.25 | **Órganos, diaria y mando.** 7 arenas de órgano, diaria con semilla, mando/teclado en menús, cooperativo local y los 7 parásitos revisados. | Hecha (falta probar en teléfono) |
| 0.26 | **Controles táctiles.** Editor completo, Disparo 2/3, mapa en clásico, arreglo de Activar. | Hecha (falta probar en teléfono) |
| 1.0 | **Rendimiento y pulido.** Tope de enemigos según los FPS, repaso y pruebas completas. | Tope por FPS hecho; falta tu prueba en el teléfono para cerrarla |

Después de 1.0: equilibrio fino de parásitos y órganos con partidas reales.
