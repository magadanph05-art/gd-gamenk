# Pulido: efectos de sonido, menú de pausa y barra del jefe

Fecha: 2026-12-12 · Pedido del usuario: "continuemos puliendo el juego, haz lo que veas necesario".
Decisiones de Claude (no toca mejoras, armas ni reliquias).

## Diagnóstico
- No había ningún efecto de sonido (assets/audio/sfx vacío): solo música.
- Esc solo soltaba el ratón: el juego seguía corriendo, sin pausa ni ajustes.
- El Señor de las Sombras no tenía barra de vida.

## Efectos de sonido
- `tools/audio/generate_sfx.py` sintetiza 26 sonidos (wav mono 44,1 kHz, 2,2 MB): tajo y remate de
  la espada, golpe y crítico, muerte de demonio (normal y grande), onda de luz, lanza, rayo,
  acometida, salto, aleteo (doble salto), aterrizaje, herido, alma, gema, subir de nivel, cofre,
  santuario, bola de fuego y explosión, invocación, inicio de oleada, aparición del jefe y la
  interfaz. Comprobados con espectrogramas, nivel RMS y bordes sin chasquidos.
- `Sfx` (scripts/game/sfx.gd): clase con `Sfx.play(nombre, posición)`; crea su nodo al primer uso
  (funciona igual en el juego, las pruebas y las capturas). 32 voces, máximo de voces e intervalo
  mínimo por sonido (con 80 demonios no satura), variación de tono, atenuación con la distancia a
  la cámara y nada a más de 45 m. Buses "Musica" y "Efectos" (la música va por el suyo).

## Menú de pausa (Esc)
- Para el juego (solo en plena partida; no encima de la elección de mejoras).
- Volumen de música y de efectos, sensibilidad del ratón (×0,3–×2,5) y calidad gráfica, guardados
  en user://ajustes.cfg.
- Continuar, abandonar (guarda las almas como al caer y vuelve al santuario) y salir del juego.

## Barra del jefe
- Al aparecer el Señor de las Sombras, barra de vida con su nombre abajo en el centro; desaparece
  al morir (señal `WaveManager.boss_spawned`).
