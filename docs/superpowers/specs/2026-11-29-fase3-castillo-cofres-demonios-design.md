# Fase 3: patio del castillo, cofres, santuarios, demonios y música

Fecha: 2026-11-29 · Referencia: `docs/referencias/tematica.webp`.

## Decisiones del usuario
- Se **mantienen las 10 oleadas** (no hay partida por tiempo).
- **Mapa: patio de castillo en ruinas**, unas 4 veces la arena actual, cerrado por murallas, con el
  castillo en llamas y la luna roja al fondo.
- **Cofres**: se abren con almas redimidas y dejan **elegir 1 de 3** mejoras (como al subir de
  nivel, con más suerte de rareza).
- **Santuarios**: dan **curación** (recuperan toda la vida).
- **Demonios** en lugar de las cápsulas, ya en esta fase.
- **Música** generada con ACE-Step (MIT) por el usuario a partir de descripciones que prepara Claude.
- Claude Code Game Studios: no se usa.

## Decisiones de Claude (ajustables)
### Mapa (`scripts/game/arena.gd`)
- Patio cuadrado de 68 × 68 m (mitad 34 m). Suelo de losas oscuras con variación de color.
- Murallas de 7 m con almenas, cuatro torres en las esquinas y tramos derruidos (más bajos, pero
  siguen cerrando el paso).
- Ruinas dentro: una nave de columnas rotas, arcos sueltos, muros bajos derruidos y bloques caídos.
  El centro (radio 9 m) queda despejado para empezar.
- Estandartes rojos con el sol dorado en las murallas, braseros con fuego y brasas que suben.
- Fondo: siluetas del castillo con ventanas encendidas, luna roja enorme, cielo oscuro rojizo y
  niebla.
- Oleadas: los grupos aparecen dentro del patio, lejos del caballero y nunca dentro de una ruina.
### Cofres (`scripts/game/chest.gd`)
- 8 cofres repartidos por el patio. Se abren con **E** al estar cerca; cuestan **5 almas el
  primero y 5 más cada uno** (5, 10, 15…). Al abrirlo: pausa y elección de 1 de 3 con +50 % de
  suerte. Un cofre abierto queda abierto.
### Santuarios (`scripts/game/shrine.gd`)
- 3 santuarios. Quedarse dentro del círculo (2,5 m) **3 segundos** cura toda la vida. Después se
  apagan y **se recargan al empezar cada oleada**.
### Demonios
- Modelos hechos con Blender (como el caballero), animados por código (andar, aviso de ataque,
  golpe, muerte): esbirro = diablillo, corredor = sabueso infernal, bruto = demonio grande con
  cuernos, jefe = Señor de las Sombras (demonio alado con corona de cuernos).
### Música
- `MusicManager`: reproduce `assets/music/combate.ogg` en las oleadas, `jefe.ogg` en la oleada
  final, `victoria.ogg` / `derrota.ogg` al terminar, con fundidos. Si falta un archivo, no suena
  (el juego funciona igual). Descripciones para ACE-Step en `docs/musica-ace-step.md`.

## Orden de trabajo
1. Mapa del castillo (y oleadas dentro del patio).
2. Cofres y santuarios.
3. Demonios.
4. Música.

## Resultado
Hecho en 4 pasos (mapa, cofres y santuarios, demonios, música). Los modelos de demonio se
generan con `blender -b -P tools/blender/build_demons.py`. Faltan las pistas de música, que genera
el usuario con las descripciones de `docs/musica-ace-step.md`.
